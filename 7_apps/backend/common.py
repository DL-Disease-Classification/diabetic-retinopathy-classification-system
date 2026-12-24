"""What the mock and the real model service share, so that both follow the /predict contract
(`7_apps/api_contract.md`, v0.3) in the same way: reading the photo, the errors, and access from
browser apps.
"""
import base64
import io
import logging
import sys
import uuid
from pathlib import Path

import numpy as np
from fastapi import FastAPI
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from PIL import Image, ImageOps
from starlette.exceptions import HTTPException

REPO_ROOT = Path(__file__).resolve().parents[2]
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))            # so that `src` can be imported

from src.preprocess import prepare  # noqa: E402  (the same preparation as training)

MAX_BYTES = 10 * 1024 * 1024                      # 10 MB
GRADE_NAMES = ["No DR", "Mild", "Moderate", "Severe", "Proliferative"]
REFERABLE_FROM = 2                                # Moderate or worse: "See an eye doctor"
log = logging.getLogger("uvicorn.error")          # the service's own log, in its window


class ServiceError(Exception):
    """An error returned to the app as ``{"error": code, "message": text}``."""

    def __init__(self, status, code, message):
        super().__init__(message)
        self.status, self.code, self.message = status, code, message


def error_answer(status, code, message):
    return JSONResponse(status_code=status, content={"error": code, "message": message})


def make_app(**details):
    """A FastAPI app whose errors all have the contract's shape, and which browser apps may call."""
    app = FastAPI(**details)

    @app.exception_handler(ServiceError)
    async def service_error(_, exc):
        return error_answer(exc.status, exc.code, exc.message)

    @app.exception_handler(RequestValidationError)
    async def invalid_field(_, exc):
        if any("image" in error["loc"] for error in exc.errors()):
            return error_answer(400, "no_image", "The 'image' field is not a file.")
        return error_answer(400, "bad_request", "A field of the request can't be read.")

    @app.exception_handler(HTTPException)
    async def invalid_request(_, exc):
        return error_answer(exc.status_code, "bad_request", str(exc.detail))

    @app.middleware("http")
    async def unexpected_error(request, call_next):
        try:
            return await call_next(request)
        except Exception:
            log.exception("Unexpected error")     # the details stay in the service's log
            return error_answer(500, "internal_error", "Something went wrong in the service: see its log.")

    # Added last, so it wraps everything above: browser apps can read the errors too.
    app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])
    return app


async def read_photo(image):
    """The uploaded file's bytes and the photo in it, turned upright if the phone saved it turned.

    Some phones save JPEG photos with a second, smaller picture inside (Pillow calls these files
    "MPO"). They are JPEG files, and the main photo is used."""
    if image is None:
        raise ServiceError(400, "no_image", "The request has no 'image' field.")
    data = await image.read()
    if len(data) > MAX_BYTES:
        raise ServiceError(413, "image_too_large", f"The file is larger than {MAX_BYTES // 2**20} MB.")
    try:
        photo = Image.open(io.BytesIO(data), formats=("JPEG", "PNG"))
        photo.load()
        photo = ImageOps.exif_transpose(photo)
    except Image.DecompressionBombError:
        raise ServiceError(413, "image_too_large", "The photo has too many pixels.")
    except Exception:                             # broken files fail in many different ways
        raise ServiceError(400, "not_an_image", "The file is not a JPEG or PNG image.")
    return data, photo


def trim_light_border(photo, light=200, share=0.9, most=0.25):
    """The photo without a plain light border, such as the white edge of a screenshot. A row or
    column belongs to the border when at least ``share`` of it is brighter than ``light``; at most
    ``most`` of the photo is cut from each side."""
    is_light = np.asarray(photo.convert("RGB")).min(axis=2) > light

    def edge(lines):
        n = 0
        while n < int(most * len(lines)) and lines[n].mean() >= share:
            n += 1
        return n + 2 if n else 0                  # two more pixels: the border's soft edge

    top, bottom = edge(is_light), edge(is_light[::-1])
    rows = is_light[top:len(is_light) - bottom].T
    left, right = edge(rows), edge(rows[::-1])
    return photo.crop((left, top, photo.width - right, photo.height - bottom))


def prepare_upload(photo):
    """``prepare`` for an uploaded photo. If no retina is found, a plain light border is cut off
    and it is tried once more. Photos in which the retina is found at once are not changed."""
    prepared, info = prepare(photo)
    if not info["fov_found"]:
        trimmed = trim_light_border(photo)
        if trimmed.size != photo.size:
            prepared, info = prepare(trimmed)
    return prepared, info


def new_answer(model_version, quality_reason=None):
    """An answer with every field of the contract, still without a grade."""
    return {
        "request_id": uuid.uuid4().hex[:8],
        "model_version": model_version,
        "image_usable": quality_reason is None,
        "quality_reason": quality_reason,
        "grade": None, "grade_name": None, "probabilities": None, "referable": None,
        "image_png": None, "heatmap_png": None,
    }


def wants(value):
    """Read a true/false form field leniently ("false", "0" and "no" mean no)."""
    return str(value).strip().lower() not in ("false", "0", "no")


def to_base64_png(img):
    """A PIL image as base64-encoded PNG text."""
    buffer = io.BytesIO()
    img.save(buffer, format="PNG")
    return base64.b64encode(buffer.getvalue()).decode("ascii")
