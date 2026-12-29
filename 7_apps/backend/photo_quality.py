"""Is a photo good enough to grade? The photo quality networks, for the model service.

Three small networks (EfficientNet-B0, 384 px) look at the prepared photo, and their answers are
averaged. `7_apps/02_photo_quality_network.ipynb` trained them, chose the limits below and compared
them with simple measures of brightness and sharpness. A photo is (D-025):

- "very poor": refused at once, without a grade;
- "poor": graded, and refused only if the grade is No DR or Mild;
- "good enough": graded.

Like ENS-03, the networks come from our private Kaggle model and are downloaded once.
"""
import io

import kagglehub
import numpy as np
import torch

import common  # noqa: F401  (makes `src` importable)
from ens03 import CPU, KAGGLE_MODEL
from src import training as T
from src.kaggle_tools import with_retries
from src.preprocess import SIZE
from src.quality import measure

VARIATION = "photo-quality/1"            # the version whose results are in the notebook
EXPECTED = ("efficientnet_b0", 384, 3)   # network, input size and number of networks
# Limits of the notebook, Step 4 ("network")
POOR = 0.7859682465204969                # "Reject" and "very poor" together: above this, the photo is poor
VERY_POOR = 0.4127267301082611           # "very poor" alone: above this, the photo is very poor
# Limits of the simple measures (Step 4, "simple", "poor"): only used to tell the user what is wrong
DARK = 47.1
BLURRY = 0.0138


def load_networks():
    """The three trained networks."""
    path = with_retries(kagglehub.model_download, f"{KAGGLE_MODEL}/pyTorch/{VARIATION}", path="model.pt")
    saved = torch.load(path, map_location="cpu", weights_only=False)         # our own file
    found = (saved["run"]["network"], saved["run"]["size"], len(saved["state_dicts"]))
    if found != EXPECTED:
        raise RuntimeError(f"The photo quality networks are {found} on Kaggle, but we expect {EXPECTED}.")
    networks = []
    for weights in saved["state_dicts"]:
        model = T.make_model(EXPECTED[0], pretrained=False, n_classes=3)
        model.load_state_dict(weights)
        networks.append(model.eval())
    return networks


def quality_scores(networks, jpeg):
    """How poor a prepared photo is, from 0 to 1: ("Reject" and "very poor" together, "very poor" alone)."""
    x = T.to_tensor(T.load_masked(io.BytesIO(jpeg), EXPECTED[1]))[None]
    p = np.mean([T.predict(m, [(x, None)], CPU) for m in networks], axis=0)[0]
    return float(p[1] + p[2]), float(p[2])


def quality_level(poor, very_poor):
    """The level of a photo from its two scores."""
    if very_poor > VERY_POOR:
        return "very poor"
    return "poor" if poor > POOR else "good enough"


def problem(jpeg):
    """What to tell the user about a poor photo: ``too_dark``, ``too_blurry``, or ``poor_quality``
    when it is neither clearly dark nor clearly blurry (for example shadows or uneven light)."""
    values = measure(T.load_masked(io.BytesIO(jpeg), SIZE))
    if values["brightness"] < DARK:
        return "too_dark"
    return "too_blurry" if values["band"] < BLURRY else "poor_quality"
