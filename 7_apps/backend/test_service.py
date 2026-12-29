"""Checks the real service from start to answer, without Kaggle: the eight networks have the right
structure but random weights, and the photos are made up. Run: python -m pytest 7_apps/backend"""
import io
import threading
import time
from concurrent.futures import ThreadPoolExecutor

import numpy as np
import pytest

pytest.importorskip("torch", reason="the real service needs requirements-service.txt")
pytest.importorskip("kagglehub", reason="the real service needs requirements-service.txt")
import torch
from fastapi.testclient import TestClient
from PIL import Image, ImageEnhance, ImageFilter

import ens03
import photo_quality
import service
from common import GRADE_NAMES
from src import training as T
from test_app import FIELDS, fundus, png


@pytest.fixture(scope="module")
def downloads(tmp_path_factory):
    """Stands in for Kaggle: files like our saved models, with random weights."""
    folder, files = tmp_path_factory.mktemp("models"), {}
    torch.manual_seed(0)
    for run, (network, size, head) in ens03.MEMBERS.items():
        model = T.make_model(network, pretrained=False, head=head)
        cfg = {"id": run, "network": network, "size": size}
        if run in ("EXP-008", "EXP-009", "EXP-010"):       # earlier runs were saved without a 'head'
            cfg["head"] = head
        files[f"malaakbattatt/dr-grading/pyTorch/{run.lower()}/1"] = folder / f"{run}.pt"
        torch.save({"state_dict": model.state_dict(), "run": cfg}, folder / f"{run}.pt")
    networks = [T.make_model("efficientnet_b0", pretrained=False, n_classes=3) for _ in range(3)]
    files["malaakbattatt/dr-grading/pyTorch/photo-quality/1"] = folder / "quality.pt"
    torch.save({"state_dicts": [m.state_dict() for m in networks], "run": {"network": "efficientnet_b0", "size": 384}},
               folder / "quality.pt")
    return lambda handle, path: str(files[handle])


@pytest.fixture(scope="module")
def client(downloads):
    with pytest.MonkeyPatch.context() as patch:
        patch.setattr(ens03.kagglehub, "model_download", downloads)
        with TestClient(service.app) as c:
            for _ in range(600):
                if c.get("/health").json()["status"] != "loading":
                    break
                time.sleep(0.1)
            yield c


def post(client, data, **form):
    return client.post("/predict", files={"image": ("eye.jpg", data, "image/jpeg")}, data=form)


def test_health(client):
    assert client.get("/health").json() == {"status": "ok", "model_version": service.MODEL_VERSION}
    assert not service.MODEL_VERSION.startswith("mock")    # the app marks "mock" results as made up


def test_answer_has_every_field_in_the_contract(client):
    r = post(client, fundus(1))
    a = r.json()
    assert r.status_code == 200 and list(a) == FIELDS
    assert a["image_usable"] is True and a["quality_reason"] is None
    p = a["probabilities"]
    assert len(p) == 5 and abs(sum(p) - 1) < 1e-6 and int(np.argmax(p)) == a["grade"]
    assert a["grade_name"] == GRADE_NAMES[a["grade"]] and a["referable"] == (a["grade"] >= 2)
    assert png(a["image_png"]).size == (512, 512) and png(a["image_png"]).mode == "RGB"
    assert png(a["heatmap_png"]).size == (512, 512) and png(a["heatmap_png"]).mode == "RGBA"
    assert a["processing_ms"] > 0


def test_same_probabilities_as_the_evaluation_code(client, tmp_path):
    """The service must give what our notebooks give for the same photo: `FundusDataset`, `predict`
    with TTA for every member, then the average."""
    jpeg, _ = ens03.prepare_photo(Image.open(io.BytesIO(fundus(2))))
    (tmp_path / "eye.jpg").write_bytes(jpeg)
    table = T.pd.DataFrame({"prepared_file": ["eye.jpg"], "label": [0]})
    expected = np.mean([T.predict(m["model"], torch.utils.data.DataLoader(
        T.FundusDataset(table, tmp_path, m["size"], train=False)), torch.device("cpu"), head=m["head"], tta=True)
        for m in service.STATE["members"]], axis=0)[0]
    assert np.allclose(post(client, fundus(2)).json()["probabilities"], expected, atol=1e-6)


def test_heatmap_can_be_left_out(client):
    a = post(client, fundus(1), include_heatmap="false").json()
    assert a["heatmap_png"] is None and a["image_png"] is not None and a["grade"] is not None


def test_black_photo_is_not_a_retina(client):
    buffer = io.BytesIO()
    Image.new("RGB", (600, 600)).save(buffer, format="JPEG")
    a = post(client, buffer.getvalue()).json()
    assert list(a) == FIELDS and a["image_usable"] is False and a["quality_reason"] == "not_a_retina"
    assert a["grade"] is None and a["image_png"] is None


