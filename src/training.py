"""Training and validation of the DR grading models (issue #14).

Shared by every training run, so the runs differ only in the settings they choose:

- ``FundusDataset``: reads the prepared 512 px photos (D-018), blacks out everything outside
  the retina's circle (``circle_mask``, D-020), resizes them to the input size and, for
  training, adds random changes (augmentation).
- ``make_model``: an ImageNet-pretrained network with a new 5-grade output.
- ``train_one_epoch`` and ``predict``: one pass over the training photos, and the model's
  probabilities for a set of photos.
- ``grading_metrics``, ``metrics_by_group`` and ``paired_bootstrap``: the scores of D-006, the
  same scores per source or per image quality, and how sure a difference between two runs is.
"""
import functools
import math
import time

import cv2
import numpy as np
import pandas as pd
import torch
import torch.nn.functional as F
import torchvision
from PIL import Image
from sklearn.metrics import cohen_kappa_score, confusion_matrix, f1_score, roc_auc_score
from torch.utils.data import Dataset

from src.dataset_index import CLASS_NAMES
from src.preprocess import outside_circle

MEAN = np.array([0.485, 0.456, 0.406], np.float32)      # ImageNet colour statistics,
STD = np.array([0.229, 0.224, 0.225], np.float32)       # expected by the pretrained networks
BAND_MAX = 0.20      # each added black band at the top or bottom covers up to this share of the photo (D-020)
SIDE_BAND_MAX = 0.10 # each added black band at the left or right covers up to this share of the photo (D-020)
REFERABLE = 2        # referable DR: Moderate or worse (D-006)
EYEQ_NAMES = {0: "Good", 1: "Usable", 2: "Reject"}


# ---------------------------------------------------------------------------------------------
# Photos
# ---------------------------------------------------------------------------------------------

@functools.lru_cache(maxsize=8)
def _inside(size):
    return (~outside_circle(size, size)).astype(np.uint8)


def load_masked(path, size):
    """A prepared photo as an RGB ``uint8`` array of ``size`` x ``size``, resized and then
    blacked out outside the retina's circle. At 512 px this equals ``circle_mask`` (D-020)."""
    with Image.open(path) as img:
        a = np.asarray(img.convert("RGB"))
    if a.shape[0] != size:
        a = cv2.resize(a, (size, size), interpolation=cv2.INTER_AREA)
    return cv2.bitwise_and(a, a, mask=_inside(size))


def augment(a, rng, hue=0.0, light=0.1):
    """Random changes to one training photo (``uint8`` RGB array), in this order:

    1. **Black bands** at the top and the bottom, each of random height up to ``BAND_MAX`` of
       the photo, and at the left and the right, each up to ``SIDE_BAND_MAX``, so that an edge
       cut off by a camera, including the four straight sides of some photos, tells nothing
       about the grade (D-020).
    2. **Rotation** by a random angle and a random **left-right flip**: a retina has no fixed
       orientation in these datasets, and the added bands end up at every angle, like the real ones.
    3. **Brightness and contrast**, each changed by up to ``light`` (10%), in a way that keeps
       black pixels black, so real and added bands stay alike.
    4. **Hue**, shifted by up to ``hue`` of the colour circle (off by default; used with the
       family B copies, D-009).
    """
    a = a.copy()
    n = a.shape[0]
    top, bottom = (int(rng.uniform(0, BAND_MAX) * n) for _ in range(2))
    left, right = (int(rng.uniform(0, SIDE_BAND_MAX) * n) for _ in range(2))
    a[:top] = 0
    a[n - bottom:] = 0
    a[:, :left] = 0
    a[:, n - right:] = 0
    m = cv2.getRotationMatrix2D(((n - 1) / 2, (n - 1) / 2), rng.uniform(0, 360), 1.0)
    a = cv2.warpAffine(a, m, (n, n), flags=cv2.INTER_LINEAR, borderValue=(0, 0, 0))
    a = cv2.bitwise_and(a, a, mask=_inside(n))                 # the rotated edge, exactly black again
    if rng.random() < 0.5:
        a = a[:, ::-1]
    if hue > 0:
        hsv = cv2.cvtColor(np.ascontiguousarray(a), cv2.COLOR_RGB2HSV)
        shift = int(round(rng.uniform(-hue, hue) * 180))        # OpenCV hue runs from 0 to 179
        hsv[..., 0] = ((hsv[..., 0].astype(np.int16) + shift) % 180).astype(np.uint8)
        a = cv2.cvtColor(hsv, cv2.COLOR_HSV2RGB)
    if light > 0:
        gain, gamma = rng.uniform(1 - light, 1 + light), rng.uniform(1 - light, 1 + light)
        lut = np.clip(255 * (np.arange(256) / 255) ** gamma * gain, 0, 255).astype(np.uint8)
        a = cv2.LUT(np.ascontiguousarray(a), lut)               # 0 stays 0
    return np.ascontiguousarray(a)


