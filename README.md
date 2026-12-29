# Diabetic Retinopathy Grading with Explainable AI

> Graduation project — Palestine Technical University - Kadoorie, Information Technology and Artificial Intelligence department, 2026-2027
>
> Team: Malak Battatt (lead), Mayar Battat, Hassan Sheikh Qasim · Supervisor: Dr. Samer Sweileh

## Overview

Diabetic retinopathy (DR) is a complication of diabetes that damages the retina and is a leading cause of preventable blindness. Screening means a specialist examines photos of the back of the eye (fundus photos) and grades the disease. There aren't enough specialists to do this for everyone.

This project builds a model that **grades DR severity from a fundus photo** on the 5-level international (ICDR) scale:

| Grade | Name |
|---|---|
| 0 | No DR |
| 1 | Mild non-proliferative DR |
| 2 | Moderate non-proliferative DR |
| 3 | Severe non-proliferative DR |
| 4 | Proliferative DR |

The model also **explains its prediction**: it highlights the regions of the image that drove the decision. Everything is delivered through a **web app and a mobile app** for doctors and patients.

## Project status

| Stage | Folder | Status |
|---|---|---|
| Domain study | `0_domain_study/` | 🟡 |
| Dataset selection | `1_datasets/` | 🟡 |
| Data exploration & audit | `2_data_exploration/` | ✅ |
| Data preparation | `3_data_preparation/` | ✅ |
| Modeling | `4_modeling/` | ✅ final model chosen (ENS-03) |
| Evaluation | `5_evaluation/` | 🟡 test set and Messidor-2 done; error analysis next |
| Explainability | `6_explainability/` | 🟡 Grad-CAM heatmaps and checks done; error analysis next |
| Web and mobile apps | `7_apps/` | 🟡 API contract, a mock service and the real model service (ENS-03, with a photo quality check) done; apps in progress |
| Final report & presentation | `8_final_presentation/` | ⬜ |

⬜ not started · 🟡 in progress · ✅ done

## Key findings so far

### Data

- The Kaggle dataset we started from has **heavy train/test leakage**. Augmented copies of the same photo appear in train, validation and test: 46.5% of test files are versions of a training photo, rising to 95% for the Severe grade.
- Behind its 45,327 files are only **24,916 distinct photos** (Severe: 1,267). After cleaning (one trustworthy file per photo, blank files and duplicate photos removed), the base dataset has **19,941** photos. Every label was verified against the original datasets' official label files (100% agreement).
- **Some photos are stored several times under different names**, sometimes with different grades. Exact copies and near copies confirmed by eye were grouped: groups with conflicting grades were dropped, and one photo was kept from each of the others.
- So we **rebuilt the split ourselves**, by patient: 70% training, 15% validation and 15% test (14,216 / 2,864 / 2,861 photos), with both eyes of a patient always on the same side (D-017). All Messidor and IDRiD photos were left out, so we can use **Messidor-2 as an independent external test** (D-005, D-008). See [`1_datasets/README.md`](1_datasets/README.md) and [`notes/decision_log.md`](notes/decision_log.md).

### Model

- The final model is **ENS-03** (D-024): the average of 8 EfficientNet models, each looking at every photo in 8 flipped and turned versions (test-time augmentation). Its validation QWK is **0.855**, against 0.836 for our baseline (EXP-002), a clear gain (+0.019, 95% interval +0.009 to +0.029).
- No single change to the baseline (larger photos, a larger network, class weights, weight averaging, predicting the grade as a number…) gave a clear gain on its own. Combining models and test-time augmentation did.
- Two weak points show up in every run: **Mild** is the hardest grade (ENS-03 finds 22% of Mild eyes), and **EyePACS** photos are the hardest source (QWK 0.80, against 0.91 to 0.92 for APTOS and DDR).
- Every run, with what it changed and what we learned, is in [`4_modeling/experiments.md`](4_modeling/experiments.md).

### Testing

- On our **test set**, ENS-03 reaches a QWK of **0.872** (95% interval 0.856 to 0.886), in line with validation. Choosing the model on validation did not make our results look better than they are.
- On **Messidor-2**, from other hospitals and graded by a panel of retina specialists, the QWK is **0.767** (0.732 to 0.798). It is lower, as expected, but referable DR is still found well: sensitivity 0.832, specificity 0.911, AUC 0.956.
- The dangerous mistake is rare: Severe or Proliferative eyes called No DR or Mild are 7 of 458 on the test set and 1 of 110 on Messidor-2.

### Explanations

- ENS-03's Grad-CAM heatmaps keep 93% of their heat on the retina (median), and hiding the highlighted region lowers the referable probability about 10 times more than hiding the same area elsewhere ([`6_explainability/01_grad_cam.ipynb`](6_explainability/01_grad_cam.ipynb)).
- One sanity check failed: when the models' last layers are reset to random weights, the heatmaps change less than we required (median correlation 0.55, limit 0.5). So we present the heatmaps as areas that influenced the result, not as exact lesions.

