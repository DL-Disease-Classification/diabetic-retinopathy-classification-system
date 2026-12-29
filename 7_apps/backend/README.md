# Model service

Grades one retina photo and explains the grade with a heatmap, for the web and mobile apps. There are two versions, with the same endpoints, fields and errors ([`../api_contract.md`](../api_contract.md), v0.3), so an app can switch between them without changes:

| | Start it with | What it answers |
|---|---|---|
| **The real service** (`service.py`) | `service:app` | The grade and heatmap of ENS-03, our final model (D-024) |
| **The mock** (`app.py`) | `app:app` | Made-up answers with the right shape, for building the apps without the model |

`model_version` tells them apart: `ens-03-1.1` or `mock-0.2`.

This is a research project, **not a medical device**.

## Files

| File | What it does |
|---|---|
| `service.py` | The real service |
| `ens03.py` | Loads the eight networks of ENS-03 and grades one photo |
| `photo_quality.py` | Decides whether a photo is good enough to grade |
| `app.py` | The mock |
| `common.py` | What both share: reading the photo and the errors |
| `check_models.py` | Checks that this computer gives the saved answers of ENS-03 and of the photo quality networks |
| `time_models.py` | Measures the time per photo on this computer |
| `test_app.py`, `test_service.py` | Tests of the mock and of the real service |

## Run the real service

From the repository's root folder (Windows PowerShell):

```powershell
python -m venv .venv
.venv\Scripts\activate
pip install -r 7_apps/backend/requirements-service.txt
```

The networks are in our private Kaggle model and are never kept in the repository. The first start downloads them (about 200 MB), which needs a Kaggle API token from an account that has access to the model. PowerShell asks for it and keeps it only until the window is closed:

```powershell
$env:KAGGLE_API_TOKEN = Read-Host "Kaggle API token"
uvicorn service:app --app-dir 7_apps/backend
```

After that, the networks stay in `.cache\kagglehub` in the user's home folder, and later starts need neither the token nor the internet.

The service is ready when its window says "ENS-03 is ready", or when **http://localhost:8000/health** says `"status": "ok"`. At **http://localhost:8000/docs**, `/predict` can be tried with any photo, without writing code.

## What the real service does with a photo

1. **Reads it** (JPEG or PNG, at most 10 MB) and turns it upright if the phone saved it turned.
2. **Prepares it** as our training photos (`src/preprocess.py`): cropped to the retina, square, 512 × 512. If no retina is found, a plain light border, such as the white edge of a screenshot, is cut off first.
3. **Checks its quality** with three small networks (`photo_quality.py`, D-025). A very poor photo is refused at once.
4. **Grades it** with ENS-03: the average of 8 networks × 8 flipped and turned versions of the photo.
   If the photo is poor and the grade is No DR or Mild, the service asks for a new photo, because a poor photo can't show that the eye is healthy.
5. **Makes the heatmap** for that grade (`src/explain.py`). It shows areas that influenced the result, not exact lesions (`6_explainability/README.md`).

Photos are graded one at a time, in the order they arrive, and are not kept.

**Limits for now**
- A photo is refused (`not_a_retina`) only when no bright region on a dark background is found. Another picture with a dark border can still get a grade.
- The quality check finds about three quarters of the photos that the EyeQ dataset calls Reject, and it learned from EyePACS photos only ([`02_photo_quality_network.ipynb`](../02_photo_quality_network.ipynb)). We have not tested real phone photos.

## Time per photo

Measured on our laptop (Intel Core i3-1005G1, 2 cores, no GPU) with `time_models.py`, on 10 made-up photos per model and networks of the same size with random weights:

| Model | Median | Range |
|---|---|---|
| ENS-03 | 11.9 s | 11.4 to 12.8 s |
| EXP-003 with TTA | 2.7 s | 2.4 to 3.6 s |

Before measuring, we decided to run ENS-03 if its median was at most 30 seconds, so the service runs ENS-03. With the trained networks, the grade and heatmap take a median of 12.8 seconds (11.7 to 18.6, the first photo being the slowest) on the same laptop, and the photo quality check 0.4 seconds (`check_models.py`, 10 and 12 validation photos).

## Run the mock

It needs neither the networks nor a token:

```powershell
pip install -r 7_apps/backend/requirements.txt
uvicorn app:app --app-dir 7_apps/backend --reload
```

- **Grade, confidences and heatmap:** made up, but always the same for the same photo (they come from a fingerprint of the file).
- **Unusable photos:** about 1 photo in 10 comes back as `too_blurry`, so the retake screen can be tested. A very dark photo comes back as `too_dark`, and a plain black image as `not_a_retina`.

## Calling the service from the apps

| Where the app runs | Address of the service |
|---|---|
| Flutter web, or desktop, on the same computer | `http://localhost:8000` |
| Android emulator on the same computer | `http://10.0.2.2:8000` (the emulator's name for the computer it runs on) |
| A real phone on the same Wi-Fi | start the service with `--host 0.0.0.0` added, then use `http://<the computer's IP address>:8000` |

The service accepts requests from browser apps on any address (CORS), so Flutter web can call it directly.

Example with curl:

```bash
curl -X POST http://localhost:8000/predict -F "image=@eye.jpg" -F "include_heatmap=true"
```

## Tests

```bash
python -m pytest 7_apps/backend
```

They check every part of the contract on made-up photos: each field and its type, the errors, unusable photos and the heatmap switch. For the real service, they use networks with random weights, and also check that it gives the same probabilities as the code of our evaluation. Without the packages of `requirements-service.txt`, only the mock is tested.

`check_models.py` checks the trained networks themselves: it grades 10 of our validation photos and compares the result with the predictions we saved when we chose ENS-03. It also checks the quality level of 12 other validation photos, 4 of each level, against the scores saved by `02_photo_quality_network.ipynb`. It needs access to our private Kaggle files.

**Result (29 December 2026, on our laptop):** passed. All 10 photos get the saved grade, all 12 get the saved quality level, and no probability differs by more than 0.0104 (our limit, decided before running, was 0.02).
