"""The beards' second pose, worn under a helmet with cheek plates: the sideburns lie against the head, the part below the jaw stays.

Purpose: Beard_Full, Beard_Twin and Beard_Plait stand 0.82 off the head at the jaw, further out than a cheek plate (0.71), and poked through it.
Dependencies: numpy; takes a race_shape.Part of race_parts.py (PR 57), which can list the result under COVERED like the hung tails.
Public API: tuck(part).
"""
from __future__ import annotations

import numpy as np

CHEEK = (0.60, 0.64, 2.6)  # half width, half depth and squareness of the ring the sideburns stay inside
LOW, HIGH = -0.52, -0.36  # heights in head space: free below the first, held in above the second
OPEN, SHUT = 26, 40  # degrees from the front: the face opening keeps its beard as it is


def smooth(a: float, b: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def tuck(part):
    a, b, n = CHEEK
    for channel, points in part.v.items():
        if not len(points):
            continue
        v = np.array(points, float)
        turn, r = np.abs(np.degrees(np.arctan2(v[:, 0], -v[:, 1]))), np.hypot(v[:, 0], v[:, 1])
        ring = (np.abs(v[:, 0] / r / a) ** n + np.abs(v[:, 1] / r / b) ** n) ** (-1 / n)
        v[:, :2] *= (1 + (np.minimum(ring / r, 1) - 1) * smooth(LOW, HIGH, v[:, 2]) * smooth(OPEN, SHUT, turn))[:, None]
        part.v[channel] = [tuple(q) for q in v]
    return part
