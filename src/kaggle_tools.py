"""Downloads from Kaggle that wait and try again when Kaggle asks us to slow down.

Kaggle answers "429 Too Many Requests" when a notebook makes many requests in a short time
(for example, downloading several model variations one after another). The download itself is
fine; it only needs to wait. ``with_retries`` waits a little longer each time and tries again,
and lets any other error through at once.
"""
import time


def with_retries(download, *args, tries=5, wait=30, **kwargs):
    """``download(*args, **kwargs)``, tried up to ``tries`` times when Kaggle answers 429.

    The waits grow: ``wait`` seconds, then twice that, and so on. Any other error, or a 429 on
    the last try, is raised as it is.

    Example: ``with_retries(kagglehub.model_download, 'owner/model/pyTorch/exp-002')``
    """
    for attempt in range(1, tries + 1):
        try:
            return download(*args, **kwargs)
        except Exception as e:
            text = str(e)
            if attempt == tries or not ("429" in text or "Too Many Requests" in text):
                raise
            pause = wait * attempt
            print(f"Kaggle asked us to slow down (429): waiting {pause} s, then trying again "
                  f"(try {attempt + 1} of {tries})")
            time.sleep(pause)
