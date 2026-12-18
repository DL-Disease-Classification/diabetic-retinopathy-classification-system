# 4 · Modeling

**Goal:** train DR grading models on the clean split (`split_v1`, D-017), with the prepared photos (D-018).

## Final model

**ENS-03** (D-024): the average of 8 runs (EXP-002 to EXP-006 and EXP-008 to EXP-010), each with test-time augmentation (8 flipped and turned versions of each photo), so 64 network passes per photo. Validation QWK 0.855, against 0.836 for the baseline EXP-002 (+0.019, 95% interval +0.009 to +0.029). We chose it on 2026-12-17 by the rule of D-023, before using the test set. Details: [`05_final_combination.ipynb`](05_final_combination.ipynb), Step 4, and the "Final model" section of [`experiments.md`](experiments.md).

## Notebooks

| Notebook | What it does | Runtime |
|---|---|---|
| [`00_training_setup_test.ipynb`](00_training_setup_test.ipynb) | Checks the training pipeline and measures loading and GPU speed. Not a result | T4 GPU |
| [`01_check_training_inputs.ipynb`](01_check_training_inputs.ipynb) | Shows the photos exactly as training and validation see them, and checks that the added black bands cover the real camera cuts (D-020). Run before the first training run | CPU |
| [`02_compare_runs.ipynb`](02_compare_runs.ipynb) | Compares the saved runs: confusion matrices side by side, the key mistakes for patients, combining the runs (ENS-01) and the mistakes by source. No training | CPU |
| [`03_test_time_augmentation.ipynb`](03_test_time_augmentation.ipynb) | Reloads the saved models and averages each photo's predictions over 8 flipped and turned versions (test-time augmentation); also ENS-02, the members of ENS-01 with it. No training | T4 GPU |
| [`04_report_figures.ipynb`](04_report_figures.ipynb) | Draws the report figures from the saved validation results of every run (QWK changes with intervals, TTA effect, recall by grade, confusion matrices, ROC curves, key mistakes, QWK by source, learning curves). No training and no retina photos | CPU |
| [`05_final_combination.ipynb`](05_final_combination.ipynb) | ENS-03: the TTA predictions of every run not clearly worse than EXP-002, averaged; ranks all candidates for the final model by validation QWK (D-023). No training | T4 GPU |
| [`exp_002_b0_384.ipynb`](exp_002_b0_384.ipynb) | **EXP-002**, the baseline: EfficientNet-B0 at 384 px | T4 GPU |
| [`exp_003_b0_512.ipynb`](exp_003_b0_512.ipynb) | **EXP-003**: the same at 512 px, compared with EXP-002 | T4 GPU |
| [`exp_004_b0_384_weights.ipynb`](exp_004_b0_384_weights.ipynb) | **EXP-004**: square-root class weights | T4 GPU (Colab or Kaggle) |
| [`exp_005_b0_384_no_reject.ipynb`](exp_005_b0_384_no_reject.ipynb) | **EXP-005**: training without the EyeQ Reject photos (D-019) | T4 GPU (Colab or Kaggle) |
| [`exp_006_b0_384_family_b.ipynb`](exp_006_b0_384_family_b.ipynb) | **EXP-006**: with the family B copies and hue changes on every photo (D-009) | T4 GPU (Colab or Kaggle) |
| [`exp_007_b0_384_lr1e-4.ipynb`](exp_007_b0_384_lr1e-4.ipynb) | **EXP-007**: learning rate 1 × 10⁻⁴ | T4 GPU (Colab or Kaggle) |
| [`exp_008_b3_384.ipynb`](exp_008_b3_384.ipynb) | **EXP-008**: a larger network, EfficientNet-B3 | T4 GPU (Colab or Kaggle) |
| [`exp_009_b0_384_ema.ipynb`](exp_009_b0_384_ema.ipynb) | **EXP-009**: a moving average of the weights is evaluated and kept | T4 GPU (Colab or Kaggle) |
| [`exp_010_b0_384_number.ipynb`](exp_010_b0_384_number.ipynb) | **EXP-010**: the grade predicted as one number on the 0–4 scale | T4 GPU (Colab or Kaggle) |

## Figures

[`figures/`](figures/) holds the 8 report figures drawn by [`04_report_figures.ipynb`](04_report_figures.ipynb), as 300 dpi PNG files: the QWK change of each candidate compared with EXP-002, the effect of TTA, recall by grade, confusion matrices, ROC curves for referable DR, the key mistakes, QWK by source and the learning curves. They show validation results only and contain no retina photos.

## Shared code

The shared code is in [`src/training.py`](../src/training.py): every run uses the same loading, augmentation, training loop and scores, and differs only in its `RUN` settings.

## Rules
- **One notebook per run**, named with its run ID (`exp_002_…`). A new run copies the last notebook and changes **one** setting in `RUN`.
- **Compare runs by D-021:** a change counts as a clear gain only if the 95% interval of its QWK gain on validation lies above 0.
- **Choose the final model by D-023:** the highest validation QWK among all runs, combinations of runs and runs that combine several changes. The test set is used once, on that model.
- [`experiments.md`](experiments.md): log **every** run (validation scores only). The test sets are used once, at the end (`5_evaluation/`).
- **Weights never go to this repo.** Each run saves its model to the private Kaggle model `malaakbattatt/dr-grading` (D-022).
