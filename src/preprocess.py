"""Image preparation, shared by training and the model service (D-018).

Every photo is prepared the same way:
1. **Crop** to the retina: the bounding box of the field of view (``duplicates.field_of_view``),
   found on a reduced copy for speed and scaled back to the full photo.
2. **Make square without squashing:** the shorter side is padded with black, centred.
3. **Resize** to ``SIZE`` x ``SIZE`` (512 px, the largest input allowed by D-013).

If no field of view can be found (no visible edge), the whole photo is used, padded to square.
"""
import numpy as np
from PIL import Image

from src.duplicates import field_of_view

SIZE = 512
FOV_SIZE = 512          # the field of view is found on a copy at most this large


def retina_box(img):
    """``(left, top, right, bottom)`` of the retina in a PIL image, or ``None`` if no field of view is found."""
    small = img.copy()
    small.thumbnail((FOV_SIZE, FOV_SIZE))
    mask, _ = field_of_view(np.asarray(small))
    if mask.all():                       # field_of_view found no edge and returned the whole image
        return None
    ys, xs = np.nonzero(mask)
    if len(xs) == 0:
        return None
    sx, sy = img.width / small.width, img.height / small.height
    left, top = int(np.floor(xs.min() * sx)), int(np.floor(ys.min() * sy))
    right, bottom = int(np.ceil((xs.max() + 1) * sx)), int(np.ceil((ys.max() + 1) * sy))
    return max(left, 0), max(top, 0), min(right, img.width), min(bottom, img.height)


def prepare(img, size=SIZE):
    """Prepare one photo. Returns ``(square RGB image, info)``.

    ``info``: ``fov_found`` (the retina was located), ``crop_w`` / ``crop_h`` (size of the crop
    before padding) and ``upscaled`` (the square was smaller than ``size`` and had to be enlarged).
    """
    img = img.convert("RGB")
    box = retina_box(img)
    if box is not None:
        img = img.crop(box)
    w, h = img.size
    side = max(w, h)
    square = Image.new("RGB", (side, side), (0, 0, 0))
    square.paste(img, ((side - w) // 2, (side - h) // 2))
    out = square.resize((size, size), Image.LANCZOS)
    return out, {"fov_found": box is not None, "crop_w": w, "crop_h": h, "upscaled": side < size}


def prepare_file(path, size=SIZE):
    """Open and prepare the photo at ``path``."""
    with Image.open(path) as img:
        return prepare(img, size)
