# 5 · Evaluation

**Goal:** measure the final model once, on untouched test sets.

## Notebooks

| Notebook | What it does | Runtime |
|---|---|---|
| [`01_test_final_model.ipynb`](01_test_final_model.ipynb) | Tests the final model, ENS-03 (D-024), once on our test set (2,861 photos) and once on Messidor-2 (D-005). Prepares the Messidor-2 photos with `src/preprocess.py`, checks that the 8 reloaded member models reproduce their saved validation predictions, and reports QWK, accuracy, macro-F1, recall and precision by grade, confusion matrices, referable DR sensitivity, specificity and AUC with 95% intervals, and the key mistakes; on the test set also by source and image quality. Shows no retina photos | T4 GPU (Colab or Kaggle) |

## Results

| Set | Photos | QWK (95% interval) | Accuracy | Macro-F1 | Referable-DR sensitivity | Referable-DR specificity | Referable-DR AUC |
|---|---|---|---|---|---|---|---|
| Validation (for comparison) | 2,864 | 0.855 (0.839 to 0.870) | 0.768 | 0.636 | 0.861 | 0.936 | 0.961 |
| **Test set** | 2,861 | **0.872** (0.856 to 0.886) | 0.785 | 0.664 | 0.878 | 0.936 | 0.968 |
| **Messidor-2** | 1,744 | **0.767** (0.732 to 0.798) | 0.737 | 0.621 | 0.832 | 0.911 | 0.956 |

Source: `01_test_final_model.ipynb`, Steps 6 to 8. The figure in [`figures/`](figures/) shows these scores with their intervals and the recall of each grade; it contains no retina photos.

## Planned
- Error analysis: which photos the model gets wrong, and why (with Grad-CAM, `6_explainability/`)

Test sets are used **once**. Validation results belong in [`../4_modeling/experiments.md`](../4_modeling/experiments.md).
