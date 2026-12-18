# 5 · Evaluation

**Goal:** measure the final model once, on untouched test sets.

## Notebooks

| Notebook | What it does | Runtime |
|---|---|---|
| [`01_test_final_model.ipynb`](01_test_final_model.ipynb) | Tests the final model, ENS-03 (D-024), once on our test set (2,861 photos) and once on Messidor-2 (D-005). Prepares the Messidor-2 photos with `src/preprocess.py`, checks that the 8 reloaded member models reproduce their saved validation predictions, and reports QWK, accuracy, macro-F1, recall and precision by grade, confusion matrices, referable DR sensitivity, specificity and AUC with 95% intervals, and the key mistakes; on the test set also by source and image quality. Shows no retina photos | T4 GPU (Colab or Kaggle) |

## Planned
- Error analysis: which photos the model gets wrong, and why (with Grad-CAM, `6_explainability/`)

Test sets are used **once**. Validation results belong in [`../4_modeling/experiments.md`](../4_modeling/experiments.md).
