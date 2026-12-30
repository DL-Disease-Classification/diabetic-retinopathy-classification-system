# Decision log

We write every important project decision here, **newest at the top**: what we decided, *why*, and what we rejected, so that we (and the examiners) can follow our reasoning later.

**Status:** 🟡 Proposed · ✅ Accepted · ❌ Rejected · 🔁 Replaced by a later decision

### Template (copy for each new decision)

```markdown
## D-XXX: <short title>
- **Date:** YYYY-MM-DD
- **Status:** 🟡 Proposed
- **Decided by:** <names>
- **Context:** What problem or question led to this?
- **Decision:** What exactly did we decide?
- **Alternatives considered:** What else could we have done, and why not?
- **Consequences:** What does this change for the rest of the project?
- **Evidence / links:** notebook, issue, paper
```

---

## D-025: Photos that are too poor to grade: a quality network with three levels
- **Date:** 2026-12-29
- **Status:** ✅ Accepted (the method and its limits follow rules fixed before the run; two of the checks failed)
- **Decided by:** Malak (model service)
- **Context:**
  - The service should ask for a new photo when a photo is too poor to grade.
  - **First version** (`7_apps/01_photo_quality_limits.ipynb`): two limits, on brightness and sharpness. We dropped it. It refused 1.77% of the photos that ENS-03 correctly calls referable (our limit was 1%), found only 20 of the 106 validation photos that EyeQ calls Reject, and its sharpness measure misses blurred photos with camera noise.
  - **Second version** (`7_apps/02_photo_quality_network.ipynb`): three small networks trained on the EyeQ labels and on very poor copies of our photos, compared with simple measures under the same limits. The network finds 81 of the 106 Reject photos and the simple measures 42 (difference 36.8 points, 95% interval 25.7 to 47.7).
  - ENS-03 can't be trusted on very poor photos: it calls 12% to 99% of the very poor copies of healthy eyes "Moderate or worse".
- **Decision:** the service uses the network, with three levels:
  1. **Very poor:** refused at once, without a grade.
  2. **Poor:** graded. The answer is given if the grade is Moderate or worse, because a poor photo can still show the disease. If it is No DR or Mild, the app asks for a new photo, because a poor photo can't show that the eye is healthy.
  3. **Good enough:** the answer is given.

  If a new photo is refused too, the app tells the doctor to refer the patient for an eye examination.
- **Failed checks:** 11 of the 1,016 photos that ENS-03 correctly calls referable are refused at once (1.08%, our limit was 1%), and 14 of the 601 DDR photos (2.33%, our limit was 1%). We keep the limits: changing them now would fit them to photos we have already looked at, and a refused patient is asked for a new photo, never told that the eye is healthy.
- **Alternatives considered:**
  - The simple measures: faster, but they find about half as many Reject photos.
  - Refuse every poor photo at once: simpler, but it loses correct referrals.
  - Always answer, with a warning: ENS-03 gives wrong answers on very poor photos.
- **Consequences:**
  - In validation, 111 of the 2,864 photos (3.9%) are refused: 15 at once and 96 after grading.
  - The quality labels come from EyePACS only, and the very poor photos are copies we made. We have not tested real phone photos.
  - When a poor photo is graded Moderate or worse, the answer does not say that the photo is poor.
- **Evidence / links:** `7_apps/02_photo_quality_network.ipynb`, `7_apps/01_photo_quality_limits.ipynb`; `7_apps/backend/photo_quality.py`; D-019, D-024.

## D-024: The final model is ENS-03
- **Date:** 2026-12-17
- **Status:** ✅ Accepted (before the test set or Messidor-2 was used)
- **Decided by:** Malak (model improvements)
- **Context:**
  - The model improvements ended with nine training runs (EXP-002 to EXP-010), test-time augmentation (TTA) for each, and three combinations of runs (ENS-01, ENS-02, ENS-03): 21 candidates in all (`4_modeling/05_final_combination.ipynb`, Step 4).
  - ENS-03 averages the TTA predictions of the eight runs whose QWK is not clearly below EXP-002's (every run except EXP-007). We fixed this rule before computing ENS-03.
  - Validation QWK: ENS-03 0.855, ENS-02 0.852, ENS-01 0.851, EXP-003 with TTA 0.851, EXP-008 with TTA 0.850. ENS-03 against EXP-002: +0.019 (95% interval +0.009 to +0.029); against ENS-02: +0.003 (−0.002 to +0.008).
  - ENS-03 needs 64 network passes per photo (8 models × 8 views); EXP-003 with TTA needs 8.
- **Decision:** our final model is **ENS-03**, the candidate with the highest validation QWK (D-023). Its validation scores: QWK 0.855, accuracy 0.768, macro-F1 0.636, referable DR sensitivity 0.861 and specificity 0.936. We now use the test set and Messidor-2 once, on ENS-03 (`5_evaluation/`).
- **Alternatives considered:**
  - EXP-003 with TTA (QWK 0.851): only one model and 8 passes per photo, so simpler for Grad-CAM and the model service. But its referable sensitivity is 0.847 vs 0.861, and it has more missed referrals (180 vs 164), missed advanced cases (15 vs 13) and answers off by two grades or more (251 vs 234), though fewer false alarms (102 vs 108) (`4_modeling/04_report_figures.ipynb`, Figure 6). Choosing it would also mean setting D-023 aside after seeing the results.
  - ENS-02 (QWK 0.852, 32 passes): no clear difference from ENS-03, but more of each key mistake.