def set_answers(monkeypatch, scores, grade):
    """Make the quality networks and ENS-03 give chosen answers."""
    probs = np.full(5, 0.1)
    probs[grade] = 0.6
    graded = []
    monkeypatch.setattr(photo_quality, "quality_scores", lambda *_: scores)
    monkeypatch.setattr(ens03, "grade_photo", lambda *_: graded.append(1) or probs)
    return graded


EMPTY = ("grade", "grade_name", "probabilities", "referable", "image_png", "heatmap_png")


@pytest.mark.parametrize("grade", range(5))
def test_very_poor_photo_is_refused_without_grading(client, monkeypatch, grade):
    graded = set_answers(monkeypatch, (0.99, 0.9), grade)
    a = post(client, fundus(1)).json()
    assert list(a) == FIELDS and a["image_usable"] is False and all(a[f] is None for f in EMPTY)
    assert a["quality_reason"] in ("too_dark", "too_blurry", "poor_quality") and not graded


@pytest.mark.parametrize("grade", range(5))
def test_poor_photo_is_refused_only_without_referable_dr(client, monkeypatch, grade):
    set_answers(monkeypatch, (0.9, 0.1), grade)
    a = post(client, fundus(1)).json()
    if grade >= 2:
        assert a["image_usable"] is True and a["quality_reason"] is None
        assert a["grade"] == grade and a["referable"] is True and a["heatmap_png"] is not None
    else:
        assert a["image_usable"] is False and all(a[f] is None for f in EMPTY)


@pytest.mark.parametrize("grade", range(5))
def test_good_photo_is_never_refused(client, monkeypatch, grade):
    set_answers(monkeypatch, (0.5, 0.1), grade)
    a = post(client, fundus(1), include_heatmap="false").json()
    assert a["image_usable"] is True and a["grade"] == grade


def test_reason_of_a_poor_photo():
    photo = Image.open(io.BytesIO(fundus(1)))
    dark, blurry = ImageEnhance.Brightness(photo).enhance(0.2), photo.filter(ImageFilter.GaussianBlur(25))
    reasons = [photo_quality.problem(ens03.prepare_photo(p)[0]) for p in (dark, blurry, photo)]
    assert reasons == ["too_dark", "too_blurry", "poor_quality"]


def test_quality_scores_are_the_same_as_in_the_notebook(client, tmp_path):
    jpeg, _ = ens03.prepare_photo(Image.open(io.BytesIO(fundus(2))))
    (tmp_path / "eye.jpg").write_bytes(jpeg)
    table = T.pd.DataFrame({"prepared_file": ["eye.jpg"], "label": [0]})
    p = np.mean([T.predict(m, torch.utils.data.DataLoader(T.FundusDataset(table, tmp_path, 384, train=False)),
                           torch.device("cpu")) for m in service.STATE["quality"]], axis=0)[0]
    assert np.allclose(photo_quality.quality_scores(service.STATE["quality"], jpeg), (p[1] + p[2], p[2]), atol=1e-6)


def test_errors(client):
    assert client.post("/predict").json()["error"] == "no_image"
    assert post(client, b"not a photo").json()["error"] == "not_an_image"


def test_photos_sent_together_each_get_their_own_answer(client):
    photos = [fundus(seed) for seed in (3, 4)]
    alone = [post(client, d).json() for d in photos]
    with ThreadPoolExecutor(2) as pool:
        together = list(pool.map(lambda d: post(client, d).json(), photos))
    for a, b in zip(alone, together):
        assert a["probabilities"] == b["probabilities"] and a["image_png"] == b["image_png"]


def test_health_answers_while_a_photo_is_graded(client):
    sender = threading.Thread(target=post, args=(client, fundus(5)))
    sender.start()
    time.sleep(0.5)
    started = time.perf_counter()
    assert client.get("/health").json()["status"] == "ok"
    waited, still_grading = time.perf_counter() - started, sender.is_alive()
    sender.join()
    assert still_grading and waited < 1


@pytest.mark.parametrize("status, code", [("loading", "model_loading"), ("error", "model_unavailable")])
def test_model_not_ready(client, monkeypatch, status, code):
    monkeypatch.setitem(service.STATE, "status", status)
    r = post(client, fundus(1))
    assert r.status_code == 503 and r.json()["error"] == code
    assert client.get("/health").json()["status"] == status


def test_failed_download_is_reported(monkeypatch):
    def no_internet(*_, **__):
        raise ConnectionError("no internet")
    monkeypatch.setattr(ens03.kagglehub, "model_download", no_internet)
    monkeypatch.setattr(service, "STATE", {"status": "loading", "members": None, "quality": None})
    service.load()
    assert service.STATE["status"] == "error"


def test_a_different_network_is_refused(downloads, monkeypatch):
    monkeypatch.setattr(ens03.kagglehub, "model_download", downloads)
    monkeypatch.setitem(ens03.MEMBERS, "EXP-002", ("efficientnet_b0", 512, "classes"))
    with pytest.raises(RuntimeError, match="EXP-002"):
        ens03.load_members()
