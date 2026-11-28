#!/usr/bin/env python3
"""Higher-detail original PBR maps for DustRev arenas and weapons."""

from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
TEX = ROOT / "assets" / "textures"


def save(path: Path, rgb: np.ndarray) -> None:
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB").save(path, optimize=True)


def fbm(h: int, w: int, octaves: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    amp = 1.0
    total = 0.0
    for i in range(octaves):
        fw = max(2, w // (2 ** (i + 2)))
        fh = max(2, h // (2 ** (i + 2)))
        noise = rng.random((fh, fw), dtype=np.float32)
        img = Image.fromarray((noise * 255).astype(np.uint8), "L").resize((w, h), Image.Resampling.BICUBIC)
        acc += np.asarray(img, dtype=np.float32) / 255.0 * amp
        total += amp
        amp *= 0.5
    return acc / total


def normals(height: np.ndarray, strength: float) -> np.ndarray:
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    nz = np.ones_like(height)
    length = np.sqrt(dx * dx + dy * dy + nz * nz)
    rgb = np.stack([(-dx / length) * 0.5 + 0.5, (-dy / length) * 0.5 + 0.5, (nz / length) * 0.5 + 0.5], -1)
    return rgb * 255.0


def rough(value: np.ndarray) -> np.ndarray:
    v = np.clip(value, 0, 1) * 255.0
    return np.stack([v, v, v], -1)


def concrete() -> None:
    n = 1024
    base = fbm(n, n, 6, 3)
    stain = fbm(n, n, 4, 21)
    cracks = np.clip((np.abs(fbm(n, n, 5, 9) - 0.5) - 0.42) * 8.0, 0, 1)
    yy, xx = np.mgrid[0:n, 0:n]
    seams = ((yy % 512) < 2) | ((xx % 512) < 2)
    shade = 0.58 + base * 0.16 - stain * 0.08 - cracks * 0.28
    shade = shade * np.where(seams, 0.9, 1.0)
    rgb = np.stack([shade * 186, shade * 178, shade * 164], -1)
    grit = np.random.default_rng(4).random((n, n))
    rgb[grit > 0.992] = (40, 38, 34)
    rgb[grit < 0.008] = (230, 224, 210)
    height = base * 0.4 + cracks * 0.8 + seams.astype(np.float32) * 0.3
    save(TEX / "concrete_albedo.png", rgb)
    save(TEX / "concrete_normal.png", normals(height, 3.2))
    save(TEX / "concrete_rough.png", rough(0.78 + stain * 0.15 + cracks * 0.1))


def metal() -> None:
    n = 1024
    brush = fbm(n, n, 5, 8)
    yy = np.linspace(0, 1, n, dtype=np.float32)[:, None]
    streaks = 0.5 + 0.5 * np.sin(yy * 420.0 + brush * 6.0)
    scratch = np.clip(1.0 - np.abs(fbm(n, n, 3, 15) - 0.5) * 18.0, 0, 1)
    shade = 0.62 + streaks * 0.18 + brush * 0.08 - scratch * 0.25
    rgb = np.stack([shade * 210, shade * 214, shade * 212], -1)
    save(TEX / "metal_albedo.png", rgb)
    save(TEX / "metal_normal.png", normals(streaks * 0.25 + scratch * 0.4, 2.4))
    save(TEX / "metal_rough.png", rough(0.28 + scratch * 0.35 + (1.0 - streaks) * 0.15))


def panels() -> None:
    n = 1024
    noise = fbm(n, n, 4, 6)
    yy, xx = np.mgrid[0:n, 0:n]
    gap = ((yy % 256) < 6) | ((xx % 256) < 6)
    rivet = ((yy % 256) > 18) & ((yy % 256) < 28) & ((xx % 256) > 18) & ((xx % 256) < 28)
    shade = 0.48 + noise * 0.08
    shade = np.where(gap, shade * 0.55, shade)
    shade = np.where(rivet, shade * 1.25, shade)
    rgb = np.stack([shade * 190, shade * 198, shade * 192], -1)
    height = gap.astype(np.float32) * 0.7 + rivet.astype(np.float32) * 0.45
    save(TEX / "panel_albedo.png", rgb)
    save(TEX / "panel_normal.png", normals(height, 4.0))
    save(TEX / "panel_rough.png", rough(np.where(gap, 0.7, 0.38)))


def paint() -> None:
    n = 1024
    noise = fbm(n, n, 5, 12)
    chip = fbm(n, n, 3, 30) > 0.78
    shade = 0.7 + noise * 0.12
    rgb = np.stack([shade * 220, shade * 214, shade * 200], -1)
    rgb[chip] = (92, 78, 64)
    save(TEX / "paint_albedo.png", rgb)
    save(TEX / "paint_normal.png", normals(noise * 0.2 + chip.astype(np.float32) * 0.6, 3.0))


def container() -> None:
    n = 1024
    x = np.linspace(0, 36 * np.pi, n, dtype=np.float32)
    ridge = (np.sin(x) * 0.5 + 0.5)[None, :].repeat(n, 0)
    dirt = fbm(n, n, 4, 40)
    rust = fbm(n, n, 3, 41) > 0.72
    yy, xx = np.mgrid[0:n, 0:n]
    seam = (yy % 340) < 5
    shade = 0.55 + ridge * 0.28 - dirt * 0.18
    shade = np.where(seam, shade * 0.6, shade)
    rgb = np.dstack([shade * 200, shade * 150, shade * 120])
    rgb[rust] = (120, 62, 36)
    save(TEX / "container_albedo.png", rgb)
    save(TEX / "container_normal.png", normals(ridge * 0.85 + seam.astype(np.float32) * 0.4, 5.0))
    save(TEX / "container_rough.png", rough(0.42 + dirt * 0.25 + rust.astype(np.float32) * 0.3))


def crate_tex() -> None:
    n = 512
    yy, xx = np.mgrid[0:n, 0:n]
    grain = 0.55 + 0.2 * np.sin(yy * 0.45 + fbm(n, n, 3, 7) * 4.0)
    plank = (xx % 96) < 4
    shade = np.where(plank, grain * 0.55, grain)
    rgb = np.stack([shade * 168, shade * 124, shade * 78], -1)
    save(TEX / "crate_albedo.png", rgb)
    save(TEX / "crate_normal.png", normals(grain * 0.3 + plank.astype(np.float32), 3.0))
    save(TEX / "crate_rough.png", rough(np.full((n, n), 0.72)))


def hazard() -> None:
    n = 256
    xx = np.indices((n, n))[1]
    stripe = ((xx // 32) % 2) == 0
    rgb = np.zeros((n, n, 3), dtype=np.float32)
    rgb[stripe] = (230, 180, 30)
    rgb[~stripe] = (28, 28, 30)
    save(TEX / "hazard_albedo.png", rgb)


def sky(name: str, top: tuple, horizon: tuple, ground: tuple, sun: tuple, seed: int) -> None:
    w, h = 2048, 1024
    yy = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]
    top_a = np.array(top, dtype=np.float32)
    hor_a = np.array(horizon, dtype=np.float32)
    gnd_a = np.array(ground, dtype=np.float32)
    t = np.repeat(np.clip((yy - 0.08) / 0.5, 0.0, 1.0) ** 0.65, w, axis=1)[..., None]
    col = top_a * (1.0 - t) + hor_a * t
    below = np.repeat(yy > 0.58, w, axis=1)[..., None]
    g = np.repeat(np.clip((yy - 0.58) / 0.42, 0.0, 1.0), w, axis=1)[..., None]
    ground_col = hor_a * (1.0 - g) + gnd_a * g
    col = np.where(below, ground_col, col)
    clouds = fbm(h, w, 5, seed)
    band = np.repeat(((yy > 0.22) & (yy < 0.52)).astype(np.float32), w, axis=1)
    col = col + ((clouds - 0.45) * 70.0 * band)[..., None]
    sun_x = 0.72
    sun_y = 0.5
    dx = (xx - sun_x) * 2.0
    dy = yy - sun_y
    disk = np.clip(1.0 - (dx * dx + dy * dy) / 0.004, 0.0, 1.0)
    glow = np.clip(1.0 - (dx * dx + dy * dy) / 0.08, 0.0, 1.0) ** 2
    col = col + disk[..., None] * np.array(sun, dtype=np.float32) + glow[..., None] * np.array(sun, dtype=np.float32) * 0.35
    save(TEX / f"sky_{name}.png", col)


def main() -> None:
    TEX.mkdir(parents=True, exist_ok=True)
    concrete()
    sky("dust", (70, 120, 175), (214, 156, 96), (92, 74, 58), (255, 214, 150), 90)
    sky("neon", (8, 22, 18), (18, 70, 48), (6, 14, 12), (140, 255, 190), 91)
    sky("menu", (10, 16, 16), (28, 48, 40), (8, 10, 10), (80, 180, 130), 92)
    print("textures upgraded")


if __name__ == "__main__":
    main()
