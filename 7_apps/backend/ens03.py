"""ENS-03, our final model (D-024), for the model service: loading its eight trained networks and
grading one photo with them.

The photo goes through the same steps as in our evaluation (`5_evaluation/01_test_final_model.ipynb`):
preparation at 512 px, saved as JPEG at quality 95, resized to each network's input size, and the
grade probabilities averaged over the 8 networks and 8 flipped and turned versions of the photo.
The heatmap is made as in `6_explainability/01_grad_cam.ipynb`.

The networks come from our private Kaggle model. They are downloaded once and kept in kagglehub's
folder on the computer (`.cache/kagglehub` in the user's home folder), outside the repository.
"""
import io

import kagglehub
import numpy as np
import torch

from common import prepare_upload  # first: it also makes `src` importable
from src import explain as X
from src import training as T
from src.kaggle_tools import with_retries

KAGGLE_MODEL = "malaakbattatt/dr-grading"
KAGGLE_VERSION = 1       # the version of every run that was evaluated: a later upload can't change the service
JPEG_QUALITY = 95        # as our prepared photos (D-018)
CPU = torch.device("cpu")

# The members of ENS-03 (D-024): network, input size and output, checked against the downloaded files
MEMBERS = {
    "EXP-002": ("efficientnet_b0", 384, "classes"),
    "EXP-003": ("efficientnet_b0", 512, "classes"),
    "EXP-004": ("efficientnet_b0", 384, "classes"),
    "EXP-005": ("efficientnet_b0", 384, "classes"),
    "EXP-006": ("efficientnet_b0", 384, "classes"),
    "EXP-008": ("efficientnet_b3", 384, "classes"),
    "EXP-009": ("efficientnet_b0", 384, "classes"),
    "EXP-010": ("efficientnet_b0", 384, "number"),
}


def load_members():
    """The eight trained networks. Files that are already on the computer are not downloaded
    again, and then neither the internet nor a Kaggle token is needed."""
    members = []
    for run, expected in MEMBERS.items():
        path = with_retries(kagglehub.model_download,
                            f"{KAGGLE_MODEL}/pyTorch/{run.lower()}/{KAGGLE_VERSION}", path="model.pt")
        saved = torch.load(path, map_location="cpu", weights_only=False)     # our own file
        cfg = saved["run"]
        network, size, head = cfg["network"], cfg["size"], cfg.get("head", "classes")
        if (network, size, head) != expected:
            raise RuntimeError(f"{run} is {(network, size, head)} on Kaggle, but we expect {expected}.")
        model = T.make_model(network, pretrained=False, head=head)
        model.load_state_dict(saved["state_dict"])
        members.append({"run": run, "model": model.eval(), "size": size, "head": head})
    return members


def prepare_photo(photo):
    """One photo, prepared as our training photos: the prepared photo as a JPEG file in memory,
    and whether a retina was found."""
    prepared, info = prepare_upload(photo)
    buffer = io.BytesIO()
    prepared.save(buffer, format="JPEG", quality=JPEG_QUALITY)
    return buffer.getvalue(), info["fov_found"]


def grade_photo(members, jpeg, heatmap=True):
    """ENS-03's answer for a prepared photo: its five grade probabilities, and the heatmap for the
    most probable grade as an array of 512 x 512 values from 0 to 1 (``None`` if not asked for)."""
    inputs = {size: T.to_tensor(T.load_masked(io.BytesIO(jpeg), size))[None]
              for size in {m["size"] for m in members}}
    probs = np.mean([T.predict(m["model"], [(inputs[m["size"]], None)], CPU, head=m["head"], tta=True)
                     for m in members], axis=0)[0].astype(np.float64)
    probs = probs / probs.sum()
    if not heatmap:
        return probs, None
    grade = int(probs.argmax())
    maps = [X.grad_cam(m["model"], inputs[m["size"]], [grade], head=m["head"]) for m in members]
    return probs, X.combine(maps)[0]
