"""The DR model service: grades one retina photo with ENS-03, our final model (D-024), and explains
the grade with a heatmap. It follows the /predict contract (`7_apps/api_contract.md`, v0.3).

The first start downloads the networks from our private Kaggle model, which needs a Kaggle token
(see README.md). While they load, `/health` says "loading" and `/predict` answers `model_loading`.
Photos are graded one at a time, in the order they arrive, and are not kept.

Run from the repository root:
    uvicorn service:app --app-dir 7_apps/backend
"""
import asyncio
import io
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from contextlib import asynccontextmanager

from fastapi import File, Form, UploadFile
from PIL import Image

import ens03
from common import (GRADE_NAMES, REFERABLE_FROM, ServiceError, log, make_app, new_answer, read_photo,
                    to_base64_png, wants)
from src.explain import heatmap_rgba
from src.preprocess import SIZE
from src.training import load_masked

MODEL_VERSION = "ens-03-1.0"                      # raised whenever the same photo could get another answer
STATE = {"status": "loading", "members": None}    # "loading", then "ok" or "error"
WORKER = ThreadPoolExecutor(max_workers=1)        # one photo at a time; /health still answers meanwhile


def load():
    """Load the networks (in the background, so that the service can already answer)."""
    started = time.perf_counter()
    try:
        STATE["members"] = ens03.load_members()
        STATE["status"] = "ok"
        log.info("ENS-03 is ready: %d networks in %.0f s", len(STATE["members"]), time.perf_counter() - started)
    except Exception:
        STATE["status"] = "error"
        log.exception("ENS-03 could not be loaded. Check the internet connection and the Kaggle token "
                      "(7_apps/backend/README.md), then start the service again.")


@asynccontextmanager
async def lifespan(_):
    threading.Thread(target=load, daemon=True).start()
    yield


app = make_app(
    title="DR model service",
    version=MODEL_VERSION,
    description="Grades one retina photo with ENS-03 and explains the grade with a heatmap. Follows the "
                "/predict contract v0.3. A research project, not a medical device.",
    lifespan=lifespan,
)


@app.get("/health")
def health():
    """Whether the model is ready, and which model version the service runs."""
    return {"status": STATE["status"], "model_version": MODEL_VERSION}


@app.post("/predict")
async def predict(image: UploadFile | None = File(None), include_heatmap: str = Form("true")):
    """Grade one retina photo."""
    started = time.perf_counter()
    if STATE["status"] == "loading":
        raise ServiceError(503, "model_loading", "The model is still loading: try again in a few seconds.")
    if STATE["status"] == "error":
        raise ServiceError(503, "model_unavailable", "The model could not be loaded: see the service's log.")
    _, photo = await read_photo(image)
    answer = await asyncio.get_running_loop().run_in_executor(WORKER, make_answer, photo, wants(include_heatmap))
    answer["processing_ms"] = int((time.perf_counter() - started) * 1000)
    return answer


def make_answer(photo, heatmap):
    """The answer for one photo, without its time."""
    jpeg, retina_found = ens03.prepare_photo(photo)
    if not retina_found:
        return new_answer(MODEL_VERSION, "not_a_retina")
    probs, cam = ens03.grade_photo(STATE["members"], jpeg, heatmap)
    grade = int(probs.argmax())
    answer = new_answer(MODEL_VERSION)
    answer.update({
        "grade": grade,
        "grade_name": GRADE_NAMES[grade],
        "probabilities": [float(p) for p in probs],
        "referable": grade >= REFERABLE_FROM,
        "image_png": to_base64_png(Image.fromarray(load_masked(io.BytesIO(jpeg), SIZE))),
        "heatmap_png": to_base64_png(Image.fromarray(heatmap_rgba(cam))) if heatmap else None,
    })
    return answer
