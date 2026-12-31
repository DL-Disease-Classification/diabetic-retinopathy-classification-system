# 6 · Explainability

**Goal:** show which areas of a photo influence each prediction, and check how far we can trust these explanations.

## Notebooks

| Notebook | What it does | Runtime |
|---|---|---|
| [`01_grad_cam.ipynb`](01_grad_cam.ipynb) | Grad-CAM heatmaps for the final model, ENS-03 (D-024): the maps of its 8 members for the grade it predicted, averaged and cut to the retina (`src/explain.py`). Checks with numbers, decided before running, whether the maps can be trusted: how much heat falls inside the retina, whether the maps change when the models' last layers are reset to random weights (Adebayo et al., 2018), and whether hiding the highlighted region lowers the referable probability more than hiding the same region turned around. Also times ENS-03 per photo on a CPU. Shows no retina photos: example heatmaps are saved to our private Kaggle model | T4 GPU (Colab or Kaggle) |

## Results

- **Heat inside the retina:** median share 0.931. ✅
- **Model randomisation:** median Spearman correlation between real and randomised heatmaps 0.55, above our limit of 0.5. ⚠️ Failed: part of each heatmap's pattern comes from the earlier layers or the photo, so we present the heatmaps as areas that influenced the result, not as exact lesions.
- **Deletion test:** hiding the 10% of the retina with the most heat lowers ENS-03's referable probability by 0.215 more than hiding the same region turned around (95% interval 0.187 to 0.247), on 191 photos. ✅
- **Time on a CPU:** about 12 seconds per photo (grade with TTA and heatmap) on a 2-core CPU.

Source: `01_grad_cam.ipynb`, Steps 6 to 8.

The same heatmaps reach the apps through the model service (`heatmap_png` in [`../7_apps/api_contract.md`](../7_apps/api_contract.md)).

## Planned
- Error analysis with the private example heatmaps: Mild eyes called No DR, missed referrals on EyePACS photos, and Messidor-2 eyes moved to Moderate
- Comparison with lesion locations, if a dataset with lesion outlines that we may use becomes available