def to_tensor(a):
    """``uint8`` RGB array -> ``uint8`` tensor of shape (3, H, W). It is turned into numbers
    for the network by ``normalise``, on the GPU, which keeps the CPU workers fast."""
    return torch.from_numpy(a.transpose(2, 0, 1).copy())


def normalise(x):
    """A batch of ``uint8`` photos -> ``float32``, scaled the way the pretrained network expects."""
    mean = torch.as_tensor(MEAN, device=x.device).view(1, 3, 1, 1)
    std = torch.as_tensor(STD, device=x.device).view(1, 3, 1, 1)
    return (x.float() / 255 - mean) / std


class FundusDataset(Dataset):
    """Prepared photos listed in ``table`` (columns ``prepared_file``, ``label``).

    With ``train=True`` every photo gets new random changes each time it is read (``augment``).
    """

    def __init__(self, table, image_dir, size, train, hue=0.0, seed=42):
        self.paths = [f"{image_dir}/{f}" for f in table.prepared_file]
        self.labels = table.label.to_numpy()
        self.size, self.train, self.hue, self.seed = size, train, hue, seed
        self.epoch = 0

    def __len__(self):
        return len(self.paths)

    def __getitem__(self, i):
        a = load_masked(self.paths[i], self.size)
        if self.train:
            rng = np.random.default_rng((self.seed, self.epoch, i))   # reproducible, new every epoch
            a = augment(a, rng, hue=self.hue)
        return to_tensor(a), int(self.labels[i])


def eyeq_quality(paths):
    """EyeQ image-quality labels (D-019) as a table: ``base_id`` and ``quality`` (0 Good,
    1 Usable, 2 Reject). EyeQ names EyePACS photos ``<base_id>.jpeg``."""
    q = pd.concat([pd.read_csv(p) for p in paths], ignore_index=True)
    q["base_id"] = q.image.str.replace(".jpeg", "", regex=False)
    if q.base_id.duplicated().any():
        raise ValueError("A photo appears twice in the EyeQ labels.")
    return q[["base_id", "quality"]]


# ---------------------------------------------------------------------------------------------
# Model and training
# ---------------------------------------------------------------------------------------------

def make_model(arch="efficientnet_b0", pretrained=True, n_classes=5):
    """An ImageNet-pretrained torchvision network whose last layer predicts the 5 grades."""
    if arch != "efficientnet_b0":
        raise ValueError(f"Unknown network: {arch}")
    weights = torchvision.models.EfficientNet_B0_Weights.IMAGENET1K_V1 if pretrained else None
    model = torchvision.models.efficientnet_b0(weights=weights)
    model.classifier[1] = torch.nn.Linear(model.classifier[1].in_features, n_classes)
    return model


def class_weights(labels, kind, n_classes=5):
    """Loss weight of each grade: ``None`` (all equal) or ``"sqrt_inverse"`` (rarer grades
    weigh more, in proportion to 1 / sqrt(frequency), with an average weight of 1)."""
    if kind is None:
        return None
    if kind != "sqrt_inverse":
        raise ValueError(f"Unknown weighting: {kind}")
    counts = np.bincount(labels, minlength=n_classes).astype(np.float64)
    w = 1 / np.sqrt(counts)
    return torch.tensor(w / w.mean(), dtype=torch.float32)


def warmup_cosine(optimizer, total_steps, warmup_steps):
    """Learning rate: rises linearly over ``warmup_steps``, then falls along a cosine to 0."""
    def factor(step):
        if step < warmup_steps:
            return (step + 1) / warmup_steps
        progress = (step - warmup_steps) / max(1, total_steps - warmup_steps)
        return 0.5 * (1 + math.cos(math.pi * min(1.0, progress)))
    return torch.optim.lr_scheduler.LambdaLR(optimizer, factor)


def train_one_epoch(model, loader, optimizer, scheduler, scaler, device, weight=None):
    """One pass over the training photos. Returns ``(mean loss, photos per second)``."""
    model.train()
    amp = device.type == "cuda"
    total, n, t0 = 0.0, 0, time.time()
    for x, y in loader:
        x, y = normalise(x.to(device, non_blocking=True)), y.to(device, non_blocking=True)
        with torch.autocast(device_type=device.type, dtype=torch.float16, enabled=amp):
            loss = F.cross_entropy(model(x), y, weight=weight)
        optimizer.zero_grad(set_to_none=True)
        scaler.scale(loss).backward()
        scaler.step(optimizer)
        scaler.update()
        scheduler.step()
        total += loss.item() * len(y)
        n += len(y)
    return total / n, n / (time.time() - t0)


