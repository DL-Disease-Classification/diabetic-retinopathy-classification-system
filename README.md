<div align="center">

# Diabetic Retinopathy Grading with Explainable AI

**A model, a service and a web and mobile app that grade diabetic retinopathy from a photo of the retina, and show which areas of the photo influenced the result.**

![Python](https://img.shields.io/badge/Python-257de0?style=flat-square&logo=python&logoColor=white)
![PyTorch](https://img.shields.io/badge/PyTorch-257de0?style=flat-square&logo=pytorch&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-257de0?style=flat-square&logo=fastapi&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-257de0?style=flat-square&logo=flutter&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-257de0?style=flat-square&logo=firebase&logoColor=white)
[![License: MIT](https://img.shields.io/badge/License-MIT-666666?style=flat-square)](LICENSE)

[How it works](#how-it-works) · [Results](#results) · [Repository](#repository) · [Getting started](#getting-started)

</div>

<div align="center">

| 🟢 | 🟡 | 🟠 | 🔴 | 🟣 |
|:---:|:---:|:---:|:---:|:---:|
| **0 · No DR** | **1 · Mild** | **2 · Moderate** | **3 · Severe** | **4 · Proliferative** |
| No visible signs | A few tiny red dots | Small bleeds and deposits | Bleeds across the retina | Fragile new vessels |
| | | *Needs an eye doctor* | *Needs an eye doctor* | *Needs an eye doctor* |

<sub>The five grades of diabetic retinopathy, with typical signs of each</sub>

</div>

## About the project

Diabetic retinopathy (DR) is a complication of diabetes that damages the retina, and a leading cause of preventable blindness. Early treatment can save sight, but early DR usually has no symptoms, so eyes have to be checked regularly. There are not enough specialists to check everyone.

Our system helps doctors by suggesting one of the five grades and pointing out the eyes that need attention. We call these eyes *referable* (grade 2 or higher).

<table>
  <tr><td><b>Team</b></td><td>Malak Battatt (lead), Mayar Battat, Hassan Sheikh Qasem</td></tr>
  <tr><td><b>Supervisor</b></td><td>Dr. Samer Sweileh</td></tr>
  <tr><td><b>University</b></td><td>Palestine Technical University – Kadoorie, Faculty of Information Technology and Artificial Intelligence</td></tr>
  <tr><td><b>Graduation project</b></td><td>2026–2027</td></tr>
</table>

> [!IMPORTANT]
> This is a student research project. It is **not a medical device** and must not be used for diagnosis or treatment.

## How it works

```mermaid
flowchart LR
    A["Retina photo"] --> B["Prepare<br/>crop and resize"]
    B --> C{"Good enough<br/>to grade?"}
    C -- "No" --> D["Ask for a<br/>new photo"]
    C -- "Yes" --> E["Grade<br/>8 networks"]
    E --> F["Explain<br/>heatmap"]
    F --> G["Result<br/>in the app"]
    classDef step fill:#257de0,stroke:#257de0,color:#ffffff
    classDef ends fill:#eef5fd,stroke:#257de0,color:#191919
    classDef stop fill:#f47230,stroke:#f47230,color:#191919
    class B,E,F step
    class A,C,G ends
    class D stop
```

| Part | What it does |
|---|---|
| **Quality check** | Small networks recognise photos that are too poor to grade |
| **Grading model** (ENS-03) | Averages 8 EfficientNet networks, and each one looks at the photo in 8 flipped and turned versions |
| **Heatmap** (Grad-CAM) | Shows the areas that influenced the result, but does not mark exact lesions |
| **App** (Flutter, Firebase) | In Arabic and English. Doctors see the grade and the heatmap, and can correct the grade and add notes. Patients follow their results, blood sugar, medicines and appointments |

## Results

We tested the final model once on two sets of photos that were not used for training or for choosing the model. Messidor-2 comes from other hospitals, and its grades were given by a panel of retina specialists.

| Test set | Photos | QWK (95% interval) | Accuracy | Sensitivity | Specificity | AUC |
|---|---|---|---|---|---|---|
| Our test set | 2,861 | **0.872** (0.856–0.886) | 78.5% | 87.8% | 93.6% | 0.968 |
| Messidor-2 | 1,744 | **0.767** (0.732–0.798) | 73.7% | 83.2% | 91.1% | 0.956 |

*QWK (quadratic weighted kappa) measures the agreement with the doctors' grades: 1 is perfect, and large mistakes count more than small ones. Sensitivity, specificity and AUC are for finding referable eyes.*

![Main scores with 95% intervals, and recall by grade, on validation, our test set and Messidor-2](5_evaluation/figures/fig01_validation_test_messidor2.png)

### What we learned

- **The data needed careful cleaning.** The public dataset we started from has 45,327 files but only 24,916 different photos, and 46.5% of its test files are versions of a training photo. We cleaned it to 19,941 photos and made our own split by patient.
- **Combining models helped most.** No single change to our baseline model gave a clear gain. Averaging several models did.
- **Dangerous mistakes are rare.** Severe or Proliferative eyes were graded No DR or Mild in 7 of 458 cases on our test set, and in 1 of 110 on Messidor-2.

### Limitations

- Mild DR is hard to recognise: the model finds only 28% of the Mild eyes in our test set.
- The scores are lower on photos from EyePACS, one of the three source datasets (QWK 0.830, against 0.913 and 0.941 for the other two).
- One of our four checks of the heatmaps failed, and two of our checks of the photo quality networks. The details are in [`6_explainability/`](6_explainability/README.md) and [`7_apps/02_photo_quality_network.ipynb`](7_apps/02_photo_quality_network.ipynb).
- The system has not been tested on real phone photos or in a clinic.

## Repository

| Folder | Contents |
|---|---|
| [`1_datasets/`](1_datasets/README.md) | The datasets we use, their terms and citations (no images) |
| [`2_data_exploration/`](2_data_exploration/README.md) | What is in the data: sources, labels, duplicates and leakage |
| [`3_data_preparation/`](3_data_preparation/README.md) | Our split, and preparing the photos |
| [`4_modeling/`](4_modeling/README.md) | Training notebooks, comparison of the runs, and the [experiment log](4_modeling/experiments.md) |
| [`5_evaluation/`](5_evaluation/README.md) | The final tests |
| [`6_explainability/`](6_explainability/README.md) | Grad-CAM heatmaps, and checks of how far they can be trusted |
| [`7_apps/`](7_apps/README.md) | The app, the model service and the [API contract](7_apps/api_contract.md) between them |
| [`src/`](src/README.md) | Python code shared by the notebooks and the service |
| [`notes/`](notes/decision_log.md) | Every important decision, with its reasons |

## Getting started

### Notebooks

They run in Google Colab, in the browser or in VS Code with the Colab extension. Open a notebook from this repository, add a Kaggle API token to the Colab Secrets as `KAGGLE_API_TOKEN`, and run the cells in order.

### Model service

This starts the mock service, which gives made-up answers and needs no access to our files (Windows PowerShell, from the main folder):

```powershell
pip install -r 7_apps/backend/requirements.txt
uvicorn app:app --app-dir 7_apps/backend
```

For the real service, see [`7_apps/backend/README.md`](7_apps/backend/README.md).

### App

The app needs Flutter, and one of the two services has to be running:

```powershell
cd 7_apps/frontend
flutter pub get
flutter run -d chrome
```

> [!NOTE]
> **What is not in this repository:** the prepared photos and the trained networks are stored privately on Kaggle, because of their size and the terms of the original datasets. The training, evaluation and explainability notebooks and the real service need access from the team.

## Contributing

How we work together is described in [`CONTRIBUTING.md`](CONTRIBUTING.md).

## Datasets and license

The project uses EyePACS, APTOS 2019, DDR and Messidor-2. Their terms and citations are in [`1_datasets/README.md`](1_datasets/README.md). Messidor-2 was kindly provided by the Messidor program partners (see https://www.adcis.net/en/third-party/messidor/).

Our code is available under the [MIT License](LICENSE). The license does not cover the datasets.
