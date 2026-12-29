"""Mock of the DR model service, following the /predict contract (`7_apps/api_contract.md`, v0.3).

Every answer has exactly the shape the real model returns (`service.py`), but the grade, the
confidences and the heatmap are made up. They are derived from a fingerprint of the photo, so the
same photo always gets the same answer. The photo itself is prepared with the project's real
preparation code (`src/preprocess.py`), so `image_png` looks as in the real service.

Run from the repository root:
    uvicorn app:app --app-dir 7_apps/backend --reload
"""
import hashlib
import time

import numpy as np
from fastapi import File, Form, UploadFile
from PIL import Image

from common import (GRADE_NAMES, REFERABLE_FROM, make_app, new_answer, prepare_upload, read_photo,
                    to_base64_png, wants)
from src.preprocess import SIZE, circle_mask

MODEL_VERSION = "mock-0.2"
GRADE_SHARES = [0.478, 0.099, 0.261, 0.055, 0.107]   # mock grades follow the dataset's real mix
UNUSABLE_SHARE = 0.10                         # share of photos answered as "too_blurry", to test that screen
TOO_DARK = 20                                 # mean brightness (0-255) below which a photo is "too_dark"

app = make_app(
    title="DR model service (mock)",
    version=MODEL_VERSION,
    description="Follows the /predict contract v0.3. Answers are made up but correctly shaped; "
                "the same photo always gets the same answer.",
)


@app.get("/health")
def health():
    """Whether the service is up, and which model version it runs."""
    return {"status": "ok", "model_version": MODEL_VERSION}


@app.post("/predict")
async def predict(image: UploadFile | None = File(None), include_heatmap: str = Form("true")):
    """Grade one retina photo (made-up grade, real preparation)."""
    started = time.perf_counter()
    data, photo = await read_photo(image)
    rng = np.random.default_rng(int(hashlib.sha256(data).hexdigest()[:16], 16))
    prepared, info = prepare_upload(photo)
    answer = new_answer(MODEL_VERSION, quality_reason(photo, info, rng))
    if answer["image_usable"]:
        grade = int(rng.choice(5, p=GRADE_SHARES))
        answer.update({
            "grade": grade,
            "grade_name": GRADE_NAMES[grade],
            "probabilities": mock_probabilities(grade, rng),
            "referable": grade >= REFERABLE_FROM,
            "image_png": to_base64_png(circle_mask(prepared)),
            "heatmap_png": to_base64_png(mock_heatmap(rng)) if wants(include_heatmap) else None,
        })
    answer["processing_ms"] = int((time.perf_counter() - started) * 1000)
    return answer


def quality_reason(photo, info, rng):
    """Why a photo cannot be graded, or ``None``. ``too_blurry`` is a mock: about 1 photo in 10."""
    if not info["fov_found"]:
        return "not_a_retina"
    small = photo.convert("RGB")
    small.thumbnail((256, 256))
    if np.asarray(small).mean() < TOO_DARK:
        return "too_dark"
    if rng.random() < UNUSABLE_SHARE:
        return "too_blurry"
    return None


def mock_probabilities(grade, rng):
    """Five confidences adding up to 1, highest for ``grade``."""
    alpha = np.full(5, 0.6)
    alpha[grade] += 6
    p = rng.dirichlet(alpha)
    top = int(np.argmax(p))
    p[[grade, top]] = p[[top, grade]]                 # make sure the chosen grade is the highest
    p = np.round(p, 3)
    p[grade] = round(1 - (p.sum() - p[grade]), 3)     # rounded values still add up to 1
    return [float(v) for v in p]


def mock_heatmap(rng):
    """A transparent ``SIZE`` x ``SIZE`` layer with one to three warm spots inside the retina."""
    yy, xx = np.mgrid[:SIZE, :SIZE].astype(np.float32)
    centre, radius = (SIZE - 1) / 2, SIZE / 2 * 0.9
    heat = np.zeros((SIZE, SIZE), np.float32)
    for _ in range(int(rng.integers(1, 4))):
        angle, dist = rng.uniform(0, 2 * np.pi), rng.uniform(0, 0.6) * radius
        cy, cx = centre + dist * np.sin(angle), centre + dist * np.cos(angle)
        width = rng.uniform(0.08, 0.18) * SIZE
        heat += rng.uniform(0.5, 1.0) * np.exp(-((yy - cy) ** 2 + (xx - cx) ** 2) / (2 * width ** 2))
    heat = np.clip(heat / heat.max(), 0, 1)
    heat[(yy - centre) ** 2 + (xx - centre) ** 2 > radius ** 2] = 0
    rgba = np.zeros((SIZE, SIZE, 4), np.uint8)
    rgba[..., 0] = 255                                         # red to yellow as the heat falls
    rgba[..., 1] = (255 * (1 - heat)).astype(np.uint8)
    rgba[..., 3] = (200 * heat).astype(np.uint8)               # transparent where there is no heat
    return Image.fromarray(rgba, "RGBA")
