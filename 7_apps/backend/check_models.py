"""Checks that this computer gives ENS-03's saved answers, with the real trained networks.

It takes 10 validation photos (2 of each grade, drawn with seed 42), grades them with the service's
own code (`ens03.py`), and compares the result with the predictions we saved when we chose ENS-03
(`4_modeling/05_final_combination.ipynb`). It also measures the time per photo.

What we check (decided before running):
- the same grade as the saved one for all 10 photos;
- no probability differs by more than 0.02. Small differences are expected: the saved predictions
  were made on a GPU in 16-bit, and this computer calculates in 32-bit.

The photos and networks come from our private Kaggle dataset and model, so a Kaggle token is needed
the first time. They stay in kagglehub's folder on the computer, outside the repository.

Run from the repository root:
    python 7_apps/backend/check_models.py
"""
import time
from pathlib import Path

import kagglehub
import numpy as np
import pandas as pd

import ens03
from common import GRADE_NAMES
from src.kaggle_tools import with_retries

SAVED = f"{ens03.KAGGLE_MODEL}/pyTorch/tta/2"                  # the version that holds ENS-03's predictions
PHOTOS = "malaakbattatt/dr-prepared-512/versions/1"            # our prepared photos (D-018)
PER_GRADE = 2
MAX_DIFFERENCE = 0.02


def main():
    path = with_retries(kagglehub.model_download, SAVED, path="val_predictions_ens-03.csv")
    saved = pd.read_csv(path, dtype={"base_id": str})
    sample = saved.groupby("label").sample(n=PER_GRADE, random_state=42)
    files = [with_retries(kagglehub.dataset_download, PHOTOS, path=f"{b}.jpg") for b in sample.base_id]
    members = ens03.load_members()
    print(f"\nLoaded {len(members)} networks and {len(files)} validation photos\n")

    expected = sample[[f"p{k}" for k in range(5)]].to_numpy()
    same, differences, seconds = [], [], []
    for file, p_saved in zip(files, expected):
        started = time.perf_counter()
        probs, _ = ens03.grade_photo(members, Path(file).read_bytes())
        seconds.append(time.perf_counter() - started)
        differences.append(float(np.abs(probs - p_saved).max()))
        same.append(int(probs.argmax()) == int(p_saved.argmax()))
        print(f"  photo {len(same):2d}: saved {GRADE_NAMES[int(p_saved.argmax())]:<13} here "
              f"{GRADE_NAMES[int(probs.argmax())]:<13} largest difference {differences[-1]:.4f}, "
              f"{seconds[-1]:.1f} s", flush=True)

    results = {f"Same grade as saved: {sum(same)} of {len(same)} photos (expected all)": all(same),
               f"Largest difference of a probability: {max(differences):.4f} (expected at most {MAX_DIFFERENCE})":
                   max(differences) <= MAX_DIFFERENCE}
    print()
    for text, ok in results.items():
        print(f"{'PASSED' if ok else 'FAILED'}  {text}")
    print(f"Time per photo, grade and heatmap: median {np.median(seconds):.1f} s, "
          f"from {min(seconds):.1f} to {max(seconds):.1f} s")


if __name__ == "__main__":
    main()