- **Consequences:**
  - The model service and Grad-CAM work with eight models: for Grad-CAM we average the heatmaps of the eight members. We still need to measure the time per photo in the model service.
  - The validation QWK of ENS-03 is a bit optimistic, since it is the best of 21 candidates; the test set gives the unbiased score.
- **Test results (2026-12-18):** on the test set, ENS-03 reaches QWK 0.872 (95% interval 0.856 to 0.886), in line with validation; on Messidor-2, QWK 0.767 (0.732 to 0.798), with referable DR sensitivity 0.832 and specificity 0.911 (`5_evaluation/01_test_final_model.ipynb`).
- **Grad-CAM checks (2026-12-20):** the heatmap of ENS-03 (the average of its 8 members' Grad-CAM maps) keeps a median 93% of its heat inside the retina, and hiding its top 10% lowers the referable probability by 0.215 more than hiding the same region turned around (95% interval 0.187 to 0.247). The model randomisation check failed (median Spearman 0.55, limit 0.5). On a 2-core CPU, ENS-03 takes about 12 seconds per photo with its heatmap (`6_explainability/01_grad_cam.ipynb`).
- **Time in the model service (2026-12-24):** on our laptop (Intel Core i3-1005G1, 2 cores), ENS-03 takes a median of 11.9 seconds per photo with its heatmap (11.4 to 12.8), and EXP-003 with TTA 2.7 seconds (`7_apps/backend/time_models.py`: 10 made-up photos, networks of the same size with random weights). We had decided before measuring to run ENS-03 if its median was at most 30 seconds, so the model service runs ENS-03.
- **Evidence / links:** D-021, D-023; `4_modeling/05_final_combination.ipynb`; `4_modeling/experiments.md`.

## D-023: The final model is chosen by validation QWK; D-021 still tells which changes are real
- **Date:** 2026-12-13
- **Status:** ✅ Accepted (fixed before the ensemble, EXP-006 and later runs were looked at)
- **Decided by:** Malak (baseline training)
- **Context:**
  - After EXP-002 to EXP-005, no single change passed D-021: every validation QWK was between 0.833 and 0.843, and every difference from EXP-002 had a 95% interval that includes 0.
  - D-021 keeps the simpler or cheaper setting when a gain is not clearly real. That protects the report from claims that rest on chance, but our priority is the most accurate model.
  - We planned more runs (ensembles, family B, a larger network, learning rate, weight averaging, test-time augmentation, predicting the grade as a number), up to 15–20 in total.
- **Decision:**
  1. **Ablations:** each experiment still changes one setting from the reference run, EXP-002, and we compare it with EXP-002 by D-021. We report the result as it is: a clear gain, or no clear difference.
  2. **Final model:** the candidate with the **highest validation QWK** among all runs, ensembles and runs that combine several changes. We report its gain over EXP-002 with its 95% interval, so the report says how sure the gain is.
  3. **Test set:** we use it **once**, on the final model only (`5_evaluation/`), together with Messidor-2 (D-005). That is the score we report as the model's performance.
- **Alternatives considered:**
  - Use D-021 for the final choice too: the safest claims, but we might throw away a better model whose gain is real but too small to prove on 2,864 photos.
  - Choose by test score: this would make the test score optimistic and leave us with no honest final measurement.
- **Consequences:** picking the best of many runs on validation makes the best validation QWK a bit optimistic; the single test evaluation gives the unbiased score. The more candidates we compare, the more this matters, so we limited the number of runs (15–20).
- **Evidence / links:** D-021; `4_modeling/experiments.md`; `4_modeling/02_compare_runs.ipynb`.

## D-022: Trained models are kept as a private Kaggle model
- **Date:** 2026-12-12
- **Status:** ✅ Accepted
- **Decided by:** Malak (baseline training)
- **Context:** every training run produces weights (about 16 MB for EfficientNet-B0) that later runs, the evaluation, Grad-CAM and the model service need to load. Colab loses its files when the runtime ends, and we don't use Google Drive (D-002). The models are trained on EyePACS, APTOS and DDR photos, whose terms allow research use only.
- **Decision:** each run uploads its kept model, settings, learning curves and validation predictions as a new version of our **private** Kaggle model `malaakbattatt/dr-grading`, one variation per run (`exp-002`, `exp-003`, …). The notebook stops if the model is public, and checks after the upload that it is private.
- **Alternatives considered:**
  - Hugging Face Hub or a GitHub Release (the earlier plan): a release of a public repo is public, and we would need a second account and token.
  - Google Drive: ruled out by D-002.
- **Consequences:** the same Kaggle token serves the photos and the models. The model service downloads its model with a token; sharing a model with the team means adding them as collaborators on Kaggle.
- **Evidence / links:** `4_modeling/exp_002_b0_384.ipynb` (last step); `kagglehub.model_upload` creates new models as private.

## D-021: How training runs are compared
- **Date:** 2026-12-12
- **Status:** ✅ Accepted (fixed before any training run on the final split)
- **Decided by:** Malak (baseline training)
- **Context:** the baseline runs change one setting at a time (input size, imbalance handling, EyeQ Reject photos, family B copies; D-009, D-019). On 2,864 validation photos, two runs can differ in QWK just by chance, so "higher" is not enough reason to keep a change.
- **Decision:**
  - Both runs predict the same validation photos. We measure the difference in **QWK** with a **paired bootstrap** (the photos resampled 2,000 times, the same photos for both runs), which gives its 95% interval.
  - We **keep the change only if that interval is above 0**. Otherwise we keep the simpler or cheaper setting (for example 384 px rather than 512 px, or no extra photos).
  - We report macro-F1 and the recall of every grade with each comparison, and flag any grade whose recall drops by more than 5 points, for the discussion.
  - Each run keeps the epoch with the best validation QWK (D-006).
- **Alternatives considered:**
  - Keep whichever run scores higher: then differences of a few thousandths, often chance, would decide.
  - Several seeds per setting: more reliable, but each run costs 25–45 minutes of GPU time.
- **Consequences:** some changes end up as "no clear difference", which is an honest result for the report. The test set stays untouched until we choose the final model.
- **Evidence / links:** `src/training.py` (`paired_bootstrap`), `4_modeling/exp_003_b0_512.ipynb` (Step 5).

## D-020: APTOS camera layout: handled in training and checked by source and Grad-CAM
- **Date:** 2026-12-12
- **Status:** ✅ Accepted. **Extended on 2026-12-12** after the training-input check: side bands (point 2 below).
- **Decided by:** Malak (image preparation; side bands: baseline training)
- **Context:**
  - The second run of `3_data_preparation/02_prepare_images.ipynb` (revised crop) centres every retina: 1.0% of photos are more than 26 px off-centre (limit 2%).
  - **The pre-set grade check failed:** among APTOS photos, 0.17% of No DR photos are off-centre against 5.62% of Mild and 7.95% of Proliferative photos (largest difference 7.79 points; limit 2). EyePACS and DDR are even across grades.
  - The pictures show the cause: the diseased APTOS photos are cut off unevenly by their camera (more at the bottom), unlike the No DR photos. Some APTOS photos also have a dark-grey background. This fits D-013 (different cameras or clinics). It is in the photos themselves, so no crop can remove it.
- **Decision:**
  1. Keep the prepared photos (the dataset uploaded on 12 December 2026).
  2. **Training:** every photo is loaded with `circle_mask` (everything outside 96% of the retina's circle blacked out), and every training photo gets **random black bands at the top and bottom (up to 20% each, `BAND_MAX`) and at the left and right (up to 10% each, `SIDE_BAND_MAX`)**, then a random rotation, so the shape of the bands cannot predict the grade.
  3. **Check:** we look at masked samples by eye, per source and grade, before the first real run. We report results per source, and use Grad-CAM to see whether the model looks at lesions or at the edges (D-013).
- **Alternatives considered:**
  - Black out the same top and bottom bands in every photo: this removes real retina, and lesions, from EyePACS and DDR photos just to hide one camera's framing.
  - Mask with each photo's fitted oval during preparation (one more run): an option if the masked samples showed background left inside the circle.
- **Why we added side bands:** `4_modeling/01_check_training_inputs.ipynb` measured the cuts on every photo. At the top and bottom, the 99th percentile in APTOS is at most 18.2% in every grade, so the 20% bands cover the real cuts. At the sides (Step 2b, which we added after the check by eye showed APTOS photos cut on all four sides), **the pre-set check failed**: such photos are 1.4% of APTOS No DR photos but 8.3% of Moderate (largest difference 6.87 points; limit 2). Bands at the top and bottom alone, even after rotation, never give a photo four straight sides, so this shape could still point to the grade. A 10% limit for the side bands covers the real side cuts (99th percentile at most 10.0% in every APTOS grade). We also considered side bands of up to 20%: they would hide about 16.7% of the retina on average, vs 10.4% with 10% side bands and 8.3% with no side bands (estimated by simulating the band sizes on a circle). The bands never reach the centre of the retina (within about 64% of its radius), and validation, test and the model service always see the whole photo.
- **Consequences:** other camera differences (colour, field shape) may still remain; the per-source results and Grad-CAM are how we test this. The failed check stays recorded as failed.
- **Evidence:** `3_data_preparation/02_prepare_images.ipynb` (Step 2 table, Step 3 pictures); `4_modeling/01_check_training_inputs.ipynb` (Steps 2, 2b and 3).

## D-019: Image quality: EyeQ labels as a training experiment and an evaluation breakdown
- **Date:** 2026-12-12
- **Status:** ✅ Accepted (fixed before counting Reject photos in our data)
- **Decided by:** Malak (image preparation)
- **Context:**
  - Some photos are too blurry, dark or bright to show lesions, but they still have a grade.
  - The EyeQ dataset (Fu et al., MICCAI 2019) grades 28,792 EyePACS images as Good, Usable or Reject. It covers **5,324 of our 16,070 EyePACS photos (33%)** and no APTOS or DDR photos.
  - In EyeQ's own table, Reject is much more common among Proliferative photos (61% of its training part) than among No DR photos (17%). So dropping every Reject photo would remove mostly severe cases.
- **Decision:**
  1. **Evaluation breakdown:** we don't remove any photo from validation or test. For the photos with an EyeQ label, we also report results separately for Good, Usable and Reject.
  2. **Training experiment:** we train the baseline with and without the EyeQ Reject photos (training side only) and compare the two runs on validation, one change at a time. We keep the better one.
  3. **Later, for the app (Phase 8):** a quality model trained on the EyeQ labels, to tell users to retake unusable photos, and possibly to score every photo, including APTOS and DDR.
- **Alternatives considered:**
  - Drop every Reject photo everywhere: this removes mostly Proliferative photos, and makes validation and test less like reality.
  - Our own thresholds for brightness, contrast and sharpness: not checked against expert judgement.
- **Consequences:** the quality filter only reaches the third of EyePACS that EyeQ covers; we state this limitation with the results.
- **Outcome:** EXP-005 (training without the Reject photos) made no clear difference (QWK −0.003, 95% interval includes 0), so we kept them in training (`4_modeling/exp_005_b0_384_no_reject.ipynb`).
- **Evidence:** [EyeQ labels](https://github.com/HzFu/EyeQ) (`Label_EyeQ_train.csv`, `Label_EyeQ_test.csv`: code 2 = Reject, 5,540 images).

## D-018: Prepared images: cropped, square, 512 px, kept as a private Kaggle dataset
- **Date:** 2026-12-11
- **Status:** ✅ Accepted (fixed before the preparation was run). **Crop revised on 2026-12-12** after the first run (points 1–2 below).
- **Decided by:** Malak (image preparation)
- **Context:**
  - The training setup test (`4_modeling/00_training_setup_test.ipynb`) found that loading is the bottleneck: 2 CPU workers load 39 photos/s at 384 px, while the GPU trains 159 photos/s. One epoch took about 7 minutes.
  - Decoding the full-size photos is the slow part, so preparing them once removes most of that work.
  - We don't connect Colab to Google Drive (D-002), so the prepared photos need another place to live between sessions.
- **Decision:**
  1. **Find the retina and fit its circle:** pixels that differ from the background by more than the background's own level in the corners, filled out to their outline; the circle (or oval) is fitted to the retina's edge where the photo's border does not cut it off.
  2. **Crop a square centred on that circle, without squashing:** where the square goes past the photo (a retina cut off at the top and bottom), it is filled with black.
  3. **Resize to 512 × 512 px**, the largest input allowed by D-013. Smaller inputs are made from these during training.
  4. **Save as JPEG, quality 95**, named `<base_id>.jpg`, with a `manifest.csv`.
  5. **Keep them as a private Kaggle dataset**, which every training session downloads.
  6. **The model service prepares new photos with the same code** (`src/preprocess.py`), so the model always sees photos prepared the same way.
- **Why private:** the EyePACS and APTOS competition rules don't allow redistribution (APTOS: non-commercial research and educational use only). The dataset is only storage for our training, and we never publish it.
- **Alternatives considered:**
  - Prepare the photos at the start of every session: no upload needed, but we would spend the preparation time in every session.
  - Squash each photo to a square: distorts the round retina.
  - Prepare at 384 px only: 512 px is allowed by D-013 and fits in the GPU's memory (7.1 GB at peak in the setup test).
- **Consequences:**
  - Epochs should become much faster (estimated at 1.5 minutes at 384 px and 2.6 minutes at 512 px, to be measured in the first training run). *Measured later:* about 2.3 minutes per epoch at 384 px in Colab and 1.8 minutes on Kaggle (EXP-002, EXP-004).
  - DDR photos, 512 × 512 before cropping, are enlarged slightly after cropping. This adds no detail.
  - A change to the preparation means a new version of the Kaggle dataset.
- **Why we revised the crop:** the first run cropped to the bounding box of the field of view. When we checked it by eye, the APTOS photos of grades Mild to Proliferative had the retina pushed to the top with a black band below, while the No DR examples were centred: a background slightly lighter than its corners had been counted as retina. A layout that differs by grade could let the model recognise the grade from the layout instead of the lesions. The revised crop centres every retina, and the notebook measures the centring of every photo by source and grade.
- **Evidence:** `3_data_preparation/02_prepare_images.ipynb`, `4_modeling/00_training_setup_test.ipynb`.

## D-017: The split: by patient, 70 / 15 / 15, balanced by grade and source
- **Date:** 2026-12-11
- **Status:** ✅ Accepted (fixed before the split was run)
- **Decided by:** Malak (split)
- **Context:**
  - The split that came with the dataset leaks (D-003), so we make our own (D-004).
  - The data audit produced the selection to split: 19,941 base photos and 3,602 family B copies (D-016).
  - Severe is the smallest grade, with 1,093 base photos.
- **Decision:**
  1. **Groups:** photos are grouped by patient (an EyePACS patient's photos together; any other photo alone), and a group never spans two sides.
  2. **Training-only:** every kept copy, and every photo of the same EyePACS patient, goes to train. Validation and test contain untouched originals only.
  3. **Proportions:** all other photos are split **70 / 15 / 15**, balanced by **grade and source**: every source-and-grade combination is divided in the same proportions.
  4. **Seed 42**, and one split of the full selection, so validation and test are the same with or without family B (D-009).
  5. The result is committed as `3_data_preparation/split_v1.csv`.
- **Why 70 / 15 / 15:** it leaves roughly 160 Severe photos in each of validation and test, vs roughly 110 with 80 / 10 / 10 (estimates from the 1,093 Severe photos; the notebook gives the exact counts). Per-grade scores on so few photos are noisy, so a larger test set is worth a smaller training set. The external test on Messidor-2 (D-005) adds a second, independent test.
- **Why grade and source:** we report results per source, and we have to check the APTOS image-size risk (D-013) on a test set where each source is fairly represented.
- **Alternatives considered:**
  - 80 / 10 / 10: about 2,000 more training photos (an estimate), but a noisier Severe score.
  - Balancing by grade only: a source could be over- or under-represented in validation or test by chance.
- **Consequences:**
  - Balancing by grade gives every side **the same mix** of grades; it doesn't make the grades equal in size. The grades stay **imbalanced**, as they are in reality: No DR 47.8%, Moderate 26.1%, Proliferative 10.7%, Mild 9.9%, Severe 5.5% of the base dataset. Validation and test keep this real mix so that their scores mean something; we handle the imbalance during training (class weights or balanced sampling) and through the metrics (D-006).
  - The image-quality step (EyeQ labels) could later remove photos from any side. That doesn't create leakage, so we wouldn't redo the split.
- **Evidence:** `3_data_preparation/01_make_split.ipynb`.

## D-016: Near duplicates: keep only pairs confirmed by eye
- **Date:** 2026-12-10
- **Status:** ✅ Accepted. **Outcome** (`04_confirmed_near_duplicates.ipynb`, 2026-12-10): 39 pairs scored 0.90 or more; checked by eye, all 39 show the same eye (35 the same photo, 4 unsure). With the exact duplicates: 164 groups, 338 photo IDs. The policy removes 210 photos, leaving 19,941 base and 3,602 family B photos.
- **Decided by:** Malak (data audit)
- **Context:**
  - **The matcher failed D-014 on our data** (`03_near_duplicates.ipynb`, run of 2026-11-24).
    - At the threshold the rule gave (0.715), it found 98.84% of the copies and 98.42% of the re-saved photos; at least 99% was required.
    - Weakest: brightened copies (family D, `FA`) 95.03%, re-saved DDR photos 96.93%.
  - **The picture check showed false matches above the threshold,** mostly DDR–DDR pairs. Neither of our different-eye sets covered DDR–DDR pairs. One chained group joined 165 photos from four sources.
  - **Improving the matcher would be slow.** We estimated one to two weeks to re-calibrate it with a DDR–DDR test set (an estimate, with no guarantee of passing), which would delay the split and the first model.
- **Decision:**
  1. **Candidates:** the matcher only *proposes* pairs. Every pair scoring **0.90 or more** that is not already an identical file is **checked by eye** (`04_confirmed_near_duplicates.ipynb`, Step 4).
  2. **Unsure** counts as the same photo (the safe side against leakage).
  3. If **more than 400 pairs** need checking, we stop and decide again.
  4. **The decisions are saved in the repo** as `2_data_exploration/confirmed_near_duplicates.csv`. This is an exception to "CSVs are regenerated": a check by eye can't be redone by code.
  5. **Policy:** exact duplicates (D-012) plus confirmed near duplicates go through the D-012 policy.
- **Why 0.90:** in notebook 03's picture check, false matches appeared up to about 0.92, and a likely real copy at 0.921. We chose the cut from the pairs shown there, so it is a judgement, not a measured rate. We check every pair above it by eye anyway.
- **Consequences:**
  - We don't claim to find *all* near copies. Some below 0.90 may remain, so the internal test may be a bit optimistic. The external test on Messidor-2 (D-005) doesn't depend on them.
  - This is a change of method after a failed pre-set test, and we record it here as that.
- **Alternatives considered:**
  - Improve the matcher and repeat D-014 with a DDR–DDR set: the strongest option, but slow and uncertain.
  - Exact duplicates only: no extra time, but it leaves the clear near copies we saw in notebook 03.
- **Evidence:** `03_near_duplicates.ipynb` (Steps 4, 6, 7), `04_confirmed_near_duplicates.ipynb`.

## D-015: The near-duplicate matcher: method, development data and scope
- **Date:** 2026-11-24
- **Status:** ✅ Accepted (method and scope). Whether it passes on our data is decided by D-014's rule in notebook 03. **It did not pass** (2026-11-24); since D-016 the matcher only proposes pairs for a check by eye.
- **Decided by:** Malak (data audit)
- **Context:**
  - Exact copies are found by fingerprints (D-012).
  - Near copies (resized, re-compressed, squeezed, flipped, recoloured) need a matcher.
  - Developing it directly on our dataset was too slow, since one full run takes about an hour.
- **Decision:**
  1. **Method:** compare **vessel patterns** (`src/duplicates.py`).
     - The field of view is found and mapped onto a fixed square.
     - A black top-hat keeps the vessels, computed from the green and the brightest channel.
     - A quick search finds candidates over the 8 flips / 90° turns, and a full score is computed for each candidate.
  2. **Development data:** we built and checked the method on the public DeepDRiD dataset (1,600 photos, two of each eye), with copies made like ours. This only prepared the method; the threshold and the verdict come from our own data (D-014).
  3. **D-014's rule made precise:**
     - the threshold is the lowest score at which both different-eye sets have at most 0.1% false matches;
     - a same-photo pair counts as found only if the quick search (10 candidates) finds it **and** its score reaches the threshold.
  4. **Scope:** the matcher finds the same **photo**, not every photo of the same eye.
     - EyePACS: both eyes of a patient are kept together in the split through the patient number (D-017). Note: notebook 04 found all 14 confirmed EyePACS near copies filed under two different patient numbers, so the patient number alone does not catch copies of one eye (see D-016's outcome).
     - APTOS and DDR have **no patient IDs**, so we can't detect two different photos of the same eye there. We state this as a limitation.
- **Alternatives considered:**
  - Perceptual hashes. Rejected: they mostly encode the shared bright-disc-on-black shape.
  - An earlier log-polar fingerprint. Rejected: on stand-in data its copies (0.29–0.70) and different eyes (up to 0.32) overlapped.
  - Developing on our own data. Rejected: about 1 h per round.
- **Evidence:** `2_data_exploration/matcher_development/README.md`, the DeepDRiD results:
  - threshold 0.669;
  - 99.4–100% of every kind of copy at or above it;
  - 1 false match in 3,189 different-eye pairs.

## D-014: How the near-duplicate threshold is chosen
- **Date:** 2026-11-21
- **Status:** ✅ Accepted (fixed before the matcher was run on the real data). **Outcome:** the matcher failed this test (`03_near_duplicates.ipynb`, 2026-11-24); see D-016.
- **Decided by:** Malak (data audit)
- **Context:**
  - Byte-identical copies are found exactly (D-012).
  - Copies that were resized, re-compressed, flipped or recoloured need a similarity score and a threshold.
  - Choosing the threshold by looking at a few pairs is the small-sample approach that misled us in notebook 01.
- **Decision:** we set the threshold from pairs whose answer we know, measured in full, before looking at any unknown pair.
  - **Same photo:** all ~14,100 copy/original pairs known by name, and every base photo re-saved by code (resized, re-compressed, cropped a few %).
  - **Different eyes:** all EyePACS left/right pairs of the same patient, and each EyePACS photo's closest DDR photo (US vs China, so a real duplicate is implausible).
  - **Pass rule:** ≥ 99% found on both same-photo sets, and ≤ 0.1% false matches on both different-eye sets. If both can't be met, we improve the matcher, not the threshold.
  - **Visual check afterwards:** every accepted match across different names (a random sample per score band if there are hundreds), plus the band just below the threshold.
- **Limit:** we have no known examples of the same eye photographed twice, so we can't calibrate the matcher for that case. We list those pairs separately and judge them by eye.
- **Alternatives considered:**
  - Choosing the threshold visually from side-by-side pairs. Rejected: small sample, subjective.
  - Reusing a threshold from earlier tests on stand-in data. Rejected: there, augmented copies and different eyes overlapped.

## D-013: Model input size at most 512 px
- **Date:** 2026-11-21
- **Status:** ✅ Accepted (rule fixed before measuring)
- **Decided by:** Malak (data audit)
- **Context:** the docs assumed the images are ~600 px. Enlarging a small photo adds no detail.
- **Decision:**
  - Rule: the input size must not exceed the shorter side of 95% of base-dataset photos.
  - Measured: 99.8% have a shorter side of at least 512 px, so the input is **at most 512 px**.
  - We choose the exact size with the baseline.
- **Evidence:** `2_data_exploration/02_image_audit.ipynb`, step 4.
  - EyePACS: all 600×600.
  - DDR: mostly 512×512 (3,224 of 4,016 files).
  - APTOS: originals 358–2,848 px; `-600` copies 600×600.
  - The "~600 px" assumption is not confirmed: only 63% of base photos have a shorter side of 550–650 px (measured after the D-007 tie-break of 2026-11-23).
- **Consequence: APTOS image size depends on the grade** (step 4, measured on the originals only):
  - median shorter side: No DR 1,050 px; Mild 1,736, Moderate 1,958, Severe 1,944, PDR 1,958;
  - APTOS seems to have photographed healthy and diseased eyes differently (likely different cameras or clinics);
  - resizing to one input size hides the size, but not necessarily the camera's look, and the selection can't remove this;
  - we check it during training: results per source, and Grad-CAM (does the model look at the retina or at the edges?).
  - (In the first run, the selected APTOS photos looked as if Severe photos were 600 px. That part came from the selection rule and is fixed in D-007.)

## D-012: Duplicate photos under different names
- **Date:** 2026-11-21
- **Status:** ✅ Accepted. Applied after the near-duplicate check (D-014), together with the near copies it finds.
- **Decided by:** Malak (data audit)
- **Context:** `2_data_exploration/02_image_audit.ipynb`, steps 5–6.
  - 177 groups of byte-identical files carry different photo names. They form **135 duplicate photo groups** (275 photo IDs).
  - All are within one source: APTOS 123, DDR 9, Messidor-1 2, IDRiD 1.
  - **31 groups have conflicting grades** (30 APTOS, 1 IDRiD); 9 differ by 2 grades or more.
  - Our labels match APTOS's official `train.csv` 100%, so these conflicts come from APTOS's own labels.
- **Decision:**
  1. Same photo with **different grades** → drop all of its copies from the training pool. The true grade is unknown.
  2. Same photo with the **same grade** → keep one photo: the original, then family A, then family B.
  3. Any match with a **Messidor** photo → remove it from the training pool, so the external test stays untouched.
  4. Related (steps 2–3): a nearly black original (pixel std < 5) excludes that file only. The photo may still be used through one of its copies.
- **Effect (exact duplicates only):** 167 photos removed (62 with conflicting grades, 105 extra copies). Base dataset 20,145 → 19,978; Severe loses 16.
- **Alternatives considered:**
  - Keep one grade of a conflicting pair. Rejected: there is no way to know which is right.
  - Keep all duplicates. Rejected: the same photo would count twice and could leak across our own split.
  - For point 4, drop the whole photo when its original fails. Rejected by Malak on 2026-11-21.

## D-011: Trust the folder labels (verified)
- **Date:** 2026-11-20
- **Status:** ✅ Accepted
- **Decided by:** Malak (data audit)
- **Context:** Several patterns made us doubt the labels: IDRiD conflicts, and DDR names whose last number disagreed with the folder 30% of the time.
- **Decision:** Keep the folder labels for EyePACS, APTOS and DDR.
- **Evidence:** every photo was matched to its original dataset's official label file, and agreement was **100%** for all three sources:
  - EyePACS: 16,501 photos, train + test labels;
  - APTOS: 3,662 photos;
  - DDR: 4,016 photos, two independent mirrors that agree 100%.
  - The DDR name number is not a grade. Notebook steps 11–12.
- **Alternatives considered:** Relabelling DDR from the name number. Rejected, since it would have introduced ~800 wrong labels.

## D-010: Work in VS Code with the Colab extension
- **Date:** 2026-11-19
- **Status:** ✅ Accepted
- **Decided by:** Malak
- **Context:** Moving notebooks between Colab in the browser and the repo is clumsy. The official Google Colab extension for VS Code runs a notebook stored in the repo on a Colab runtime, with the same resources and credits.
- **Decision:**
  - Notebooks live in the repo and run in VS Code on a Colab runtime.
  - Colab Secrets may not work there, so the Kaggle token is typed in with `getpass` (never saved in the notebook).
  - The runtime can't see local files, so shared code in `src/` is cloned from GitHub (push first).
- **Alternatives considered:** Colab in the browser + "Save a copy in GitHub". It still works, but is slower to keep in sync.
- **Consequences:** Files the runtime writes (CSVs) stay on the runtime. Anything we need again is regenerated by code.

## D-009: Test whether family B copies help, instead of guessing
- **Date:** 2026-11-19, revised 2026-11-20
- **Status:** 🟡 Proposed
- **Context:**
  - 3,605 photos exist only as family B copies (random, often large hue shifts).
  - They add data (Mild +59%, Moderate +40%), but their colours could act as a shortcut, and strong hue changes may hide colour cues that matter for DR.
- **Decision:**
  - Train the same baseline twice on the **same split**: (a) base dataset, (b) base + family B copies.
  - In run (b), apply hue augmentation of similar strength to **every** training image, so unusual colours carry no class information.
  - Keep whichever scores better on validation, which contains originals only.
- **Alternatives considered:** Always drop them (loses data in the hardest grades); always keep them (untested shortcut risk).
- **Consequences:** one extra training run. The result goes in `4_modeling/experiments.md` and becomes an ablation in the report.
- **Outcome (2026-12-13):** we tested this in EXP-006 (base + family B, hue strength 0.09 on every training photo). It made no clear difference in QWK (+0.000) and clearly lowered macro-F1 (−0.022), so we keep the base dataset without family B (D-021; `4_modeling/exp_006_b0_384_family_b.ipynb`).

## D-008: Drop all IDRiD images
- **Date:** 2026-11-19
- **Status:** ✅ Accepted
- **Decided by:** Malak (data audit)
- **Context:** 22 IDRiD files appear under two different grades, and each pair is the byte-identical file. Likely cause: IDRiD's train and test sets both number from `IDRiD_001`, and grades were matched by name. So any IDRiD label in this dataset may be wrong.
- **Decision:** Remove all 233 IDRiD files from the training pool.
- **Alternatives considered:** Drop only the 22 conflicting photos. Rejected, because the other labels may be wrong in the same way without showing a conflict.
- **Consequences:** We lose about 211 photos (69 Severe). If we want IDRiD as a second external test, we use the original IDRiD release with its official labels.
- **Evidence:** `2_data_exploration/01_dataset_exploration.ipynb`, step 5c.

## D-007: Selection rule (v3): one trustworthy file per photo
- **Date:** 2026-11-19, revised 2026-11-20 and 2026-11-23
- **Status:** ✅ Accepted for *which file to keep per photo*. Final counts depend on the duplicate checks (D-012, D-014).
- **Decided by:** Malak (data audit)
- **Context:**
  - 24,916 distinct photos sit behind 45,327 files.
  - v1 and v2 of this rule judged the augmentation codes from single examples and 20-pair samples, and those results changed when the notebook was re-run.
  - v3 rests on **all** ~14,100 copy/original pairs, measured against an envelope fixed **before** looking at the results.
- **Decision:**
  1. Drop IDRiD (D-008) and Messidor (external test, D-005).
  2. Drop `GF` files and grey-processed files.
  3. Keep **one file per photo**, preferring: original → family A (`FF`, `BF`) → family B (`HFF`, `HB`, `HF`, `HBF`, `ALL`). Never family C (`FS`, `SF`) or D (`FA`).
     - *Added 2026-11-23:* among files of the same rank, prefer the full-size original over the uploader's resized `-600` copy (e.g. APTOS `x.png` over `x-600.jpg`), then the file name.
     - Before this, the rule kept whichever file came first in folder order. For APTOS that meant the 600 px copy for 629 of 3,661 photos, strongly linked to the grade (No DR 7%, Severe 63%): a shortcut a model could learn (`02_image_audit.ipynb`, step 4).
     - The change affects which file is kept, not which photos, so the counts don't change.
  4. **Base dataset** = originals + family A (20,150 photos). Family B copies (3,605) are flagged and only used in the D-009 experiment.
  5. Every copy, and the other eye of the same EyePACS patient, is **train only**. The split is made once on the full selection, so validation and test are identical with or without family B.
- **Alternatives considered:**
  - v2 (keep family B in the base set). Rejected: 74–78% of family B copies fall outside the envelope, almost all because of their colour (red/green) shift.
  - Drop all copies. That's effectively the base dataset; family B is then tested, not assumed.
  - For the tie-break (2026-11-23): keep the folder-order choice. Rejected, because the file type would stay linked to the grade, and the choice would depend on an arbitrary order.
- **Consequences:** Implemented in `src/selection.py`.
- **Evidence:** `2_data_exploration/01_dataset_exploration.ipynb`, steps 5–10; `2_data_exploration/02_image_audit.ipynb`, step 4 (tie-break).

## D-006: Main evaluation metrics
- **Date:** 2026-11-17
- **Status:** 🟡 Proposed
- **Context:** The grades are imbalanced, so plain accuracy is misleading. A model that always says "No DR" can still look decent.
- **Decision:**
  - Primary metric: **quadratic weighted kappa (QWK)**. It is the standard for DR grading and was used in the Kaggle DR competitions.
  - Also report **per-grade recall**, **macro-F1**, **accuracy**, and **referable vs non-referable DR** (AUC, sensitivity, specificity).
- **Alternatives considered:** Accuracy only. Rejected because it hides failure on rare grades.
- **Consequences:** Model selection and threshold tuning use validation QWK.

## D-005: Use Messidor-2 as an external test set
- **Date:** 2026-11-17
- **Status:** 🟡 Proposed (confirm with supervisor)
- **Context:** We can't fully trust the labels and construction of the Kaggle re-packaged dataset. A test set from the same pool also overestimates real-world performance.
- **Decision:**
  - Use **Messidor-2 with Krause et al. adjudicated grades** as the final external test.
  - Remove **all** Messidor (and IDRiD) images from the training pool.
- **Alternatives considered:**
  - (a) Test only on our own re-split of the Kaggle data. Weaker evidence of generalisation.
  - (b) Rebuild everything from the original datasets. Cleaner, but much more work, and fewer Severe images without EyePACS.
- **Consequences:**
  - We expect lower scores on Messidor-2 than on the internal test. We report both and explain the gap.
  - Messidor-2 has only 75 Severe images, so its Severe scores are rough estimates. Report them with confidence intervals.

## D-004: Rebuild the train/val/test split ourselves
- **Date:** 2026-11-17
- **Status:** ✅ Accepted. Which files to keep: D-007 (v3); labels verified: D-011
- **Context:** See D-003.
- **Decision:**
  - Group files by **original photo** (`base_id`), and by **patient** for EyePACS.
  - Keep **one file per photo**: the original if it exists, otherwise the least-altered acceptable copy (D-007).
  - Drop sources with unreliable labels (IDRiD, D-008).
  - Split by group, so every version of a photo and both eyes of a patient land in the same split.
  - Do augmentation **on the fly, during training only**.
  - Handle class imbalance with class weights or balanced sampling, not stored copies.
- **Alternatives considered:** Keep the provided split. Rejected because of the leakage (D-003).
- **Consequences:**
  - The training set gets smaller but honest.
  - Rare grades (especially Severe) will have far fewer images.
  - We also need a pixel-level duplicate check for renamed copies.

## D-003: Do not use the provided train/val/test split
- **Date:** 2026-11-17
- **Status:** ✅ Accepted
- **Context:** The filename audit showed the dataset was augmented before splitting. 4,676 original photos appear in more than one split. 46.5% of test files (95% of Severe) are versions of a training photo.
- **Decision:** Never report results on the provided val/test splits.
- **Alternatives considered:** None viable. Any score on those splits is inflated.
- **Evidence:** `2_data_exploration/01_dataset_exploration.ipynb` (Step 3); `1_datasets/README.md` (Known issues).

## D-002: Don't connect Colab to Google Drive
- **Date:** 2026-11-17
- **Status:** ✅ Accepted
- **Context:** Team preference.
- **Decision:**
  - Download data fresh in each Colab session.
  - Keep small outputs by downloading them or committing them to this repo.
  - Store trained model weights on Hugging Face Hub or GitHub Releases. *Replaced by D-022:* the models are kept as a private Kaggle model.
- **Consequences:** any notebook must be able to run from scratch in a new session.

## D-001: Use Google Colab as the main compute platform
- **Date:** 2026-11-17
- **Status:** ✅ Accepted
- **Context:** We need free or cheap GPU access, and Colab offers more credit capacity than Kaggle for our use.
- **Decision:**
  - Use a CPU runtime for data work and a GPU only for training.
  - Load data with `kagglehub`, with the token stored in Colab Secrets.
- **Consequences:** disconnect runtimes when idle, to save credits.
- **Update (2026-12-13):** when Colab's GPU quota ran out, we also ran some training on Kaggle notebooks; the notebooks run on both (each run's notebook records where it ran).
