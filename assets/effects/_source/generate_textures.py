"""Generates every VEILBREAK effect texture from scratch (no external art).

All textures are white-on-transparent so the game tints them at runtime
(cyan / amber / red energy, or the dark silhouette colours for ink).
Run:  python3 assets/effects/_source/generate_textures.py
"""
import os

import numpy as np
from PIL import Image

OUTPUT_ROOT = os.path.join(os.path.dirname(__file__), "..")


def grid(width, height):
    """Returns centred x/y coordinate grids in the -1..1 range."""
    ys, xs = np.mgrid[0:height, 0:width]
    return (xs + 0.5) / width * 2 - 1, (ys + 0.5) / height * 2 - 1


def save(folder, name, alpha):
    """Saves an alpha map as a white RGBA PNG inside the given asset folder."""
    alpha = np.clip(alpha, 0, 1)
    rgba = np.zeros(alpha.shape + (4,), dtype=np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = (alpha * 255).astype(np.uint8)
    target = os.path.join(OUTPUT_ROOT, folder)
    os.makedirs(target, exist_ok=True)
    Image.fromarray(rgba, "RGBA").save(os.path.join(target, name))


def spark():
    """Thin vertical streak: bright head at the bottom (+y), tapering tail at the top.

    Godot aligns a particle's +y axis with its velocity, so the head leads the motion.
    """
    y, x = grid(32, 8)
    y, x = y.T, x.T
    taper = np.clip((y + 1) / 2, 0, 1) ** 0.6
    return np.exp(-(x / (0.25 + 0.5 * taper)) ** 2 * 3) * taper * np.clip((1 - y) * 4, 0, 1)


def glow_dot():
    """Soft radial glow used for contact flashes and small particles."""
    x, y = grid(32, 32)
    r = np.sqrt(x * x + y * y)
    return np.clip(1 - r, 0, 1) ** 2


def slash_mark():
    """Crescent slash: the difference between two offset ellipses."""
    x, y = grid(128, 64)
    outer = (x / 0.98) ** 2 + ((y - 0.25) / 0.95) ** 2
    inner = (x / 0.90) ** 2 + ((y - 0.55) / 0.95) ** 2
    edge = np.clip((1 - outer) * 14, 0, 1) * np.clip((inner - 1) * 14, 0, 1)
    return edge * np.clip(1 - np.abs(x) ** 3, 0, 1)


def blob(size, lobes, depth, seed, softness):
    """Irregular ink blob: a circle whose radius wobbles with angle."""
    rng = np.random.default_rng(seed)
    x, y = grid(size, size)
    r = np.sqrt(x * x + y * y)
    angle = np.arctan2(y, x)
    radius = np.full_like(r, 0.62)
    for lobe in lobes:
        radius += depth * rng.uniform(0.4, 1.0) * np.sin(angle * lobe + rng.uniform(0, 6.28))
    return np.clip((radius - r) * softness, 0, 1)


def shard():
    """Angular fragment with hard edges (shattered silhouette piece)."""
    x, y = grid(24, 24)
    inside = (y < 0.8 - 1.5 * np.abs(x + 0.1)) & (y > -0.85 + 0.5 * x) & (x > -0.8)
    return inside.astype(float)


def ring():
    """Energy ring with a sharp outer edge and a softer inner falloff."""
    x, y = grid(256, 256)
    r = np.sqrt(x * x + y * y)
    outer = np.clip((0.96 - r) * 60, 0, 1)
    inner = np.clip((r - 0.80) / 0.14, 0, 1) ** 2
    return outer * inner


def smoke():
    """Soft uneven puff for dust and smoke."""
    return blob(64, [2, 3, 5], 0.08, 11, 2.2) ** 1.5 * 0.85


def burst():
    """Large spiky ink burst used by the defeat effect."""
    rng = np.random.default_rng(23)
    x, y = grid(256, 256)
    r = np.sqrt(x * x + y * y)
    angle = np.arctan2(y, x)
    radius = np.full_like(r, 0.42)
    for lobe in [5, 9, 14, 23]:
        radius += 0.11 * rng.uniform(0.5, 1.0) * np.abs(np.sin(angle * lobe / 2 + rng.uniform(0, 6.28))) ** 3
    return np.clip((radius - r) * 30, 0, 1)


def main():
    """Writes every texture into its asset folder."""
    save("weapon_sparks", "spark.png", spark())
    save("weapon_sparks", "glow_dot.png", glow_dot())
    save("weapon_sparks", "slash_mark.png", slash_mark())
    save("shadow_splash", "ink_splat.png", blob(64, [3, 5, 8, 13], 0.07, 7, 18))
    save("shadow_splash", "shadow_shard.png", shard())
    save("energy_ring", "energy_ring.png", ring())
    save("dust_ground", "smoke_puff.png", smoke())
    save("defeat_burst", "defeat_burst.png", burst())


if __name__ == "__main__":
    main()
