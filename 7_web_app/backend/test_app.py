"""Checks that the mock service follows the /predict contract (v0.2). Run: python -m pytest 7_web_app/backend"""
import base64
import io

import numpy as np
from fastapi.testclient import TestClient
from PIL import Image, ImageDraw

from app import GRADE_NAMES, MODEL_VERSION, app

client = TestClient(app)
FIELDS = ["request_id", "model_version", "image_usable", "quality_reason", "grade", "grade_name",
          "probabilities", "referable", "image_png", "heatmap_png", "processing_ms"]


def fundus(seed, size=(900, 700), fmt="JPEG"):
    """A retina-like photo: an orange disc with a few vessels on black, cut at the top and bottom."""
    rng = np.random.default_rng(seed)
    img = Image.new("RGB", size)
    d = ImageDraw.Draw(img)
    r = 380
    cx, cy = size[0] // 2, size[1] // 2
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(200, 110, 50))
    for _ in range(6):
        d.line([tuple(rng.integers(150, 750, 2)) for _ in range(3)], fill=(140, 40, 30), width=6)
    buffer = io.BytesIO()
    img.save(buffer, format=fmt)
    return buffer.getvalue()


def post(data, name="eye.jpg", mime="image/jpeg", **form):
    return client.post("/predict", files={"image": (name, data, mime)}, data=form)


def usable_answer():
    """The first of a few test photos that the mock does not answer as 'too_blurry'."""
    for seed in range(20):
        data = fundus(seed)
        r = post(data)
        if r.json()["image_usable"]:
            return data, r.json()
    raise AssertionError("no usable answer among 20 test photos")


def png(text):
    return Image.open(io.BytesIO(base64.b64decode(text)))


def test_health():
    r = client.get("/health")
    assert r.status_code == 200 and r.json() == {"status": "ok", "model_version": MODEL_VERSION}


def test_usable_photo_has_every_field_in_the_contract():
    _, a = usable_answer()
    assert list(a) == FIELDS
    assert a["quality_reason"] is None and a["model_version"] == MODEL_VERSION
    assert a["grade"] in range(5) and a["grade_name"] == GRADE_NAMES[a["grade"]]
    p = a["probabilities"]
    assert len(p) == 5 and abs(sum(p) - 1) < 1e-6 and int(np.argmax(p)) == a["grade"]
    assert a["referable"] == (a["grade"] >= 2)
    assert png(a["image_png"]).size == (512, 512) and png(a["image_png"]).mode == "RGB"
    assert png(a["heatmap_png"]).size == (512, 512) and png(a["heatmap_png"]).mode == "RGBA"
    assert isinstance(a["processing_ms"], int)


def test_same_photo_same_answer():
    data, a = usable_answer()
    b = post(data).json()
    keep = [f for f in FIELDS if f not in ("request_id", "processing_ms")]
    assert {f: a[f] for f in keep} == {f: b[f] for f in keep}
    assert a["request_id"] != b["request_id"]


def test_heatmap_can_be_left_out():
    data, _ = usable_answer()
    a = post(data, include_heatmap="false").json()
    assert a["heatmap_png"] is None and a["image_png"] is not None


def test_png_photos_are_accepted():
    r = post(fundus(1, fmt="PNG"), name="eye.png", mime="image/png")
    assert r.status_code == 200


def test_some_photos_are_answered_as_too_blurry():
    reasons = [post(fundus(seed)).json()["quality_reason"] for seed in range(60)]
    assert "too_blurry" in reasons and reasons.count(None) > 40


def test_black_photo_is_not_a_retina():
    buffer = io.BytesIO()
    Image.new("RGB", (600, 600)).save(buffer, format="JPEG")
    a = post(buffer.getvalue()).json()
    assert a["image_usable"] is False and a["quality_reason"] == "not_a_retina"
    assert all(a[f] is None for f in ("grade", "grade_name", "probabilities", "referable", "image_png", "heatmap_png"))


def test_no_image():
    r = client.post("/predict", data={"include_heatmap": "true"})
    assert r.status_code == 400 and r.json()["error"] == "no_image"


def test_not_an_image():
    r = post(b"hello, this is not a photo", name="notes.txt", mime="text/plain")
    assert r.status_code == 400 and r.json()["error"] == "not_an_image"


def test_gif_is_not_accepted():
    buffer = io.BytesIO()
    Image.new("RGB", (50, 50)).save(buffer, format="GIF")
    r = post(buffer.getvalue(), name="eye.gif", mime="image/gif")
    assert r.status_code == 400 and r.json()["error"] == "not_an_image"


def test_image_too_large():
    r = post(b"\xff" * (10 * 1024 * 1024 + 1))
    assert r.status_code == 413 and r.json()["error"] == "image_too_large"
