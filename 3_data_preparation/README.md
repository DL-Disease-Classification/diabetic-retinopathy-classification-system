# 3 · Data preparation

**Goal:** turn the raw pool into a clean, leak-free dataset (see D-004 in [`../notes/decision_log.md`](../notes/decision_log.md)).

## Starting point (from the data audit, `2_data_exploration/`)

Don't re-implement the cleaning. Use the shared code, exactly as in `2_data_exploration/04_confirmed_near_duplicates.ipynb`, Step 6. It applies selection rule v3 (D-007), leaves out blank files, and applies the duplicate policy (D-012) to exact copies plus the near copies confirmed by eye (D-016):

```python
import os
import pandas as pd
import src.duplicates as dup
from src.dataset_index import build_index, CLASS_NAMES
from src.selection import add_look_stats, select_clean_photos, PRIORITY, EXCLUDED_SOURCES

df = build_index(DATA_DIR)                                # DATA_DIR = .../split_dataset

# Duplicate groups: exact copies (found from the files) + near copies confirmed by eye (saved list)
exact_pairs, _, _ = dup.exact_duplicate_pairs(df)
near = pd.read_csv(os.path.join(REPO_DIR, '2_data_exploration', 'confirmed_near_duplicates.csv'),
                   dtype=str)                             # read IDs as text: some DDR IDs are all digits
ids = sorted(set(df.base_id))
pos = {b: i for i, b in enumerate(ids)}
pairs = [(pos[a], pos[b]) for a, b in exact_pairs] + \
        [(pos[a], pos[b]) for a, b in zip(near.base_id_a, near.base_id_b)]
group_of = dup.groups(pairs, ids)

# Clean selection without blank files, then the duplicate policy
cand = df[~df.source.isin(EXCLUDED_SOURCES) & ~df.gf & df.aug.isin(PRIORITY)].copy()
cand['pixel_std'] = dup.pixel_stds(cand.path)             # reads every candidate image (several minutes)
clean = select_clean_photos(add_look_stats(cand[cand.pixel_std >= 5]))
kept, removed = dup.apply_duplicate_policy(clean, group_of, df)
# Expected: base 19,941 + family B 3,602 photos (notebook 04, Step 6)
```

## Rules for the split (`01_make_split.ipynb`)

1. **Split by `patient`, never by file.** Both eyes of an EyePACS patient go to the same split.
2. **`train_only` rows go to train**: every kept copy (family A **or** B), plus the other eye of their patient. Split the *full* selection once, so validation and test stay identical whether or not family B copies are used (D-009).
3. Split the remaining photos **70 / 15 / 15**, balanced by **grade and source** (D-017). That gives roughly 160 Severe photos each in validation and test. This keeps the same mix of grades on every side; it does not make the grades equal in size. The grades stay **imbalanced**, as they are in reality: No DR 47.8%, Moderate 26.1%, Proliferative 10.7%, Mild 9.9%, Severe 5.5% of the base dataset. Validation and test keep this real mix so their scores mean something; the imbalance is handled during training (class weights or balanced sampling) and by the metrics (D-006).
4. **Validation and test contain originals only** (`is_copy == False`).
5. Fixed random seed: **42** (D-017).
6. Save `split_v1.csv` with `base_id`, `patient`, `source`, `label`, `aug`, `family`, `is_copy`, `train_only`, `split` and the file path **relative to `split_dataset/`** (e.g. `train/3/xxx.jpg`), since absolute paths change between runtimes.
7. Print class counts per split, for the base set and with family B, as a sanity check, and confirm no `patient` appears in two splits.
8. **Check the starting point:** `kept` must hold 19,941 base and 3,602 family B photos. After the duplicate policy, every duplicate group has at most one photo left, so duplicates need no extra grouping in the split. (Grouping by `patient` alone would not have been enough: near copies of one EyePACS eye can carry two different patient numbers, notebook 04.)

## Notebooks
| Notebook | What it does | Main outputs |
|---|---|---|
| [`01_make_split.ipynb`](01_make_split.ipynb) | The split, following the rules above (D-017), with every rule checked | [`split_v1.csv`](split_v1.csv): one row per photo with its side; its MD5 is printed in the notebook |
| [`02_prepare_images.ipynb`](02_prepare_images.ipynb) | Every photo of `split_v1.csv` cropped to its retina, made square without squashing and resized to 512 px (D-018) | The prepared photos and `manifest.csv`, kept as a private Kaggle dataset (not in this repo) |

Small `.csv` outputs are committed. Images are not.
