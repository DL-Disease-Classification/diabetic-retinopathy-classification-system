"""Photo quality: how bright and how sharp a prepared photo is.

The model service uses these measures to ask for a new photo when one is too dark or too blurry to
grade. They are calculated on the prepared photo (512 x 512, blacked out outside the retina's
circle), which is also what the model sees, in the central part of the retina only
(``CENTRE`` of the circle's radius). The central part leaves out the black areas of photos that
are cut off at the top and bottom.

- ``brightness``: the average brightness, from 0 (black) to 255.
- Three measures of sharpness, all on the green channel, where the vessels stand out most, and
  all divided by its average, so that a dark photo doesn't count as a blurry one:
  - ``laplacian``: how strongly each pixel differs from its neighbours (the finest detail);
  - ``gradient``: the average steepness of the edges;
  - ``band``: the contrast of details of about the width of the vessels. Noise counts less here.
"""
import functools

import cv2
import numpy as np

from src.preprocess import MARGIN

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
