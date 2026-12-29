# 7 · Apps (web and mobile)

**Goal:** let doctors and patients upload a fundus photo and get a grade plus an explanation heatmap.

## Model API contract

[`api_contract.md`](api_contract.md) fixes what the apps send to the model service (`POST /predict` with one photo) and what comes back: the grade, the confidence for each grade, whether to refer, and the explanation heatmap. A mock service with made-up answers and the real service both follow it, so the apps can be built against the mock and then use the real model without changes. Changes are agreed by the whole team and raise its version.

## Layout
```
01_photo_quality_limits.ipynb    first version of the photo quality check: two simple limits (not used)
02_photo_quality_network.ipynb   the photo quality check of the service: a small network, compared with simple measures
api_contract.md   what the apps send to the model service and what comes back
backend/          the model service: the real one, and a mock with made-up answers (see backend/README.md)
```
The web app and the mobile app are **one Flutter project**, built for both. For now it is developed in a separate, private repository; we may add it here later. The app talks to the model service only through the contract.

The real model service runs our final model, ENS-03 (D-024). It downloads the trained networks from our private Kaggle model.
Model weights are **never** committed here.

## Planned features (to agree with the supervisor)

Our supervisor asked for features **beyond image classification**. Candidate ideas:

| Feature | For | Notes |
|---|---|---|
| DR grade + confidence | doctors, patients | Core output |
| Explanation heatmap (Grad-CAM) | doctors | Overlay on the uploaded photo |
| Refer / don't refer recommendation | patients, doctors | Based on referable DR (grade ≥ 2) |
| Image quality check | everyone | Warn if the photo is too dark, blurry or not a fundus photo |
| Downloadable PDF report | doctors, patients | Grade, heatmap, date, disclaimer |
| Plain-language explanation of each grade | patients | What the grade means and next steps |
| Separate doctor / patient views | both | More detail for doctors, simpler language for patients |
| Upload history | doctors | Track a patient over time (needs secure storage, so maybe out of scope) |

Always show the disclaimer: research project, **not a medical device**.
