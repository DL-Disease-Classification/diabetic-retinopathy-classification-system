"""Mock of the DR model service, following the /predict contract (`7_web_app/api_contract.md`, v0.2).

Every answer has exactly the shape the real model will return, but the grade, the confidences and
the heatmap are made up. They are derived from a fingerprint of the photo, so the same photo always
gets the same answer. The photo itself is prepared with the project's real preparation code
(`src/preprocess.py`), so `image_png` is what the real model will see.

Run from the repository root:
    uvicorn app:app --app-dir 7_web_app/backend --reload
"""
import base64
import hashlib
import io
import sys
import time
import uuid
from pathlib import Path

import numpy as np
from fastapi import FastAPI, File, Form, Request, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from PIL import Image, UnidentifiedImageError

REPO_ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO_ROOT))
from src.preprocess import SIZE, circle_mask, prepare  # noqa: E402  (the same preparation as training)

MODEL_VERSION = "mock-0.1"
MAX_BYTES = 10 * 1024 * 1024                  # 10 MB (contract v0.2)
GRADE_NAMES = ["No DR", "Mild", "Moderate", "Severe", "Proliferative"]
GRADE_SHARES = [0.478, 0.099, 0.261, 0.055, 0.107]   # mock grades follow the dataset's real mix
REFERABLE_FROM = 2                            # Moderate or worse: "See an eye doctor"
UNUSABLE_SHARE = 0.10                         # share of photos answered as "too_blurry", to test that screen
TOO_DARK = 20                                 # mean brightness (0-255) below which a photo is "too_dark"

app = FastAPI(
    title="DR model service (mock)",
    version=MODEL_VERSION,
    description="Follows the /predict contract v0.2. Answers are made up but correctly shaped; "
                "the same photo always gets the same answer.",
)
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])


class ServiceError(Exception):
    """An error returned to the app as ``{"error": code, "message": text}``."""

    def __init__(self, status, code, message):
        super().__init__(message)
        self.status, self.code, self.message = status, code, message


@app.exception_handler(ServiceError)
async def service_error(_: Request, exc: ServiceError):
    return JSONResponse(status_code=exc.status, content={"error": exc.code, "message": exc.message})


@app.exception_handler(Exception)
async def internal_error(_: Request, exc: Exception):
    return JSONResponse(status_code=500, content={"error": "internal_error", "message": str(exc)})


@app.get("/health")
def health():
    """Whether the service is up, and which model version it runs."""
    return {"status": "ok", "model_version": MODEL_VERSION}


@app.post("/predict")
async def predict(image: UploadFile | None = File(None), include_heatmap: str = Form("true")):
    """Grade one retina photo (made-up grade, real preparation)."""
    started = time.perf_counter()
    if image is None:
        raise ServiceError(400, "no_image", "The request has no 'image' field.")
    data = await image.read()
    if len(data) > MAX_BYTES:
        raise ServiceError(413, "image_too_large", f"The file is larger than {MAX_BYTES // 2**20} MB.")
    try:
        photo = Image.open(io.BytesIO(data))
        photo.load()
    except (UnidentifiedImageError, OSError):
        raise ServiceError(400, "not_an_image", "The file is not a JPEG or PNG image.")
    if photo.format not in ("JPEG", "PNG"):
        raise ServiceError(400, "not_an_image", "The file is not a JPEG or PNG image.")

    rng = np.random.default_rng(int(hashlib.sha256(data).hexdigest()[:16], 16))
    prepared, info = prepare(photo)
    reason = quality_reason(photo, info, rng)
    answer = {
        "request_id": uuid.uuid4().hex[:8],
        "model_version": MODEL_VERSION,
        "image_usable": reason is None,
        "quality_reason": reason,
        "grade": None, "grade_name": None, "probabilities": None, "referable": None,
        "image_png": None, "heatmap_png": None,
    }
    if reason is None:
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


def wants(value):
    """Read a true/false form field leniently ("false", "0" and "no" mean no)."""
    return str(value).strip().lower() not in ("false", "0", "no")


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


def to_base64_png(img):
    """A PIL image as base64-encoded PNG text."""
    buffer = io.BytesIO()
    img.save(buffer, format="PNG")
    return base64.b64encode(buffer.getvalue()).decode("ascii")
