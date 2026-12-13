# Experiment log

Log **every** training run here, including failed ones, right after it finishes.
If it isn't in this table, it didn't happen. 🙂

## Rules
- **Give each run an ID** (`EXP-001`, `EXP-002`, …). Use the same ID in the notebook filename or the saved-model name.
- **Use only validation scores here.** The test sets are used **once**, at the end, and recorded in `5_evaluation/`.
- **Change one thing at a time** when comparing runs, and say in *Notes* what changed.
- **Write the data split version** (e.g. `split_v1`) so results stay comparable if the split changes.

## Runs

| ID | Date | Who | Split | Model | Img size | Epochs | Batch | LR | Loss / imbalance handling | Augmentation | Val QWK | Val acc | Val Severe recall | Notes | Weights saved at |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| EXP-001 | 2026-11-24 | Hassan | an earlier split made for this run, not saved in the repo (SHA256 deduplicated, patient-aware; 5,261 train / 1,125 val). Not the committed `split_v1` (D-017), so not comparable with later runs | EfficientNet-B0 (ImageNet) | 224 | 6 (best @ ep 5) | 32 | 3e-4 (CosineAnnealingLR -> 1e-6, AdamW wd=1e-2) | CrossEntropyLoss + inverse-freq class weights `[0.461, 2.441, 0.675, 3.531, 1.521]` | RandomHorizontalFlip (p=0.5), RandomRotation (±15°) | 0.8874 | 0.7760 | 0.612 (Grade 3) / 0.855 (Grades 3+4) | Baseline run (`baseline_training.03.ipynb`). Val Macro F1 = `0.6888`. Val loss hit min at ep 4 (`0.7141`) then rose slightly (`0.7238` @ ep 5, `0.7324` @ ep 6). Strong on Grade 0 (`F1=0.919`) & Grade 4 (`F1=0.811`), weaker on Grade 1 (`F1=0.484`) & Grade 3 (`F1=0.532`). | `/content/drive/MyDrive/dr_project_artifacts/checkpoints/best_baseline_effnet_b0.pt` |
| EXP-002 | 2026-12-12 | Malak | `split_v1` (D-017), base photos: 14,216 train / 2,864 val | EfficientNet-B0 (ImageNet) | 384 | 15 (best @ ep 14) | 32 | 3e-4 (AdamW wd=0.01; 1-epoch warm-up, then cosine to 0) | Cross-entropy, no class weights | Black bands top/bottom (up to 20%) and left/right (up to 10%) (D-020), rotation by any angle, left-right flip, brightness/contrast ±10% | 0.8363 | 0.751 | 0.475 | Reference run for `split_v1` (`exp_002_b0_384.ipynb`, code at commit `81b31f4`). Macro-F1 0.625. Referable DR: AUC 0.949, sensitivity 0.853, specificity 0.920. Recall: No DR 0.911, Mild 0.260, Moderate 0.695, Severe 0.475, Proliferative 0.693. QWK by source: APTOS 0.909, DDR 0.907, EyePACS 0.776; EyeQ Reject 0.599. Val loss lowest at ep 9 (0.670), then rose slightly. 35 min on a T4. | Private Kaggle model `malaakbattatt/dr-grading`, variation `exp-002` (D-022) |
| EXP-003 | 2026-12-12 | Malak | `split_v1` (D-017), base photos: 14,216 train / 2,864 val | EfficientNet-B0 (ImageNet) | 512 | 15 (best @ ep 12) | 32 | 3e-4 (AdamW wd=0.01; 1-epoch warm-up, then cosine to 0) | Cross-entropy, no class weights | Same as EXP-002 | 0.8432 | 0.766 | 0.581 | One change from EXP-002: input 384 → 512 px (`exp_003_b0_512.ipynb`, code at commit `81b31f4`). **Not kept (D-021):** QWK +0.007 over EXP-002, 95% interval [−0.007, +0.021]. Mild recall 0.190 (−7 points), Severe 0.581 (+11 points, one run). Macro-F1 0.636. Referable DR: AUC 0.956, sensitivity 0.853, specificity 0.931. QWK by source: APTOS 0.928, DDR 0.886, EyePACS 0.791; EyeQ Reject 0.588. 47 min on a T4. | Private Kaggle model `malaakbattatt/dr-grading`, variation `exp-003` (D-022) |
| EXP-004 | 2026-12-13 | Malak | `split_v1` (D-017), base photos: 14,216 train / 2,864 val | EfficientNet-B0 (ImageNet) | 384 | 15 (best @ ep 10) | 32 | 3e-4 (AdamW wd=0.01; 1-epoch warm-up, then cosine to 0) | Cross-entropy, square-root inverse class weights (No DR 0.53, Mild 1.13, Moderate 0.70, Severe 1.55, Proliferative 1.10) | Same as EXP-002 | 0.8331 | 0.708 | 0.694 | One change from EXP-002: class weights (`exp_004_b0_384_weights.ipynb`, code at commit `aa9770b`, same `src/` as EXP-002). **Not kept (D-021):** QWK −0.003 vs EXP-002, 95% interval [−0.016, +0.010]. Recall: Mild 0.395 (+13.6 points), Severe 0.694 (+21.9), but No DR 0.842 (−6.9) and Moderate 0.572 (−12.2). Macro-F1 0.616. Referable DR: AUC 0.951, sensitivity 0.826, specificity 0.935. QWK by source: APTOS 0.908, DDR 0.888, EyePACS 0.778; EyeQ Reject 0.679. Run on Kaggle (T4, PyTorch 2.11), 32 min. | Private Kaggle model `malaakbattatt/dr-grading`, variation `exp-004` (D-022) |

