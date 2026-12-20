"""Reading Messidor-2: the images, the official list of exams, and the panel's grades.

Our private Kaggle copy holds the images as one zip cut into parts (``IMAGES.zip.001`` to
``.004``) and the exam list ``messidor-2.csv`` (left and right eye of each exam). The grades come
from the panel of retina specialists of Krause et al. (2018), the public Kaggle dataset
``google-brain/messidor2-dr-grades``.

``read_messidor2`` joins the parts, unpacks the images and returns one row per image, with its
exam, its grade and whether the panel found it gradable. It checks nothing itself: it returns
the counts, and the notebook decides what they must be.
"""
import glob
import os
import shutil
import zipfile

import pandas as pd


def _find(root, pattern):
    return sorted(glob.glob(os.path.join(root, "**", pattern), recursive=True))


def read_messidor2(images_root, grades_root, work_dir):
    """``(table, counts)``. ``table``: one row per image listed in the exam list, with columns
    ``image``, ``exam``, ``path`` (the unpacked image), ``gradable``, ``label`` (the panel's DR
    grade, 0-4, or empty if not gradable) and ``base_id`` (the name without its extension).
    ``counts``: the numbers the notebook checks (zip parts, images, exams, images matched)."""
    raw_dir = os.path.join(work_dir, "messidor2_raw")
    shutil.rmtree(raw_dir, ignore_errors=True)
    outer = _find(images_root, "Messidor2.zip")
    if not _find(images_root, "IMAGES.zip.0*") and outer:     # the uploaded zip was kept as it is
        with zipfile.ZipFile(outer[0]) as z:
            z.extractall(os.path.join(work_dir, "messidor2_outer"))
        images_root = os.path.join(work_dir, "messidor2_outer")
    parts = _find(images_root, "IMAGES.zip.0*")
    joined = os.path.join(work_dir, "messidor2_images.zip")
    with open(joined, "wb") as out:                            # one zip file cut into pieces
        for p in parts:
            with open(p, "rb") as f:
                shutil.copyfileobj(f, out, 1 << 24)
    with zipfile.ZipFile(joined) as z:
        names = [n for n in z.namelist() if not n.endswith("/")]
        z.extractall(raw_dir)
    os.remove(joined)
    path = {os.path.basename(n): os.path.join(raw_dir, n) for n in names}

    exams = pd.read_csv(_find(images_root, "messidor-2.csv")[0], sep=";")
    exams.columns = [c.strip() for c in exams.columns]
    exams = exams.apply(lambda s: s.str.strip())
    table = pd.concat([pd.DataFrame({"image": exams.left, "exam": exams.index}),
                       pd.DataFrame({"image": exams.right, "exam": exams.index})], ignore_index=True)
    table["path"] = table.image.map(path)

    grades = pd.read_csv(_find(grades_root, "*.csv")[0])
    stem = lambda s: s.astype(str).str.strip().str.rsplit(".", n=1).str[0].str.lower()
    grades["key"] = stem(grades.image_id)
    table["key"] = stem(table.image)
    table = table.merge(grades, on="key", how="left", validate="one_to_one")
    table["gradable"] = ((pd.to_numeric(table.adjudicated_gradable, errors="coerce") == 1)
                         & table.adjudicated_dr_grade.notna())
    table["label"] = pd.to_numeric(table.adjudicated_dr_grade, errors="coerce").astype("Int64")
    table["base_id"] = table.image.str.rsplit(".", n=1).str[0]
    counts = {
        "zip parts": len(parts),
        "images in the zip": len(names),
        "exams": len(exams),
        "listed images found in the zip": int(table.path.notna().sum()),
        "zip images in the exam list": int(pd.Series(list(path)).isin(table.image).sum()),
        "images with a grade line": int(table.image_id.notna().sum()),
        "gradable images": int(table.gradable.sum()),
    }
    return table.drop(columns="key"), counts
