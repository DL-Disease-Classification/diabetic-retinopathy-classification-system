"""Measures how long one photo takes on this computer, for the two models the service could run:

- ENS-03, our final model (D-024): 8 networks x 8 views = 64 passes per photo;
- EXP-003 with TTA: 1 network x 8 views = 8 passes per photo.

Each photo goes through the same steps as in the service: preparation, grade with TTA, Grad-CAM
heatmap, and the two PNG images of the answer. The networks have the same size and structure as
our trained ones, but random weights, and the photos are made up. The time depends on the size of
the networks, not on their weights, so no download and no Kaggle token are needed. The grades mean
nothing here and are not shown.

Rule, decided before measuring: the service runs ENS-03 if its median time is at most 30 seconds
per photo.

Run from the repository root:
    pip install torch torchvision pandas scikit-learn
    python 7_apps/backend/time_models.py
"""
import argparse
import io
import os
import platform
import sys
import time
from pathlib import Path

import numpy as np
import torch
from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO_ROOT))
from src import explain as X  # noqa: E402
from src import training as T  # noqa: E402
from src.preprocess import SIZE, prepare  # noqa: E402

LIMIT = 30          # seconds per photo (median) up to which the service runs ENS-03
CPU = torch.device("cpu")

# Network, input size and output of each run, as saved with the trained models
# (6_explainability/01_grad_cam.ipynb, Step 5)
RUNS = {
    "EXP-002": ("efficientnet_b0", 384, "classes"),
    "EXP-003": ("efficientnet_b0", 512, "classes"),
    "EXP-004": ("efficientnet_b0", 384, "classes"),
    "EXP-005": ("efficientnet_b0", 384, "classes"),
    "EXP-006": ("efficientnet_b0", 384, "classes"),
    "EXP-008": ("efficientnet_b3", 384, "classes"),
    "EXP-009": ("efficientnet_b0", 384, "classes"),
    "EXP-010": ("efficientnet_b0", 384, "number"),
}
CANDIDATES = {"EXP-003 with TTA": ["EXP-003"], "ENS-03": list(RUNS)}
STEPS = ["preparation", "grade", "heatmap", "images"]


def made_up_photo(seed, size=(2400, 1800)):
    """A retina-like photo as a JPEG file in memory: an orange disc with vessels on black."""
    rng = np.random.default_rng(seed)
    img = Image.new("RGB", size)
    draw = ImageDraw.Draw(img)
    cx, cy, r = size[0] // 2, size[1] // 2, 1000
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(200, 110, 50))
    for _ in range(12):
        points = [(int(cx + rng.integers(-800, 800)), int(cy + rng.integers(-700, 700))) for _ in range(4)]
        draw.line(points, fill=(140, 40, 30), width=14)
    buffer = io.BytesIO()
    img.save(buffer, format="JPEG", quality=92)
    return buffer.getvalue()


def png_size(img):
    """Writes an image as PNG, as the service does for its answer; returns the size in bytes."""
    buffer = io.BytesIO()
    img.save(buffer, format="PNG")
    return buffer.tell()


def time_photo(models, data):
    """Seconds spent on each step for one photo."""
    marks = [time.perf_counter()]
    prepared, info = prepare(Image.open(io.BytesIO(data)))
    if not info["fov_found"]:
        raise RuntimeError("The made-up photo was not recognised as a retina.")
    buffer = io.BytesIO()
    prepared.save(buffer, format="JPEG", quality=95)     # as our prepared training photos (D-018)
    inputs = {size: T.to_tensor(T.load_masked(io.BytesIO(buffer.getvalue()), size))[None]
              for size in {m["size"] for m in models}}
    shown = T.load_masked(io.BytesIO(buffer.getvalue()), SIZE)
    marks.append(time.perf_counter())

    probs = np.mean([T.predict(m["model"], [(inputs[m["size"]], None)], CPU, head=m["head"], tta=True)
                     for m in models], axis=0)
    grade = int(probs[0].argmax())
    marks.append(time.perf_counter())

    heat = X.combine([X.grad_cam(m["model"], inputs[m["size"]], [grade], head=m["head"]) for m in models])[0]
    marks.append(time.perf_counter())

    png_size(Image.fromarray(shown))
    png_size(Image.fromarray(X.heatmap_rgba(heat)))
    marks.append(time.perf_counter())
    return np.diff(marks)


def main():
    parser = argparse.ArgumentParser(description="Time per photo of the two candidate models on this computer.")
    parser.add_argument("--photos", type=int, default=10, help="photos timed per model (default: 10)")
    n = parser.parse_args().photos
    if n < 1:
        parser.error("--photos must be at least 1")

    torch.manual_seed(0)
    print(f"Computer: {platform.system()} {platform.release()}, {platform.processor() or platform.machine()}")
    print(f"Logical CPU cores: {os.cpu_count()} | PyTorch {torch.__version__}, {torch.get_num_threads()} threads")
    networks = {}
    for run, (network, size, head) in RUNS.items():
        model = T.make_model(network, pretrained=False, head=head).eval()
        networks[run] = {"model": model, "size": size, "head": head}

    medians = {}
    for name, runs in CANDIDATES.items():
        models = [networks[run] for run in runs]
        print(f"\n{name}: {len(models) * 8} passes per photo, {n} photos", flush=True)
        time_photo(models, made_up_photo(0))             # the first photo is slower: not counted
        rows = []
        for i in range(1, n + 1):
            rows.append(time_photo(models, made_up_photo(i)))
            print(f"  photo {i:2d}: {rows[-1].sum():6.1f} s", flush=True)
        rows = np.array(rows)
        total = rows.sum(axis=1)
        medians[name] = float(np.median(total))
        print(f"  median {medians[name]:.1f} s, from {total.min():.1f} to {total.max():.1f} s")
        print("  median per step: " + ", ".join(f"{s} {v:.2f} s" for s, v in zip(STEPS, np.median(rows, axis=0))))

    within = medians["ENS-03"] <= LIMIT
    print(f"\nRule: ENS-03 if its median is at most {LIMIT} s per photo.")
    print(f"Measured: {medians['ENS-03']:.1f} s, so ENS-03 is {'within' if within else 'over'} the limit.")


if __name__ == "__main__":
    main()
