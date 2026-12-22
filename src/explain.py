"""Grad-CAM heatmaps for the grading models: which parts of the photo drove the answer.

- ``grad_cam``: the Grad-CAM map of one model for a batch of photos (Selvaraju et al., 2017). It
  weights the last convolutional block's feature maps by how much each one pushes the chosen
  output up, keeps the positive part and scales each map to 0..1.
- ``combine``: the maps of several models (at their own input sizes) brought to one size,
  averaged with equal weight, and set to 0 outside the retina's circle. This is how the final
  model, ENS-03, gets one heatmap from its eight members.
- ``randomise_top``: a copy of a model whose last layers are reset to random weights, for the
  sanity check of Adebayo et al. (2018): if the maps hardly change, they show the photo, not
  what the model learned.
- ``heatmap_rgba``: a map as a transparent colour layer, as the model service returns it
  (``heatmap_png`` in ``7_apps/api_contract.md``): red where the heat is highest, yellow where it
  is lower, see-through where there is none.
- ``overlay``: a photo with its map drawn on top, for looking at examples.

The maps show where the model looked, not where the lesions are: the model was never told
where lesions are.
"""
import copy

import numpy as np
import torch
import torch.nn.functional as F

from src.preprocess import outside_circle
from src.training import normalise, scores_to_probs


def grad_cam(model, x, target=None, head="classes"):
    """Grad-CAM maps for a batch ``x`` of ``uint8`` photos (N, 3, H, W) already on the model's
    device. ``target``: the grade to explain for each photo (N integers), for ``head="classes"``.
    For ``head="number"`` the map explains the predicted number itself (higher = more severe).
    Returns a ``float32`` array (N, H, W) with values from 0 to 1 (all 0 if nothing pushes the
    output up)."""
    model.eval()
    layer = model.features[-1]
    store = {}
    hook = layer.register_forward_hook(lambda module, inputs, output: store.__setitem__("a", output))
    try:
        with torch.enable_grad():
            out = model(normalise(x)).float()
            if head == "classes":
                t = torch.as_tensor(np.array(target), device=out.device).long().view(-1, 1)
                score = out.gather(1, t).sum()
            else:
                score = out.squeeze(1).sum()
            a = store["a"]
            grads = torch.autograd.grad(score, a)[0]
    finally:
        hook.remove()
    weights = grads.mean(dim=(2, 3), keepdim=True)
    cam = F.relu((weights * a).sum(dim=1, keepdim=True))
    cam = F.interpolate(cam, size=x.shape[-2:], mode="bilinear", align_corners=False)[:, 0]
    top = cam.flatten(1).max(dim=1).values.view(-1, 1, 1)
    cam = torch.where(top > 0, cam / top.clamp_min(1e-30), torch.zeros_like(cam))
    return cam.detach().cpu().numpy().astype(np.float32)


def combine(maps, size=512, mask=True):
    """One map per photo from the maps of several models: each (N, h, w) array is resized to
    ``size`` x ``size``, they are averaged with equal weight, everything outside the retina's
    circle is set to 0 (as in the prepared photos; ``mask=False`` keeps it, to measure how much
    heat falls outside), and each map is scaled to 0..1."""
    resized = [F.interpolate(torch.as_tensor(m)[:, None], size=(size, size), mode="bilinear",
                             align_corners=False)[:, 0] for m in maps]
    cam = torch.stack(resized).mean(0).numpy()
    if mask:
        cam = cam * ~outside_circle(size, size)
    top = cam.reshape(len(cam), -1).max(1).reshape(-1, 1, 1)
    return np.where(top > 0, cam / np.maximum(top, 1e-12), 0).astype(np.float32)


def inside_share(cam):
    """Share of each map's total heat that lies inside the retina's circle. ``cam``: (N, S, S)
    maps at the prepared size S, from ``combine(..., mask=False)``."""
    inside = ~outside_circle(cam.shape[-1], cam.shape[-1])
    total = cam.reshape(len(cam), -1).sum(1)
    return np.where(total > 0, cam[:, inside].sum(1) / np.maximum(total, 1e-12), np.nan)


def randomise_top(model, seed=0):
    """A copy of ``model`` with its output layer and its last convolutional block (the layers
    Grad-CAM reads) reset to random weights; the earlier layers are kept. The reset block's
    batch-norm statistics are reset too (mean 0, variance 1), so its outputs keep a normal size."""
    torch.manual_seed(seed)
    m = copy.deepcopy(model)
    block = m.features[-1]
    for module in block.modules():
        if isinstance(module, torch.nn.Conv2d):
            torch.nn.init.kaiming_normal_(module.weight, mode="fan_out")
        elif isinstance(module, torch.nn.BatchNorm2d):
            module.reset_parameters()
    m.classifier[1].reset_parameters()
    return m


def heatmap_rgba(cam, max_alpha=200):
    """One (S, S) map as an RGBA ``uint8`` array: red to yellow as the heat falls, and
    transparent where there is none (alpha = ``max_alpha`` x heat)."""
    cam = np.clip(cam, 0, 1)
    rgba = np.zeros(cam.shape + (4,), np.uint8)
    rgba[..., 0] = 255
    rgba[..., 1] = (255 * (1 - cam)).astype(np.uint8)
    rgba[..., 3] = (max_alpha * cam).astype(np.uint8)
    return rgba


def overlay(photo, cam, max_alpha=200):
    """A ``uint8`` RGB photo (S, S, 3) with the heatmap of ``cam`` laid over it."""
    rgba = heatmap_rgba(cam, max_alpha).astype(np.float32)
    a = rgba[..., 3:] / 255
    return (photo.astype(np.float32) * (1 - a) + rgba[..., :3] * a).round().astype(np.uint8)


@torch.no_grad()
def probabilities(model, x, head="classes"):
    """The model's grade probabilities for a batch of ``uint8`` photos, without TTA, in 32-bit."""
    model.eval()
    out = model(normalise(x)).float()
    if head == "classes":
        return torch.softmax(out, dim=1).cpu().numpy()
    return scores_to_probs(out.squeeze(1).cpu().numpy())
