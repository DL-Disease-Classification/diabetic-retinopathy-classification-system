# 2 · Data exploration & audit

**Goal:** understand the raw dataset *before* changing anything. We look at what's really in it, where each image came from, and what's wrong with it.

## Notebooks (run in order: Colab in the browser, or VS Code with the Colab extension; CPU runtime)

| Notebook | What it does |
|---|---|
| [`01_dataset_exploration.ipynb`](01_dataset_exploration.ipynb) | **Steps 1–2:** download with kagglehub, folder layout, one row per image. **Step 3:** decode filenames, leakage across splits. **Step 4:** distinct photos per source and grade, label conflicts. **Steps 5–7:** first look at augmentation codes, IDRiD check. **Step 8:** first selection rule. **Step 9:** measure **all** copies against their originals, with limits decided beforehand: 4 families of codes. **Step 10:** base dataset vs add-on; DDR name codes. **Steps 11–12:** verify every label against the original datasets' official label files |
| [`02_image_audit.ipynb`](02_image_audit.ipynb) | Pixel-level checks the filenames can't do. **Step 1:** checks that `src/` reproduces notebook 01. **Step 2:** can every file be opened (blank or nearly black files). **Step 3:** the selection compared with notebook 01. **Step 4:** real image sizes, and which APTOS file is kept. **Steps 5–6:** the exact same picture under different names, and the duplicate policy (preview) |
| [`03_near_duplicates.ipynb`](03_near_duplicates.ipynb) | The same photo under different names even when resized, re-compressed, squeezed, flipped or recoloured, using the vessel-pattern matcher in `src/duplicates.py`. The threshold comes from pairs with a known answer (D-014): a pass/fail table, a search of every photo, a visual check, and duplicate groups with the policy preview. **Run of 2026-11-24: the matcher failed this test** (D-016) |
| [`04_confirmed_near_duplicates.ipynb`](04_confirmed_near_duplicates.ipynb) | Near copies kept only when **confirmed by eye** (D-016): every pair scoring ≥ 0.90 that isn't an identical file is shown side by side (the second photo lined up with the first) and checked by eye; pairs that are not the same photo are left out, and the duplicate policy (D-012) is applied to exact + confirmed duplicates. The decisions are saved as `confirmed_near_duplicates.csv` |

How the matcher was built and checked (on the public DeepDRiD dataset, with what failed on the way): [`matcher_development/README.md`](matcher_development/README.md).

The decoding and selection logic now lives in [`../src/`](../src/), so later notebooks reuse exactly the same rules.

## Key findings

- **The provided split leaks:** 46.5% of test files are versions of a training photo (95% for Severe).
- **24,916 distinct photos** behind 45,327 files. Severe has only **1,267**.
- **Labels are correct:** 100% agreement with the official labels of EyePACS, APTOS and DDR. IDRiD is the exception and is dropped.
- **Augmentation codes form 4 families** (measured on all ~14,100 pairs). Only the copies that were just flipped (family A) are within the limits we decided beforehand.
- **Base dataset: 20,150 photos**, plus 3,605 hue-shifted copies kept for an experiment.
- **What we learned:** two early conclusions came from a few examples and were wrong. For our final decisions we measured every file and used the official label files.
- **Image audit (02):**
  - every file opens; 15 blank or nearly black files are excluded;
  - images are **not** all ~600 px, so the model input is at most **512 px**;
  - **135 photos are stored under two or more names**, 31 of them with different grades (APTOS's own labels). Duplicate policy: D-012.
- **Near duplicates (03, 04):** the matcher failed the test we had fixed beforehand (03), so near copies count as duplicates only when we confirmed them by eye (04, D-016). Near copies with a score below 0.90 stay a limitation. In 04, all 39 pairs scoring 0.90 or more were confirmed as the same eye. With the exact duplicates, the duplicate policy (D-012) removes 210 photos, leaving **19,941 base** and **3,602 family B** photos.
- **APTOS:** the selection now always keeps the full-size original (D-007). The originals of No DR photos are smaller than those of the other grades: a shortcut risk to check in training (D-013).

Full details and tables: [`../1_datasets/README.md`](../1_datasets/README.md). Decisions: D-007 to D-016 in [`../notes/decision_log.md`](../notes/decision_log.md).

## Notes

- Files the notebook writes (`.csv`) stay on the Colab runtime and are regenerated on each run. **Images are never committed.**
- Each notebook downloads the data itself, so it runs from a fresh Colab session.
