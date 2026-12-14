"""Image preparation, shared by training and the model service (D-018).

Every photo is prepared the same way:
1. **Find the retina:** pixels that differ from the background colour (taken from the corners)
   by more than the background's typical level in those corners (the second highest of the
   four corners' medians, so one corner touched by retina or text cannot decide), plus a margin,
   and at least ``MIN_DIFF``. A clean black background keeps the threshold low, so dark edges of the retina
   still count; an uneven or slightly lighter background raises it, so it is not mistaken for
   retina. The largest such region, filled out to its convex outline, is the retina.
2. **Fit its circle** (an oval, for photos squeezed into a square) to the retina's edge where it
   is not cut off by the photo's border (``duplicates._fit_oval``), on a reduced copy for speed.
3. **Crop a square centred on that circle**, slightly larger than it. Where the square goes
   past the photo (a retina cut off at the top and bottom), it is filled with black, so
   nothing is squashed.
4. **Resize** to ``SIZE`` x ``SIZE`` (512 px, the largest input allowed by D-013).

If no retina can be found (no dark background, or no clear region), the whole photo is used,
padded to a square.

``circle_mask`` then blacks out everything outside the retina's circle when a prepared photo is
loaded (D-020), so differences in background between cameras disappear.
"""
import functools

import cv2
import numpy as np
from PIL import Image

from src.duplicates import background_colour, _fit_oval

SIZE = 512
FOV_SIZE = 512          # the retina is located on a copy at most this large
MIN_DIFF = 10           # a retina pixel differs from the background by more than this, at least
CORNER = 0.06           # the background's level is measured in corner squares of this share
NOISE_MARGIN = 5        # ... and a retina pixel must differ by this much more than that level
MAX_BG = 60             # a background brighter than this means there is no dark border to crop
MIN_AREA = 0.10         # the retina covers at least this share of the photo
MARGIN = 1.02           # the square is this much larger than the circle
MASK = 0.96             # circle_mask keeps this share of the circle's radius (drops the soft edge)


def retina_circle(img):
    """``(cx, cy, r)`` of the retina in a PIL RGB image, in its own pixels, or ``None``."""
    small = img.copy()
    small.thumbnail((FOV_SIZE, FOV_SIZE))
    rgb = np.asarray(small)
    h, w = rgb.shape[:2]
    bg = background_colour(rgb)
    if bg.max() > MAX_BG:
        return None
    diff = np.abs(rgb.astype(np.int16) - bg.astype(np.int16)).max(axis=2).astype(np.uint8)
    diff = cv2.GaussianBlur(diff, (5, 5), 0)
    c = max(4, int(CORNER * min(h, w)))
    levels = sorted(float(np.median(q)) for q in (diff[:c, :c], diff[:c, -c:], diff[-c:, :c], diff[-c:, -c:]))
    threshold = max(MIN_DIFF, levels[2] + NOISE_MARGIN)      # 2nd highest: one corner with retina or text can't decide
    m = (diff > threshold).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    n, lab, stats, _ = cv2.connectedComponentsWithStats(m, connectivity=8)
    if n <= 1:
        return None
    k = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
    if stats[k, cv2.CC_STAT_AREA] < MIN_AREA * h * w:
        return None
    contours, _ = cv2.findContours((lab == k).astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    hull = cv2.convexHull(max(contours, key=len))
    filled = np.zeros((h, w), np.uint8)
    cv2.fillConvexPoly(filled, hull, 1)
    contours, _ = cv2.findContours(filled, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    pts = max(contours, key=len)[:, 0, :].astype(np.float64)
    pts = pts[(pts[:, 0] > 2) & (pts[:, 0] < w - 3) & (pts[:, 1] > 2) & (pts[:, 1] < h - 3)]
    if len(pts) < 50:                       # edge hidden by the border: use the region's box
        x, y, bw, bh = cv2.boundingRect(hull)
        cx, cy, r = x + bw / 2, y + bh / 2, max(bw, bh) / 2
    else:
        cx, cy, ax, ay = _fit_oval(pts[:, 0], pts[:, 1], h, w)
        for _ in range(2):                  # drop edge points well inside the fit, refit
            rho = np.sqrt(((pts[:, 0] - cx) / ax) ** 2 + ((pts[:, 1] - cy) / ay) ** 2)
            keep = rho > 0.97
            if keep.sum() < 50:
                break
            cx, cy, ax, ay = _fit_oval(pts[keep, 0], pts[keep, 1], h, w)
        r = max(ax, ay)
    scale = img.width / w
    return cx * scale, cy * scale, r * scale


def prepare(img, size=SIZE):
    """Prepare one photo. Returns ``(square RGB image, info)``.

    ``info``: ``fov_found`` (the retina was located), ``diameter`` (of the retina, in the
    original photo's pixels) and ``upscaled`` (the square was smaller than ``size`` and had to
    be enlarged).
    """
    img = img.convert("RGB")
    circle = retina_circle(img)
    if circle is None:
        w, h = img.size
        side = max(w, h)
        square = Image.new("RGB", (side, side), (0, 0, 0))
        square.paste(img, ((side - w) // 2, (side - h) // 2))
        diameter = float(side)
    else:
        cx, cy, r = circle
        half = r * MARGIN
        box = tuple(int(round(v)) for v in (cx - half, cy - half, cx + half, cy + half))
        square = img.crop(box)              # outside the photo: filled with black
        side = box[2] - box[0]
        diameter = 2 * r
    out = square.resize((size, size), Image.LANCZOS)
    return out, {"fov_found": circle is not None, "diameter": round(diameter, 1), "upscaled": side < size}


def prepare_file(path, size=SIZE):
    """Open and prepare the photo at ``path``."""
    with Image.open(path) as img:
        return prepare(img, size)


def circle_mask(img):
    """Black out everything outside the retina's circle in a prepared photo.

    ``prepare`` centres the circle, with radius ``size / 2 / MARGIN``, so the same mask fits every
    prepared photo. It keeps ``MASK`` of that radius: the fitted edge can lie a few pixels outside
    the soft edge of the retina. Backgrounds that differ between cameras then look the same.
    """
    a = np.asarray(img.convert("RGB")).copy()
    a[outside_circle(*a.shape[:2])] = 0
    return Image.fromarray(a)


@functools.lru_cache(maxsize=8)
def outside_circle(h, w):
    """Boolean ``(h, w)`` array, ``True`` outside the circle that ``circle_mask`` keeps.
    Computed once per image size, so masking many photos stays fast."""
    r = min(h, w) / 2 / MARGIN * MASK
    yy, xx = np.ogrid[:h, :w]
    out = (yy - (h - 1) / 2) ** 2 + (xx - (w - 1) / 2) ** 2 > r * r
    out.setflags(write=False)
    return out


def centre_offset(img, threshold=30):
    """Vertical and horizontal offset (pixels) of the retina's centre from the image centre,
    measured on a prepared image itself: the middle of its non-dark rows and columns."""
    v = np.asarray(img.convert("RGB")).max(axis=2) > threshold
    rows, cols = np.nonzero(v.any(axis=1))[0], np.nonzero(v.any(axis=0))[0]
    if len(rows) == 0:
        return 0.0, 0.0
    h, w = v.shape
    return (rows[0] + rows[-1]) / 2 - (h - 1) / 2, (cols[0] + cols[-1]) / 2 - (w - 1) / 2