@torch.no_grad()
def predict(model, loader, device):
    """The model's probabilities for every photo of ``loader``: array of shape (photos, 5)."""
    model.eval()
    amp = device.type == "cuda"
    out = []
    for x, _ in loader:
        with torch.autocast(device_type=device.type, dtype=torch.float16, enabled=amp):
            logits = model(normalise(x.to(device, non_blocking=True)))
        out.append(torch.softmax(logits.float(), dim=1).cpu())
    return torch.cat(out).numpy()


# ---------------------------------------------------------------------------------------------
# Scores
# ---------------------------------------------------------------------------------------------

def grading_metrics(y, probs):
    """The scores of D-006 for true grades ``y`` and predicted probabilities ``probs``.

    The predicted grade is the most probable one. Referable DR (Moderate or worse) is scored
    with the summed probability of grades 2-4 (AUC), and with the predicted grade
    (sensitivity: share of referable photos predicted referable; specificity: the same for
    non-referable photos).
    """
    y = np.asarray(y)
    pred = probs.argmax(1)
    labels = list(range(probs.shape[1]))
    cm = confusion_matrix(y, pred, labels=labels)
    recall = cm.diagonal() / np.maximum(cm.sum(1), 1)
    ref_true, ref_pred = y >= REFERABLE, pred >= REFERABLE
    ref_score = probs[:, REFERABLE:].sum(1)
    out = {
        "photos": int(len(y)),
        "QWK": cohen_kappa_score(y, pred, weights="quadratic", labels=labels),
        "accuracy": float((pred == y).mean()),
        "macro-F1": f1_score(y, pred, labels=labels, average="macro", zero_division=0),
    }
    out.update({f"recall {CLASS_NAMES[k]}": float(recall[k]) for k in labels})
    out["referable AUC"] = roc_auc_score(ref_true, ref_score) if 0 < ref_true.sum() < len(y) else float("nan")
    out["referable sensitivity"] = float(ref_pred[ref_true].mean()) if ref_true.any() else float("nan")
    out["referable specificity"] = float((~ref_pred[~ref_true]).mean()) if (~ref_true).any() else float("nan")
    return out


def metrics_by_group(table, probs, column, names=None):
    """``grading_metrics`` for each value of ``table[column]`` (e.g. source, image quality).
    Photos where ``column`` is empty are left out."""
    rows = {}
    for value in sorted(table[column].dropna().unique()):
        keep = (table[column] == value).to_numpy()
        rows[names.get(value, value) if names else value] = grading_metrics(table.label.to_numpy()[keep], probs[keep])
    return pd.DataFrame(rows).T


def confusion_table(y, probs):
    """Confusion matrix as a table: rows = true grade, columns = predicted grade."""
    labels = list(range(probs.shape[1]))
    names = [CLASS_NAMES[k] for k in labels]
    cm = confusion_matrix(y, probs.argmax(1), labels=labels)
    return pd.DataFrame(cm, index=pd.Index(names, name="true grade"), columns=pd.Index(names, name="predicted"))


def paired_bootstrap(y, probs_a, probs_b, metric="QWK", n=2000, seed=42):
    """How sure the difference ``metric(b) - metric(a)`` is, when both runs predicted the same
    photos. The photos are resampled with replacement ``n`` times, the same photos for both runs.
    Returns the observed difference and its 95% interval."""
    y = np.asarray(y)
    rng = np.random.default_rng(seed)

    def score(idx, p):
        labels = list(range(p.shape[1]))
        if metric == "QWK":
            return cohen_kappa_score(y[idx], p[idx].argmax(1), weights="quadratic", labels=labels)
        if metric == "macro-F1":
            return f1_score(y[idx], p[idx].argmax(1), labels=labels, average="macro", zero_division=0)
        return grading_metrics(y[idx], p[idx])[metric]

    every = np.arange(len(y))
    diffs = []
    for _ in range(n):
        idx = rng.integers(0, len(y), len(y))
        diffs.append(score(idx, probs_b) - score(idx, probs_a))
    low, high = np.percentile(diffs, [2.5, 97.5])
    return {"difference": score(every, probs_b) - score(every, probs_a), "95% low": low, "95% high": high}
