# src · Shared code

Reusable Python functions used by several notebooks (e.g. `parse_name`). Write a function here once and import it, so a fix applies everywhere.

## Using it in Colab

A notebook opened from GitHub doesn't include the rest of the repo, so clone it first. In VS Code with the Colab extension, the runtime can't see your laptop's files either, so clone there too. **Push your changes first**, because the runtime clones from GitHub.

```python
REPO = "diabetic-retinopathy-classification-system"
!git clone -q https://github.com/DL-Disease-Classification/{REPO}.git
import sys; sys.path.append(f"/content/{REPO}")

from src.dataset_index import build_index, parse_name, CLASS_NAMES
from src.selection import add_look_stats, select_clean_photos
import src.duplicates as dup
```

To use code from a branch that isn't merged yet, add `-b <branch-name>` to the `git clone` line.

If the repo is private, see *Getting started* in the [main README](../README.md) for cloning with a token.

## Modules

| Module | What it does |
|---|---|
| [`dataset_index.py`](dataset_index.py) | `build_index(data_dir)`: one row per image file. `parse_name(fname)`: decode a filename into source, original photo ID (`base_id`), augmentation code, GF flag |
| [`selection.py`](selection.py) | `add_look_stats(df)`: brightness/colour measures and the grey "processed" flag (reads every image). `select_clean_photos(df)`: selection rule v3, with one file per photo plus `family`, `is_copy`, `patient`, `train_only`. Base training set: `family` in `original`, `A_geometry` |
| [`duplicates.py`](duplicates.py) | Near-duplicate photos under different names, by their vessel patterns. `representatives(df)`: one least-altered file per photo. `features_many(paths)`: vessel maps. `search(...)`: closest candidates over flips / 90° turns. `score_pairs(...)`: pair scores (about 1 = same photo). `threshold_for(...)`: the D-014 threshold rule. `groups(...)`: join matches into groups. `best_transform(...)`: the flip / turn that lines two photos up. `exact_duplicate_pairs(df)`: byte-identical photos, blank files left out (as notebook 02). `apply_duplicate_policy(...)`: the D-012 policy. Used in `2_data_exploration/03_near_duplicates.ipynb` and `04_confirmed_near_duplicates.ipynb` |
| [`preprocess.py`](preprocess.py) | Image preparation (D-018): `prepare(img)` finds the retina, crops a square centred on its fitted circle (black where the photo ends, so nothing is squashed) and resizes it to 512 × 512; `prepare_file(path)` does the same from a file; `circle_mask(img)` blacks out everything outside the retina's circle in a prepared photo (D-020); `centre_offset(img)` measures how well a prepared photo is centred. Used in `3_data_preparation/02_prepare_images.ipynb`, and by the model service for new photos |
| [`quality.py`](quality.py) | Is a photo good enough to grade? `measure(photo)`: brightness and three measures of sharpness, in the central part of the retina. `QualityDataset`: photos for training a small quality network, with very poor copies made by `damage` (blur, less light, camera noise, JPEG) and `strong_damage`. Used in `7_apps/` |
| [`explain.py`](explain.py) | Grad-CAM heatmaps. `grad_cam(model, x, target, head)`: one model's map for the chosen grade (or for the predicted number); `combine(maps)`: the members' maps averaged at 512 × 512 and cut to the retina, one map for ENS-03; `inside_share(cam)`: share of the heat inside the retina; `randomise_top(model)`: a copy with its last block and output layer reset to random weights, for the randomisation sanity check; `heatmap_rgba(cam)`: the transparent heatmap layer of the model service (`heatmap_png`); `overlay(photo, cam)`: a photo with its heatmap; `probabilities(model, x, head)`: grade probabilities without TTA. Used in `6_explainability/` and by the model service |
| [`kaggle_tools.py`](kaggle_tools.py) | `with_retries(download, ...)`: a Kaggle download that waits and tries again when Kaggle answers "429 Too Many Requests". Used in `5_evaluation/` and `6_explainability/` |
| [`messidor2.py`](messidor2.py) | `read_messidor2(images_root, grades_root, work_dir)`: joins the parts of our Messidor-2 image zip, unpacks it, and returns one row per image with its exam, the panel's grade and whether it is gradable, plus the counts to check. Used in `6_explainability/` |
| [`training.py`](training.py) | Training and validation. `FundusDataset`: prepared photos, masked outside the retina's circle and resized (`load_masked`), with random black bands, rotation, flip and brightness for training (`augment`, D-020). `make_model`: ImageNet-pretrained EfficientNet-B0, B2 or B3, predicting the 5 grades or one number on the 0–4 grade scale (`head`). `make_ema`: a moving average of the model's weights. `train_one_epoch`, `predict` (optionally averaged over 8 flipped and turned versions of each photo, `tta`), `evaluate` (probabilities and validation loss), `scores_to_probs`. A 16-bit overflow is handled: the training step is skipped and the batch-norm statistics restored, and a prediction batch is redone in 32-bit (counted in `LAST_EPOCH`). `grading_metrics`: the D-006 scores; `metrics_by_group`: the same per source or image quality; `paired_bootstrap`: how sure a difference between two runs is (D-021); `metric_intervals`: 95% intervals for the scores of one model, resampling whole patients or exams when given. `eyeq_quality`: the EyeQ quality labels (D-019). Used in `4_modeling/` and `5_evaluation/` |
