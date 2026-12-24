"""Checks that the mock service follows the /predict contract (v0.3). Run: python -m pytest 7_apps/backend"""
import asyncio
import base64
import io

import numpy as np
from fastapi.testclient import TestClient
from PIL import Image, ImageDraw

from app import MODEL_VERSION, app
from common import GRADE_NAMES, prepare_upload, read_photo
from src.preprocess import prepare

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


def test_phone_jpeg_with_a_second_picture_inside():
    photo = Image.open(io.BytesIO(fundus(1)))
    buffer = io.BytesIO()
    photo.save(buffer, format="MPO", save_all=True, append_images=[photo.resize((90, 70))])
    assert Image.open(io.BytesIO(buffer.getvalue())).format == "MPO"
    assert post(buffer.getvalue()).status_code == 200


def test_turned_phone_photo_is_shown_upright():
    # A photo with a mark at the top, saved lying on its side with the note "turn me" (EXIF)
    photo = Image.open(io.BytesIO(fundus(1))).copy()
    ImageDraw.Draw(photo).ellipse((400, 60, 500, 160), fill=(255, 255, 200))
    exif = Image.Exif()
    exif[0x0112] = 6
    plain, turned = io.BytesIO(), io.BytesIO()
    photo.save(plain, format="PNG")
    photo.transpose(Image.Transpose.ROTATE_90).save(turned, format="PNG", exif=exif)
    a, b = (asyncio.run(read_photo(FakeUpload(f.getvalue())))[1] for f in (plain, turned))
    assert a.size == b.size and np.array_equal(np.asarray(a), np.asarray(b))


class FakeUpload:
    def __init__(self, data):
        self.data = data

    async def read(self):
        return self.data


def test_screenshot_with_a_white_edge():
    photo = Image.open(io.BytesIO(fundus(1)))
    screenshot = Image.new("RGB", (photo.width + 45, photo.height + 30), "white")
    screenshot.paste(photo, (30, 12))
    assert not prepare(screenshot)[1]["fov_found"]
    found, info = prepare_upload(screenshot)
    assert info["fov_found"]
    difference = np.abs(np.asarray(found).astype(int) - np.asarray(prepare(photo)[0])).mean()
    assert difference < 2                         # the same retina, in the same place


def test_a_photo_with_a_retina_is_prepared_as_in_training():
    photo = Image.open(io.BytesIO(fundus(2)))
    assert np.array_equal(np.asarray(prepare_upload(photo)[0]), np.asarray(prepare(photo)[0]))


def test_white_page_is_not_a_retina():
    buffer = io.BytesIO()
    Image.new("RGB", (600, 600), "white").save(buffer, format="PNG")
    assert post(buffer.getvalue()).json()["quality_reason"] == "not_a_retina"


def test_image_sent_as_text():
    r = client.post("/predict", data={"image": "eye.jpg"})
    assert r.status_code == 400 and r.json()["error"] == "no_image"


def test_broken_photo():
    r = post(fundus(1)[:2000])
    assert r.status_code == 400 and r.json()["error"] == "not_an_image"


def test_photo_with_too_many_pixels(monkeypatch):
    monkeypatch.setattr(Image, "MAX_IMAGE_PIXELS", 1000)
    r = post(fundus(1))
    assert r.status_code == 413 and r.json()["error"] == "image_too_large"


def test_unknown_address_has_the_contracts_shape():
    r = client.get("/nothing-here")
    assert r.status_code == 404 and set(r.json()) == {"error", "message"}


def test_browser_apps_can_read_unexpected_errors(monkeypatch):
    def broken(*_):
        raise RuntimeError("a private detail")
    monkeypatch.setattr("app.prepare_upload", broken)
    r = client.post("/predict", files={"image": ("eye.jpg", fundus(1), "image/jpeg")},
                    headers={"Origin": "http://localhost:5000"})
    assert r.status_code == 500 and r.json()["error"] == "internal_error"
    assert "private" not in r.text and r.headers["access-control-allow-origin"] == "*"
