"""Volumetric clouds (clouds.c) for paint_skies.py and paint_cloud_cards.py. Needs gcc with OpenMP."""
import ctypes
import subprocess
import tempfile
from pathlib import Path

import numpy as np

SRC = Path(__file__).with_name("clouds.c")


class Layer(ctypes.Structure):
    _fields_ = [(n, ctypes.c_float) for n in (
        "base", "top", "cover", "size", "billow", "detail", "density", "clear", "anvil", "reach", "seed", "slope", "heaps")] + [
        ("heap", (ctypes.c_float * 4) * 8)]


def layer(base, top, cover, size, billow, detail=0.45, density=14, clear=6, anvil=0, reach=70, seed=0, slope=0, heaps=()):
    out = Layer(base, top, cover, size, billow, detail, density, clear, anvil, reach, seed, slope, len(heaps))
    for i, h in enumerate(heaps):
        out.heap[i] = (ctypes.c_float * 4)(*h)
    return out


class Roof(ctypes.Structure):
    _fields_ = [(n, ctypes.c_float) for n in ("seed", "size", "relief", "rag", "mass")]


_lib = None


def lib():
    global _lib
    if _lib is None:
        so = Path(tempfile.gettempdir()) / f"elysium-clouds-{SRC.stat().st_mtime_ns}.so"
        if not so.exists():
            subprocess.run(["gcc", "-O3", "-march=native", "-ffast-math", "-fopenmp", "-shared", "-fPIC", str(SRC), "-o", str(so), "-lm"], check=True)
        _lib = ctypes.CDLL(str(so))
    return _lib


def _ptr(a):
    return a.ctypes.data_as(ctypes.POINTER(ctypes.c_float))


def march(dirs, spec, origin=None, quality=1.0):
    """dirs (..., 3), or one direction with an origin per pixel (flat view) -> (..., 4): alpha, light, height, km"""
    curved = origin is None
    shape = (dirs if curved else origin).shape[:-1]
    d = np.ascontiguousarray(dirs, np.float32).reshape(-1, 3)
    o = np.zeros(3, np.float32) if curved else np.ascontiguousarray(origin, np.float32).reshape(-1, 3)
    n = int(np.prod(shape))
    out = np.zeros((n, 4), np.float32)
    lib().render(_ptr(o), _ptr(d), n, ctypes.byref(spec), int(curved), ctypes.c_float(quality), _ptr(out))
    return out.reshape(*shape, 4)


def ceiling(dirs, seed, size, relief, rag=0, mass=0):
    """A closed ceiling from below: dirs (..., 3) -> (..., 2): light 0..1, km"""
    d = np.ascontiguousarray(dirs, np.float32).reshape(-1, 3)
    out = np.zeros((len(d), 2), np.float32)
    lib().ceiling_(_ptr(d), len(d), ctypes.byref(Roof(seed, size, relief, rag, mass)), _ptr(out))
    return out.reshape(*dirs.shape[:-1], 2)
