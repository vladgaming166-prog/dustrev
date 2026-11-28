#!/usr/bin/env python3
"""Generate original DustRev textures and sound effects.

All images and audio written by this script are procedural and original.
Fonts are not generated here; see assets/fonts/OFL.txt.
"""

from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
TEX = ROOT / "assets" / "textures"
BRAND = ROOT / "assets" / "brand"
AUDIO = ROOT / "assets" / "audio"
RATE = 44100


def save_rgb(path: Path, rgb: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")
    img.save(path, optimize=True)


def save_rgba(path: Path, rgba: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img = Image.fromarray(np.clip(rgba, 0, 255).astype(np.uint8), "RGBA")
    img.save(path, optimize=True)


def fbm(shape: tuple[int, int], octaves: int = 5, seed: int = 1) -> np.ndarray:
    rng = np.random.default_rng(seed)
    h, w = shape
    acc = np.zeros((h, w), dtype=np.float32)
    amp = 1.0
    total = 0.0
    for i in range(octaves):
        fw = max(2, w // (2 ** (i + 2)))
        fh = max(2, h // (2 ** (i + 2)))
        noise = rng.random((fh, fw), dtype=np.float32)
        img = Image.fromarray((noise * 255).astype(np.uint8), "L").resize((w, h), Image.BICUBIC)
        acc += np.asarray(img, dtype=np.float32) / 255.0 * amp
        total += amp
        amp *= 0.5
    return acc / total


def normal_from_height(height: np.ndarray, strength: float = 2.5) -> np.ndarray:
    h = height.astype(np.float32)
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    nz = np.ones_like(h)
    length = np.sqrt(dx * dx + dy * dy + nz * nz)
    nx = -dx / length
    ny = -dy / length
    nz = nz / length
    rgb = np.stack([(nx * 0.5 + 0.5) * 255, (ny * 0.5 + 0.5) * 255, (nz * 0.5 + 0.5) * 255], axis=-1)
    return rgb


def rough_rgb(value: np.ndarray) -> np.ndarray:
    v = np.clip(value * 255.0, 0, 255)
    return np.stack([v, v, v], axis=-1)


def make_concrete() -> None:
    h = fbm((1024, 1024), 6, 3)
    crack = np.clip(1.0 - np.abs(fbm((1024, 1024), 4, 9) - 0.5) * 9.0, 0, 1)
    pits = fbm((1024, 1024), 3, 11)
    shade = 0.42 + h * 0.18 - crack * 0.22 - np.clip(pits - 0.72, 0, 1) * 0.25
    rgb = np.stack([shade * 215, shade * 214, shade * 208], axis=-1)
    specks = np.random.default_rng(4).random((1024, 1024))
    rgb[specks > 0.985] = (230, 230, 225)
    save_rgb(TEX / "concrete_albedo.png", rgb)
    height = h * 0.6 + crack * 0.5 + pits * 0.2
    save_rgb(TEX / "concrete_normal.png", normal_from_height(height, 3.2))
    save_rgb(TEX / "concrete_rough.png", rough_rgb(0.78 + crack * 0.15 - h * 0.08))


def make_metal() -> None:
    y, x = np.mgrid[0:1024, 0:1024]
    brush = 0.5 + 0.5 * np.sin(x * 0.85 + np.sin(y * 0.07) * 2.0)
    grain = fbm((1024, 1024), 4, 6)
    scratches = np.clip(1.0 - np.abs(np.sin(y * 0.31 + grain * 6.0)) * 18.0, 0, 1)
    shade = 0.55 + brush * 0.12 + grain * 0.08 - scratches * 0.35
    rgb = np.stack([shade * 188, shade * 196, shade * 194], axis=-1)
    save_rgb(TEX / "metal_albedo.png", rgb)
    height = brush * 0.25 + grain * 0.15 + scratches * 0.45
    save_rgb(TEX / "metal_normal.png", normal_from_height(height, 2.2))
    save_rgb(TEX / "metal_rough.png", rough_rgb(0.28 + scratches * 0.45 + grain * 0.1))


def make_panels() -> None:
    h, w = 1024, 1024
    y, x = np.mgrid[0:h, 0:w]
    cell = 128
    lx = x % cell
    ly = y % cell
    edge = np.minimum(np.minimum(lx, cell - 1 - lx), np.minimum(ly, cell - 1 - ly))
    bevel = np.clip(edge / 10.0, 0, 1)
    inner = (lx > 8) & (ly > 8) & (lx < cell - 8) & (ly < cell - 8)
    base = np.where(inner, 0.16, 0.07).astype(np.float32)
    base += bevel * 0.05
    noise = fbm((h, w), 3, 2) * 0.04
    shade = base + noise
    rgb = np.stack([shade * 230, shade * 236, shade * 232], axis=-1)
    # faint green seam light
    seam = (lx < 2) | (ly < 2)
    rgb[seam] = (40, 90, 60)
    save_rgb(TEX / "panel_albedo.png", rgb)
    height = bevel * 0.35 + inner.astype(np.float32) * 0.4
    save_rgb(TEX / "panel_normal.png", normal_from_height(height, 4.0))
    rough = np.where(inner, 0.55, 0.35).astype(np.float32)
    save_rgb(TEX / "panel_rough.png", rough_rgb(rough))


def make_paint() -> None:
    h = fbm((512, 512), 5, 15)
    scratches = np.clip(1.0 - np.abs(fbm((512, 512), 2, 19) - 0.5) * 14.0, 0, 1)
    shade = 0.62 + h * 0.12 - scratches * 0.45
    rgb = np.stack([shade * 210, shade * 214, shade * 208], axis=-1)
    save_rgb(TEX / "paint_albedo.png", rgb)
    save_rgb(TEX / "paint_normal.png", normal_from_height(h * 0.3 + scratches * 0.7, 2.4))


def make_stripe() -> None:
    h, w = 256, 256
    y, x = np.mgrid[0:h, 0:w]
    band = np.abs(((x + y) // 24) % 2)
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    rgb[band == 0] = (8, 10, 9)
    rgb[band == 1] = (70, 255, 130)
    save_rgb(TEX / "stripe_albedo.png", rgb)


def make_neon_floor() -> None:
    h, w = 1024, 1024
    y, x = np.mgrid[0:h, 0:w]
    cell = 256
    lx = np.minimum(x % cell, cell - (x % cell))
    ly = np.minimum(y % cell, cell - (y % cell))
    line = (lx < 3) | (ly < 3)
    base = 0.045 + fbm((h, w), 3, 21) * 0.03
    rgb = np.stack([base * 200, base * 210, base * 205], axis=-1)
    rgb[line] = (210, 255, 230)
    save_rgb(TEX / "neon_albedo.png", rgb)
    emission = np.zeros((h, w, 3), dtype=np.float32)
    emission[line] = (40, 255, 140)
    save_rgb(TEX / "neon_emission.png", emission)
    height = line.astype(np.float32) * 0.2 + 0.2
    save_rgb(TEX / "neon_normal.png", normal_from_height(height, 3.0))
    save_rgb(TEX / "neon_rough.png", rough_rgb(np.where(line, 0.18, 0.42).astype(np.float32)))


def make_decals() -> None:
    h = w = 128
    y, x = np.mgrid[0:h, 0:w]
    cy, cx = (h - 1) / 2, (w - 1) / 2
    d = np.sqrt((x - cx) ** 2 + (y - cy) ** 2) / (w * 0.5)
    alpha = np.clip(1.0 - d, 0, 1) ** 1.4
    ring = np.clip(1.0 - np.abs(d - 0.45) * 10.0, 0, 1)
    rgb = np.zeros((h, w, 4), dtype=np.float32)
    rgb[..., 0] = 12
    rgb[..., 1] = 12
    rgb[..., 2] = 12
    rgb[..., 3] = np.clip(alpha * 180 + ring * 40, 0, 255)
    save_rgba(TEX / "bullet_hole.png", rgb)

    glow = np.zeros((h, w, 4), dtype=np.float32)
    a = np.clip(1.0 - d, 0, 1) ** 2
    glow[..., 0] = 220
    glow[..., 1] = 255
    glow[..., 2] = 230
    glow[..., 3] = a * 255
    save_rgba(TEX / "glow.png", glow)

    grab = np.zeros((32, 32, 4), dtype=np.float32)
    gy, gx = np.mgrid[0:32, 0:32]
    gd = np.sqrt((gx - 15.5) ** 2 + (gy - 15.5) ** 2)
    mask = gd < 11
    grab[mask] = (80, 255, 150, 255)
    inner = gd < 5
    grab[inner] = (230, 255, 240, 255)
    save_rgba(BRAND / "grabber.png", grab)

    box = np.zeros((32, 32, 4), dtype=np.float32)
    box[2:30, 2:30] = (20, 24, 22, 255)
    box[2:30, 2:4] = (80, 255, 150, 255)
    box[2:30, 28:30] = (80, 255, 150, 255)
    box[2:4, 2:30] = (80, 255, 150, 255)
    box[28:30, 2:30] = (80, 255, 150, 255)
    save_rgba(BRAND / "check_off.png", box)
    on = box.copy()
    on[8:24, 8:12] = (80, 255, 150, 255)
    on[14:24, 12:24] = (80, 255, 150, 255)
    # simple check slash
    for i in range(8, 22):
        yy = 18 - (i - 8) // 2
        xx = i
        on[max(0, yy - 1) : yy + 2, max(0, xx - 1) : xx + 2] = (230, 255, 240, 255)
    save_rgba(BRAND / "check_on.png", on)


def make_icon() -> None:
    s = 256
    img = np.zeros((s, s, 4), dtype=np.float32)
    y, x = np.mgrid[0:s, 0:s]
    cx = cy = 128
    # rounded plate
    r = np.sqrt((x - cx) ** 2 + (y - cy) ** 2)
    plate = r < 108
    img[plate] = (8, 10, 11, 255)
    ring = (r > 96) & (r < 104)
    img[ring] = (50, 255, 130, 255)
    # sight ticks
    img[124:132, 36:78] = (235, 245, 240, 255)
    img[124:132, 178:220] = (235, 245, 240, 255)
    img[36:78, 124:132] = (235, 245, 240, 255)
    img[178:220, 124:132] = (50, 255, 130, 255)
    dot = r < 10
    img[dot] = (50, 255, 130, 255)
    # corner cuts
    cut = (x + y < 36) | (x + (s - y) < 36) | ((s - x) + y < 36) | ((s - x) + (s - y) < 36)
    img[cut] = (0, 0, 0, 0)
    save_rgba(BRAND / "icon.png", img)
    # also a non-alpha flattened copy is unnecessary; Godot accepts png


def env_adsr(n: int, a: float, d: float, s: float, r: float) -> np.ndarray:
    t = np.arange(n) / RATE
    out = np.ones(n, dtype=np.float32) * s
    a_n = int(a * RATE)
    d_n = int(d * RATE)
    r_n = int(r * RATE)
    if a_n > 0:
        out[:a_n] = np.linspace(0, 1, a_n, endpoint=False)
    if d_n > 0:
        out[a_n : a_n + d_n] = np.linspace(1, s, d_n, endpoint=False)
    if r_n > 0:
        out[-r_n:] *= np.linspace(1, 0, r_n)
    out *= np.clip(t[-1] - t, 0, None) * 0 + 1
    return out.astype(np.float32)


def mix_add(buffer: np.ndarray, clip: np.ndarray, at: int) -> None:
    end = min(len(buffer), at + len(clip))
    if end <= at:
        return
    buffer[at:end] += clip[: end - at]


def tone(freq: float, dur: float, vol: float = 0.2, kind: str = "sine", decay: float = 6.0) -> np.ndarray:
    n = max(1, int(RATE * dur))
    t = np.arange(n) / RATE
    if kind == "sine":
        wave_v = np.sin(2 * math.pi * freq * t)
    elif kind == "square":
        wave_v = np.sign(np.sin(2 * math.pi * freq * t))
    elif kind == "tri":
        wave_v = 2 * np.abs(2 * ((t * freq) % 1) - 1) - 1
    else:
        wave_v = np.sin(2 * math.pi * freq * t) + 0.35 * np.sin(2 * math.pi * freq * 2 * t)
    env = np.exp(-t * decay)
    return (wave_v * env * vol).astype(np.float32)


def noise(dur: float, vol: float = 0.2, decay: float = 18.0, seed: int = 1, color: float = 0.0) -> np.ndarray:
    n = max(1, int(RATE * dur))
    rng = np.random.default_rng(seed)
    white = rng.standard_normal(n).astype(np.float32)
    if color > 0:
        # simple one-pole lowpass
        out = np.zeros_like(white)
        acc = 0.0
        a = color
        for i, s in enumerate(white):
            acc += a * (s - acc)
            out[i] = acc
        white = out
    t = np.arange(n) / RATE
    return (white * np.exp(-t * decay) * vol).astype(np.float32)


def write_wav(path: Path, samples: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    clipped = np.clip(samples, -1, 1)
    pcm = (clipped * 32767.0).astype(np.int16)
    with wave.open(str(path), "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(RATE)
        wf.writeframes(pcm.tobytes())


def gun(kind: str) -> np.ndarray:
    specs = {
        "ar": (0.16, 190, 0.22, 28, 7),
        "smg": (0.09, 240, 0.16, 36, 11),
        "pistol": (0.18, 420, 0.2, 22, 5),
        "sniper": (0.42, 90, 0.34, 10, 2),
        "shotgun": (0.34, 110, 0.32, 14, 3),
    }
    dur, body, vol, ndecay, seed = specs[kind]
    n = int(RATE * dur)
    out = np.zeros(n, dtype=np.float32)
    mix_add(out, noise(dur, vol, ndecay, seed, 0.18 if kind != "sniper" else 0.08), 0)
    t = np.arange(n) / RATE
    freq = body * np.exp(-t * (8 if kind != "sniper" else 3))
    phase = 2 * math.pi * np.cumsum(freq) / RATE
    body_wave = np.sin(phase) * np.exp(-t * (6 if kind != "shotgun" else 4)) * vol
    out += body_wave
    crack = noise(0.03, vol * 0.9, 40, seed + 3, 0.0)
    # high tick
    tick = tone(1800 if kind != "sniper" else 2400, 0.04, vol * 0.25, "sine", 40)
    mix_add(out, tick, 0)
    mix_add(out, crack, 0)
    if kind == "sniper":
        mix_add(out, tone(70, 0.4, 0.4, "sine", 4), 0)
        mix_add(out, noise(0.25, 0.18, 8, 9, 0.05), int(0.02 * RATE))
    if kind == "shotgun":
        mix_add(out, noise(0.2, 0.28, 7, 4, 0.25), 0)
    return out * 0.9


def blend(*clips: np.ndarray) -> np.ndarray:
    length = max(len(clip) for clip in clips)
    out = np.zeros(length, dtype=np.float32)
    for clip in clips:
        out[: len(clip)] += clip
    return out


def make_guns() -> None:
    for name in ("ar", "smg", "pistol", "sniper", "shotgun"):
        write_wav(AUDIO / f"shot_{name}.wav", gun(name))
    write_wav(AUDIO / "dryfire.wav", blend(tone(180, 0.05, 0.12, "square", 30), noise(0.04, 0.05, 40, 2)))


def make_foley() -> None:
    write_wav(AUDIO / "reload_magout.wav", blend(noise(0.09, 0.22, 28, 5, 0.4), tone(320, 0.08, 0.08, "sine", 20)))
    write_wav(AUDIO / "reload_magin.wav", blend(noise(0.07, 0.25, 35, 6, 0.35), tone(520, 0.06, 0.1, "sine", 25)))
    write_wav(AUDIO / "reload_bolt.wav", blend(noise(0.08, 0.2, 30, 7, 0.2), tone(1400, 0.09, 0.12, "sine", 18)))
    write_wav(AUDIO / "reload_shell.wav", blend(noise(0.05, 0.16, 40, 8, 0.5), tone(900, 0.04, 0.08, "sine", 30)))
    write_wav(AUDIO / "casing.wav", blend(tone(2400, 0.05, 0.08, "sine", 35), noise(0.04, 0.05, 50, 12, 0.1)))
    write_wav(AUDIO / "headshot.wav", blend(tone(1680, 0.18, 0.22, "sine", 8), tone(2240, 0.14, 0.08, "sine", 10)))
    write_wav(
        AUDIO / "elimination.wav",
        blend(tone(220, 0.45, 0.18, "saw", 4), tone(277, 0.4, 0.1, "saw", 4), tone(330, 0.35, 0.08, "sine", 5)),
    )
    write_wav(AUDIO / "hit.wav", noise(0.06, 0.12, 30, 14, 0.3))
    write_wav(
        AUDIO / "explosion.wav",
        blend(noise(0.55, 0.4, 6, 21, 0.12), tone(55, 0.6, 0.35, "sine", 3), noise(0.08, 0.3, 20, 22, 0.0)) * 0.85,
    )
    for surf, freq, decay, ncol in (
        ("concrete", 90, 16, 0.35),
        ("metal", 180, 14, 0.15),
        ("glass", 640, 12, 0.05),
    ):
        write_wav(
            AUDIO / f"step_{surf}.wav",
            blend(tone(freq, 0.12, 0.16, "sine", decay), noise(0.08, 0.1, 22, 30 + int(freq), ncol)),
        )
        write_wav(
            AUDIO / f"impact_{surf}.wav",
            blend(noise(0.12, 0.22, 18, 40 + int(freq), ncol), tone(freq * 2, 0.1, 0.1, "sine", 20)),
        )
    write_wav(AUDIO / "ui_hover.wav", tone(880, 0.045, 0.08, "sine", 28))
    write_wav(AUDIO / "ui_click.wav", blend(tone(520, 0.07, 0.12, "sine", 22), tone(1040, 0.05, 0.06, "sine", 30)))
    write_wav(AUDIO / "ui_back.wav", tone(300, 0.08, 0.1, "sine", 16))


def note_freq(semi: int, root: float = 110.0) -> float:
    return root * (2 ** (semi / 12.0))


def render_music(kind: str) -> np.ndarray:
    bpm = 94 if kind == "menu" else 112
    bars = 4
    beats = bars * 4
    dur = beats * (60.0 / bpm)
    n = int(RATE * dur)
    out = np.zeros(n, dtype=np.float32)
    beat = 60.0 / bpm
    rng = random.Random(7 if kind == "menu" else 11)
    # drums
    for i in range(beats):
        at = int(i * beat * RATE)
        mix_add(out, tone(52, 0.12, 0.34, "sine", 10), at)
        if i % 4 in (1, 3) or (kind == "arena" and i % 4 == 3):
            mix_add(out, noise(0.12, 0.16, 14, 100 + i, 0.45), at)
        if kind == "arena" or i % 2 == 0:
            mix_add(out, noise(0.03, 0.05, 40, 200 + i, 0.05), at + int(beat * RATE * 0.5))
    # bass pulse
    progression = [0, 0, 3, 5] if kind == "menu" else [0, 5, 3, 0]
    for b in range(bars):
        root = note_freq(progression[b], 55.0)
        for step in range(4):
            at = int((b * 4 + step) * beat * RATE)
            mix_add(out, tone(root, beat * 0.9, 0.16 if kind == "menu" else 0.14, "saw", 3.5), at)
    # pad / motif
    motif = [0, 3, 7, 10, 12, 10, 7, 3] if kind == "menu" else [12, 10, 7, 15, 12, 3, 7, 10]
    step_time = beat / 2.0
    for i, semi in enumerate(motif * bars):
        at = int(i * step_time * RATE)
        if at >= n:
            break
        freq = note_freq(semi, 220.0 if kind == "menu" else 246.0)
        vol = 0.045 if kind == "menu" else 0.035
        mix_add(out, tone(freq, step_time * 1.4, vol, "sine", 2.2), at)
        if kind == "menu" and i % 4 == 0:
            mix_add(out, tone(freq * 2, beat * 1.5, 0.02, "sine", 1.5), at)
    # fade edges so the loop is seamless
    fade = int(0.02 * RATE)
    ramp = np.linspace(0, 1, fade, dtype=np.float32)
    out[:fade] *= ramp
    out[-fade:] *= ramp[::-1]
    peak = np.max(np.abs(out)) or 1.0
    return out / peak * 0.85


def make_music() -> None:
    write_wav(AUDIO / "music_menu.wav", render_music("menu"))
    write_wav(AUDIO / "music_arena.wav", render_music("arena"))


def main() -> None:
    random.seed(4)
    np.random.seed(4)
    make_concrete()
    make_metal()
    make_panels()
    make_paint()
    make_stripe()
    make_neon_floor()
    make_decals()
    make_icon()
    make_guns()
    make_foley()
    make_music()
    print("assets ready", TEX, AUDIO)


if __name__ == "__main__":
    main()
