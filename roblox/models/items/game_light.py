"""Makes the Color maps inside a finished FBX pack ready for the game's own light.

Purpose: the painted maps are judged in a bright studio light. In the game, shadows are deeper and bare metal only
mirrors a dim sky, so dark leather, wood and coal turn black. This lifts the dark tones and brightens the metal of
the embedded maps; meshes, names and the other maps stay byte for byte the same.
Dependencies: Blender's FBX add-on (parser and writer), Pillow, numpy. Public API: lift(color, metal, depth), command line.
Usage: python game_light.py <in.fbx> <out.fbx> [Name=depth ...]
depth 1 = the full lift, 0 = leave this model's map alone; unnamed models get 1.
"""
from __future__ import annotations

import io
import os
import sys

import numpy as np
from PIL import Image

SHADOW = 0.62  # exponent on the darkest tones; below 1 = lighter
FADE = (0.25, 0.65)  # brightness where the lift starts to let go, and where it is gone
CALM = 0.35  # colour the darkest tones give up as they rise, or brown leather turns red
METAL_GAIN = 1.24  # bare metal on top of that


def lift(color: np.ndarray, metal: np.ndarray, depth: float = 1.0) -> np.ndarray:
    """color: H x W x 3 uint8, metal: H x W uint8. Keeps hue and the order of light and dark."""
    rgb = color.astype(np.float32) / 255
    value = np.maximum(rgb.max(2), 1 / 255)
    let_go = np.clip((value - FADE[0]) / (FADE[1] - FADE[0]), 0, 1)
    power = 1 - depth * (1 - SHADOW) * (1 - let_go)
    gain = value ** (power - 1) * (1 + depth * (METAL_GAIN - 1) * (metal.astype(np.float32) / 255))
    gain = np.minimum(gain, 1 / value)
    bright = rgb * gain[..., None]
    grey = bright.mean(2, keepdims=True)
    bright = grey + (bright - grey) * (1 - depth * CALM * (1 - let_go))[..., None]
    return (np.clip(bright, 0, 1) * 255 + 0.5).astype(np.uint8)


def _add_on():
    import bpy
    sys.path.insert(0, os.path.join(bpy.utils.system_resource("SCRIPTS"), "addons_core"))
    from io_scene_fbx import encode_bin, parse_fbx
    return parse_fbx, encode_bin


def _child(elem, name: bytes):
    return next((c for c in elem.elems if c.id == name), None)


def relight(source: str, target: str, depths: dict[str, float]) -> list[str]:
    parse_fbx, encode_bin = _add_on()
    root, version = parse_fbx.parse(source)
    videos = {}
    for objects in (e for e in root.elems if e.id == b"Objects"):
        for video in (e for e in objects.elems if e.id == b"Video"):
            content = _child(video, b"Content")
            if content and content.props and content.props[0]:
                videos[video.props[1].split(b"\0")[0].decode()] = content
    done = []
    for name, content in videos.items():
        model, _, channel = name.rpartition("_")
        depth = depths.get(model, 1.0)
        if channel != "Color" or depth <= 0:
            continue
        color = np.asarray(Image.open(io.BytesIO(content.props[0])).convert("RGB"))
        shine = videos.get(f"{model}_Metalness")  # pack_built.py leaves an all-black one out; it may be smaller than the colour
        metal = np.asarray(Image.open(io.BytesIO(shine.props[0])).convert("L").resize(color.shape[1::-1], Image.BILINEAR)) if shine else np.zeros(color.shape[:2], np.uint8)
        out = io.BytesIO()
        Image.fromarray(lift(color, metal, depth)).save(out, "PNG")
        content.props[0] = out.getvalue()
        done.append(model)

    def rebuild(elem):
        new = encode_bin.FBXElem(elem.id)
        for value, kind in zip(elem.props, elem.props_type):
            _ADD[chr(kind)](new, value)
        new.elems = [rebuild(c) for c in elem.elems]
        return new

    with encode_bin.FBXElem.enable_multithreading_cm():
        tree = rebuild(root)  # arrays are packed in the background: write only once they are done
    encode_bin.write(target, tree, version)
    return done


_ADD = {
    "Z": lambda e, v: e.add_int8(v), "Y": lambda e, v: e.add_int16(v), "B": lambda e, v: e.add_bool(v), "C": lambda e, v: e.add_char(v),
    "I": lambda e, v: e.add_int32(v), "F": lambda e, v: e.add_float32(v), "D": lambda e, v: e.add_float64(v), "L": lambda e, v: e.add_int64(v),
    "R": lambda e, v: e.add_bytes(v), "S": lambda e, v: e.add_string(v), "f": lambda e, v: e.add_float32_array(v), "i": lambda e, v: e.add_int32_array(v),
    "d": lambda e, v: e.add_float64_array(v), "l": lambda e, v: e.add_int64_array(v), "b": lambda e, v: e.add_bool_array(v), "c": lambda e, v: e.add_byte_array(v),
}


if __name__ == "__main__":
    asked = {name: float(value) for name, value in (a.split("=") for a in sys.argv[3:])}
    print(sys.argv[2], "lifted:", " ".join(relight(sys.argv[1], sys.argv[2], asked)))
