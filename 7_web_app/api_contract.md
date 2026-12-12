# Model service API: the /predict contract (v0.2)

**Version 0.2** · 11 December 2026 · Status: under review by the team (Malak Battatt, Mayar Battat, Hassan Sheikh Qasim)

## Why this contract

The web and mobile apps send a retina photo to the model service and show the answer it sends back. This document fixes exactly what is sent and what comes back, so the apps and the model can be built at the same time.

- **Now:** a mock service follows this contract and returns made-up but correctly shaped answers. The apps are built and tested against it.
- **Later:** the real model replaces the mock behind the same address. The apps do not change.
- **Changes** to the contract are agreed by the whole team and raise its version number (this is v0.2, with the team's decisions of 11 December 2026).

## Endpoints

The service has two endpoints, both over HTTPS. The base address is shared once the mock is running.

| Endpoint | Method | What it does |
| --- | --- | --- |
| `/predict` | POST | Takes one retina photo and returns the grade, the confidence per grade, and an explanation heatmap |
| `/health` | GET | Says whether the service is up and which model version it runs |

`GET /health` returns, for example: `{"status": "ok", "model_version": "mock-0.1"}`.

## Request: what the app sends

`POST /predict` with `multipart/form-data`:

| Field | Type | Required | Meaning |
| --- | --- | --- | --- |
| `image` | file | yes | One retina (fundus) photo, JPEG or PNG, at most 10 MB |
| `include_heatmap` | `true` / `false` | no, default `true` | Whether to return the explanation heatmap. `false` gives a smaller, faster answer |

The app sends **no personal data** (no name, ID number or date of birth). The service does not store the photo after answering.

Example with curl:

```bash
curl -X POST https://<service-address>/predict -F "image=@eye.jpg" -F "include_heatmap=true"
```

## Response: what comes back

A usable photo returns status `200` with this JSON:

| Field | Type | Meaning |
| --- | --- | --- |
| `request_id` | text | A unique ID for this answer, for bug reports |
| `model_version` | text | Which model answered, e.g. `mock-0.1` or `v1` |
| `image_usable` | true / false | Whether the photo is good enough to grade |
| `quality_reason` | text or `null` | Why a photo is not usable, e.g. `too_blurry`, `too_dark`, `not_a_retina` |
| `grade` | 0–4 or `null` | 0 No DR, 1 Mild, 2 Moderate, 3 Severe, 4 Proliferative. `null` when the photo is not usable |
| `grade_name` | text or `null` | The grade in words, in English |
| `probabilities` | 5 numbers or `null` | The model's confidence for each grade 0–4, adding up to 1 |
| `referable` | true / false / `null` | `true` when the grade is Moderate or worse (2–4): the app shows "See an eye doctor" |
| `image_png` | text or `null` | The photo as the model analysed it: border cropped, square, 512 × 512, as base64-encoded PNG |
| `heatmap_png` | text or `null` | The explanation heatmap as a **transparent layer**, 512 × 512, base64-encoded PNG. Laid over `image_png`, it highlights the regions that drove the decision. `null` if not asked for |
| `processing_ms` | number | How long the service took, in milliseconds |

Example, usable photo:

```json
{
  "request_id": "3f9c2a71",
  "model_version": "mock-0.1",
  "image_usable": true,
  "quality_reason": null,
  "grade": 2,
  "grade_name": "Moderate",
  "probabilities": [0.05, 0.10, 0.70, 0.10, 0.05],
  "referable": true,
  "image_png": "iVBORw0KGgo...",
  "heatmap_png": "iVBORw0KGgo...",
  "processing_ms": 420
}
```

Example, photo too blurry to grade (still status `200`, so the app can ask for a new photo):

```json
{
  "request_id": "8b1d44e0",
  "model_version": "mock-0.1",
  "image_usable": false,
  "quality_reason": "too_blurry",
  "grade": null,
  "grade_name": null,
  "probabilities": null,
  "referable": null,
  "image_png": null,
  "heatmap_png": null,
  "processing_ms": 95
}
```

## Errors

A request the service cannot handle returns an error status with a short JSON body: `{"error": "<code>", "message": "<text for developers>"}`.

| Status | `error` code | When |
| --- | --- | --- |
| 400 | `no_image` | The request has no `image` field |
| 400 | `not_an_image` | The file is not a JPEG or PNG image |
| 413 | `image_too_large` | The file is larger than 10 MB |
| 503 | `model_loading` | The service has just started and is not ready yet: try again in a few seconds |
| 500 | `internal_error` | Anything else: report it with the time of the request |

A photo that opens but is not good enough to grade is **not** an error: it returns `200` with `image_usable: false` (see the example above).

## What the apps should show

A proposal for the result screen, built only from the fields above:

1. **The grade in words** (`grade_name`), with one plain sentence on what it means.
2. **A clear next step** when `referable` is `true`: "See an eye doctor".
3. **The confidence for all five grades**, from `probabilities`, as a small bar chart with the chosen grade highlighted.
4. **The heatmap** (`heatmap_png`) laid over the analysed photo (`image_png`), with an **opacity slider** from 0% (photo only) to 100% (full heatmap), and a short note: "Highlighted areas influenced the result".
5. **A retake message** when `image_usable` is `false`, using `quality_reason` ("The photo is too blurry: please take it again").
6. **A notice on every result:** "This is a screening aid, not a diagnosis."
7. **For doctors:** a notes field, the doctor's own final grade (confirming or correcting the model), and the patient's earlier results for comparison (see the next section).

Translations of grade names and messages (Arabic / English) live in the apps, not in the service.

## The mock service and the plan

The mock follows this contract exactly, so the apps can be finished before the model is.

- **What it returns:** a plausible answer for every photo: a grade, probabilities that add up to 1, `referable` computed from the grade, and a sample heatmap. Some answers come back with `image_usable: false`, so the retake screen can be tested too.
- **How it is built:** a small FastAPI service in Python, later replaced by the real model behind the same endpoints.
- **Order of work:**
  1. The team agrees on this contract (v0.1 → v1.0).
  2. The mock goes online and its address is shared.
  3. The apps are built against the mock.
  4. The real model replaces the mock; the apps are tested again, unchanged.

## On the apps' side: patient history and notes

The model service grades one photo and keeps nothing. The **history lives in the apps' own database**, on each patient's profile:

| Kept per examination | Why |
| --- | --- |
| Date and time, which eye (left or right) | Puts results in order; both eyes are followed separately |
| The photo and the full response (`grade`, `probabilities`, `heatmap_png`, `model_version`) | Lets doctors compare visits and see how the eye has changed |
| The doctor's notes and final grade | The doctor's decision is the one that counts; it also shows where the model and the doctors disagree |

- **Privacy:** these are medical records. Only the patient and their doctors can see them, the database is not public, and patients agree to their photos being stored.
- **The model does not use the history:** it grades each photo on its own. Predicting how a case will progress would need photos of the same eyes over time, which our training datasets do not provide. It is a possible future extension.

## Decisions (11 December 2026)

- [x] **Heatmap format:** base64 PNG inside the JSON, as a transparent layer over `image_png`, so the apps can offer an opacity slider.
- [x] **Referable:** Moderate or worse (grades 2–4) shows "See an eye doctor".
- [x] **Confidence:** all five grades are shown.
- [x] **Photo size limit:** 10 MB.
- [x] **Waiting time:** up to 5 minutes is acceptable. The app shows a progress indicator and stops waiting after 5 minutes. The expected time is a few seconds (an estimate, measured through `processing_ms`).
- [x] **History:** the apps keep past results on each patient's profile (previous section).
- [x] **Doctors' notes:** a notes field and the doctor's final grade, kept with each examination.
