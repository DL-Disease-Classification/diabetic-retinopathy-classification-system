# Model service (mock)

A stand-in for the DR model service, so the web and mobile apps can be built and tested before the real model is ready. It follows the contract in [`../api_contract.md`](../api_contract.md) (v0.2) exactly: same endpoints, same fields, same errors. When the real model is ready, it replaces this mock behind the same endpoints, and the apps do not change.

## What the mock does

| | Behaviour |
|---|---|
| **The photo** | Prepared with the project's real preparation code (`src/preprocess.py`): cropped to the retina, made square, 512 × 512. `image_png` is what the real model will see. |
| **Grade and confidences** | **Made up**, but always the same for the same photo (they come from a fingerprint of the file). Grades follow the dataset's real mix, from mostly No DR to rarely Severe. |
| **Heatmap** | **Made up:** one to three warm spots inside the retina, as a transparent layer to lay over `image_png` with an opacity slider. It explains nothing. |
| **Unusable photos** | About 1 photo in 10 comes back as `too_blurry`, so the retake screen can be tested. A very dark photo comes back as `too_dark`. An almost blank picture (no brighter region on a darker background) comes back as `not_a_retina`: use a plain black image to test that screen. |
| **What the mock cannot do** | It cannot tell an eye photo from any other picture: an illustration or a selfie with a darker border is accepted and given a made-up grade. The real service will reject pictures that are not fundus photos with a separate check. |
| **Version** | `model_version` is `mock-0.1`, so a result from the mock is never mistaken for a real one. |

## Run it

From the repository's root folder (Windows PowerShell):

```powershell
python -m venv .venv
.venv\Scripts\activate
pip install -r 7_web_app/backend/requirements.txt
uvicorn app:app --app-dir 7_web_app/backend --reload
```

On macOS or Linux, activate with `source .venv/bin/activate` instead.

Then open **http://localhost:8000/docs**: an interactive page where `/predict` can be tried with any photo, without writing code.

## Calling it from the apps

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
python -m pytest 7_web_app/backend
```

They check every part of the contract: each field and its type, the errors (`no_image`, `not_an_image`, `image_too_large`), unusable photos, the heatmap switch, and that the same photo always gets the same answer.