## Results

**Validation** (2,864 photos). We used these scores to compare the runs and to choose the final model, so they are slightly optimistic.

| Model | QWK | Accuracy | Severe recall | Referable-DR AUC |
|---|---|---|---|---|
| EXP-002 (baseline: EfficientNet-B0, 384 px) | 0.836 | 75.1% | 0.475 | 0.949 |
| **ENS-03 (final model)** | **0.855** | **76.8%** | **0.525** | **0.961** |

![QWK change of each candidate compared with the baseline, with 95% intervals](4_modeling/figures/fig01_qwk_change_vs_exp002.png)

**Test.** We tested the final model once, on our untouched test set and on Messidor-2 ([`5_evaluation/01_test_final_model.ipynb`](5_evaluation/01_test_final_model.ipynb)).

| Test set | Photos | QWK (95% interval) | Accuracy | Severe recall | Referable-DR sensitivity | Referable-DR specificity | Referable-DR AUC |
|---|---|---|---|---|---|---|---|
| Internal test (our clean split) | 2,861 | **0.872** (0.856 to 0.886) | 78.5% | 0.540 | 0.878 | 0.936 | 0.968 |
| External test (Messidor-2) | 1,744 | **0.767** (0.732 to 0.798) | 73.7% | 0.387 | 0.832 | 0.911 | 0.956 |

![Main scores with 95% intervals and recall by grade, on validation, the test set and Messidor-2](5_evaluation/figures/fig01_validation_test_messidor2.png)

## Repository structure

```
0_domain_study/        DR background, grading scale, literature review
1_datasets/            dataset cards and download instructions (no images)
2_data_exploration/    auditing the raw data
3_data_preparation/    cleaning, de-duplication, leak-free split, prepared photos
4_modeling/            training notebooks, experiment log and report figures
5_evaluation/          metrics, external testing, error analysis
6_explainability/      Grad-CAM and other explanation methods
7_apps/                API contract and the model service (the Flutter app is developed separately for now)
8_final_presentation/  report, slides, figures
src/                   shared Python code used by the notebooks
collaboration/         roles, team norms, meeting notes
notes/                 decision log and working notes
```

## Getting started

The notebooks run in **Google Colab** (in the browser, or in **VS Code with the official Colab extension**: Select Kernel → Colab). The training notebooks in `4_modeling/` also run as **Kaggle** notebooks. In VS Code, Colab Secrets may not work: the notebooks then ask for the Kaggle token in a password box.

1. Open a notebook from this repo in Colab: **File → Open notebook → GitHub**. The first time, when Colab asks to authorise GitHub, **grant access to the `DL-Disease-Classification` organisation**, or the repo won't appear.
2. Get a Kaggle API token (kaggle.com → Settings → API → *Generate New Token*). Add it to Colab **Secrets** (🔑 icon) as `KAGGLE_API_TOKEN` with notebook access on.
3. Run the notebook's first cell, which clones this repo so the shared code in `src/` can be imported:

```python
# First cell of every notebook: get the repo's shared code (src/) into Colab
REPO = "diabetic-retinopathy-classification-system"
!git clone -q https://github.com/DL-Disease-Classification/{REPO}.git
import sys; sys.path.append(f"/content/{REPO}")
```

If the repo is **private**, create a read-only GitHub token (GitHub → Settings → Developer settings → *Fine-grained tokens*, access to this repo only, permission *Contents: Read*). Add it to Colab Secrets as `GITHUB_TOKEN`, and clone with:

```python
from google.colab import userdata
token = userdata.get("GITHUB_TOKEN")
!git clone -q https://x-access-token:{token}@github.com/DL-Disease-Classification/{REPO}.git
```

4. Run the notebooks in folder order. Each notebook downloads the data it needs. Download instructions are in [`1_datasets/README.md`](1_datasets/README.md).

The prepared photos (made by `3_data_preparation/02_prepare_images.ipynb`) are kept as a **private Kaggle dataset**, and the trained models as a **private Kaggle model** (D-018, D-022). The notebooks in `4_modeling/` read them from there. They are private because the original datasets' licences don't let us share the photos, so running these notebooks needs access from the team.

Images and model weights are **not stored in this repo**. They're too large, and the datasets have their own licences.

## Team workflow

See [`CONTRIBUTING.md`](CONTRIBUTING.md). In short:
- Real tasks get a GitHub Issue, and the branch is named after it (`12-duplicate-threshold`).
- Small changes (typos, docs tidy-ups) skip the issue and use a descriptive branch name.
- Everything merges through a pull request reviewed by another team member.

## Disclaimer

This is a student research project. It is **not a medical device** and must not be used for diagnosis or treatment decisions.

## Acknowledgements

The original datasets, citations and licence terms are listed in [`1_datasets/README.md`](1_datasets/README.md).

## License

See [`LICENSE`](LICENSE). It covers our code only, not the datasets.