## Best model so far

| ID | Val QWK | Why it's the best | Link |
|---|---|---|---|
| EXP-002 | 0.8363 | The reference run on the final split `split_v1` (D-017); every later run is compared with it (D-021). EXP-001 scored higher (0.8874) but on an earlier, smaller split, so the two scores are not comparable. | Private Kaggle model `malaakbattatt/dr-grading`, variation `exp-002` |

## Lessons learned

What worked, what didn't, and ideas to try next. Add these as you go; they become the "Discussion" section of the report.

- **What worked:** Patient-aware SHA256 deduplicated splitting prevented data leakage and produced a solid baseline (`Val QWK = 0.8874`, `Val Acc = 0.7760`) with `EfficientNet-B0` at `224x224` using AMP (`~370s/epoch` on Tesla T4).
- **What didn't:**
  - Low input resolution (`224x224`) blurs fine retinal lesions (microaneurysms, small exudates), hurting mid-grade discrimination (`Grade 1 F1 = 0.484`, `Grade 3 F1 = 0.532`) where `Grade 2` heavily overlaps with adjacent grades.
  - Aggressive inverse-frequency class weights (`3.531` for Grade 3, `2.441` for Grade 1) boosted recall at the cost of low precision (`0.409` for Grade 1, `0.471` for Grade 3).
  - Noticeable domain shift on external validation (`Messidor-2`), where `Grade 0` images frequently drifted into `Grade 2` predictions due to camera/illumination differences.
- **From EXP-002 (384 px, `split_v1`):** Mild is the hardest grade (recall 0.260; most Mild photos are predicted as No DR) and Severe is often predicted as Moderate (recall 0.475). EyePACS photos score lower than APTOS and DDR photos (QWK 0.776 against about 0.91), and EyeQ Reject photos lowest (0.599). The validation loss starts to rise after about epoch 9. Next, one change at a time: 512 px (EXP-003), square-root class weights (EXP-004), training without EyeQ Reject (EXP-005).
- **From EXP-003 (512 px):** larger photos did not clearly beat 384 px (QWK +0.007, 95% interval includes 0) and Mild recall fell (0.260 → 0.190). 384 px is kept (D-021); it is also about 1.3 times faster. Next: square-root class weights at 384 px (EXP-004).
- **From EXP-004 (class weights):** square-root inverse weights did not change the overall QWK (−0.003, 95% interval includes 0). They moved predictions towards the rare grades: Mild and Severe recall rose, No DR and Moderate recall fell, and referable sensitivity fell slightly (0.853 → 0.826). EXP-002 is kept. Next: training without the EyeQ Reject photos (EXP-005).
- **Ideas to try next (`experiments_04.ipynb` / `EXP-002+`):**
  - Increase input resolution (`300x300` or `384x384`) while keeping model/loss fixed (one change at a time) to capture fine lesions.
  - Test smoother class weighting (e.g., square-root inverse frequency) or ordinal/regression loss (`SmoothL1` / `MSE` + optimized thresholds) to reduce adjacent-grade confusion.
  - Add light photometric/illumination normalization or mild color/contrast augmentation to improve cross-domain generalization on `Messidor-2`.
  - Evaluate stronger backbones (`EfficientNet-B2/B3`, `ConvNeXt-Tiny`) once resolution and loss baselines are established.
