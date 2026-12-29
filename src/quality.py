"""Photo quality: is a photo good enough to grade?

Two ways to answer, compared in ``7_apps/02_photo_quality_network.ipynb``. Both work on the
prepared photo (512 x 512, blacked out outside the retina's circle), which is also what the grading
model sees.

**Simple measures** (``measure``), in the central part of the retina only (``CENTRE`` of the circle's
radius), which leaves out the black areas of photos that are cut off at the top and bottom:

- ``brightness``: the average brightness, from 0 (black) to 255.
- Three measures of sharpness, all on the green channel, where the vessels stand out most, and
  all divided by its average, so that a dark photo doesn't count as a blurry one:
  - ``laplacian``: how strongly each pixel differs from its neighbours (the finest detail);
  - ``gradient``: the average steepness of the edges;
  - ``band``: the contrast of details of about the width of the vessels. Noise counts less here.

**A small network** that learns from photos in three classes (``QualityDataset``): 0 = good enough to
grade (EyeQ Good or Usable), 1 = EyeQ Reject, 2 = very poor (strongly blurred or darkened copies of
photos of both kinds, made by ``strong_damage``).
"""
import functools

import cv2
import numpy as np
from torch.utils.data import Dataset

from src.preprocess import MARGIN
from src.training import _inside, augment, to_tensor

CENTRE = 0.7
SHARPNESS = ("laplacian", "gradient", "band")


@functools.lru_cache(maxsize=4)
def _centre(size):
    """Boolean ``(size, size)`` array, ``True`` in the central part of the retina."""
    r = size / 2 / MARGIN * CENTRE
    yy, xx = np.ogrid[:size, :size]
    inside = (yy - (size - 1) / 2) ** 2 + (xx - (size - 1) / 2) ** 2 <= r * r
    inside.setflags(write=False)
    return inside


def measure(photo):
    """The brightness and the three sharpness measures of a prepared photo (a ``uint8`` RGB
    array, as ``training.load_masked`` returns it at 512 px), as a dictionary."""
    inside = _centre(photo.shape[0])
    green = photo[..., 1].astype(np.float32)
    level = max(float(green[inside].mean()), 1.0)
    laplacian = cv2.Laplacian(green, cv2.CV_32F, ksize=3)
    dx, dy = cv2.Sobel(green, cv2.CV_32F, 1, 0), cv2.Sobel(green, cv2.CV_32F, 0, 1)
    band = cv2.GaussianBlur(green, (0, 0), 1.5) - cv2.GaussianBlur(green, (0, 0), 6)
    return {
        "brightness": float(cv2.cvtColor(photo, cv2.COLOR_RGB2GRAY)[inside].mean()),
        "laplacian": float(laplacian[inside].std() / level),
        "gradient": float(cv2.magnitude(dx, dy)[inside].mean() / level),
        "band": float(band[inside].std() / level),
    }


@functools.lru_cache(maxsize=1)
def _noise_field():
    """Random noise (average 0, spread 1), made once: every photo gets a random piece of it."""
    return np.random.default_rng(0).standard_normal((1024, 1024, 3)).astype(np.float32)


def damage(photo, blur=0.0, soft_rim=False, light=1.0, noise=0.0, jpeg=95, rng=None):
    """A copy of a prepared photo (``uint8`` RGB, square, at most 512 px) as a worse camera would
    give it, in this order: Gaussian ``blur`` (its sigma in pixels), less ``light`` (a share of the
    brightness), camera ``noise`` (its spread, in grey levels), and saving as JPEG of quality
    ``jpeg``. The area outside the retina's circle stays black.

    An out-of-focus camera blurs the retina but often keeps a sharp rim, while a shaken or
    refocused picture of a photo blurs the rim too: ``soft_rim`` chooses between the two."""
    n = photo.shape[0]
    a = photo
    if blur > 0:
        blurred = cv2.GaussianBlur(a.astype(np.float32), (0, 0), blur)
        if not soft_rim:         # leave the black surroundings out of the average, so the rim stays sharp
            weight = cv2.GaussianBlur(_inside(n).astype(np.float32), (0, 0), blur)
            blurred = blurred / np.maximum(weight, 1e-3)[..., None]
        a = np.clip(np.rint(blurred), 0, 255).astype(np.uint8)
    if light != 1 or noise > 0:
        a = a.astype(np.float32) * light
        if noise > 0:
            y, x = (0, 0) if rng is None else rng.integers(0, 1024 - n + 1, 2)
            a = a + noise * _noise_field()[y:y + n, x:x + n]
        a = np.clip(np.rint(a), 0, 255).astype(np.uint8)
    a = cv2.bitwise_and(a, a, mask=_inside(n))
    _, data = cv2.imencode(".jpg", cv2.cvtColor(a, cv2.COLOR_RGB2BGR), [cv2.IMWRITE_JPEG_QUALITY, int(jpeg)])
    a = cv2.cvtColor(cv2.imdecode(data, cv2.IMREAD_COLOR), cv2.COLOR_BGR2RGB)
    return cv2.bitwise_and(a, a, mask=_inside(n))


def strong_damage(rng):
    """Random settings of ``damage`` that make a photo very poor: strong blur, or very little light."""
    if rng.random() < 0.5:
        return {"blur": rng.uniform(7, 18), "soft_rim": rng.random() < 0.5, "light": rng.uniform(0.35, 1.1), "noise": rng.uniform(0, 5)}
    return {"blur": rng.uniform(0, 3), "light": rng.uniform(0.02, 0.20), "noise": rng.uniform(0, 4)}


class QualityDataset(Dataset):
    """Prepared photos (``uint8`` array N x 512 x 512 x 3) with their quality class, at the input
    size ``size`` of the network.

    With ``train=True``, every photo changes each time it is read: with probability ``very_poor`` it
    becomes a very poor copy (class 2), and otherwise it keeps its class (0 or 1). All photos get
    a little noise and a random JPEG quality, so that these say nothing about the class, and then the
    random changes of our grading models (``training.augment``)."""

    def __init__(self, photos, labels, size, train, very_poor=0.2, seed=42):
        self.photos, self.labels, self.size = photos, np.asarray(labels), size
        self.train, self.very_poor, self.seed = train, very_poor, seed
        self.epoch = 0

    def __len__(self):
        return len(self.photos)

    def __getitem__(self, i):
        a, label = self.photos[i], int(self.labels[i])
        if self.train:
            rng = np.random.default_rng((self.seed, self.epoch, i))      # reproducible, new every epoch
            settings = {"noise": rng.uniform(0, 3)}
            if rng.random() < self.very_poor:
                settings, label = strong_damage(rng), 2
            a = damage(a, jpeg=rng.integers(70, 96), rng=rng, **settings)
        a = resize(a, self.size)
        if self.train:
            a = augment(a, rng)
        return to_tensor(a), label


def resize(photo, size):
    """A prepared photo at the input size of a network, as ``training.load_masked`` does it."""
    if photo.shape[0] != size:
        photo = cv2.resize(photo, (size, size), interpolation=cv2.INTER_AREA)
    return cv2.bitwise_and(photo, photo, mask=_inside(size))
