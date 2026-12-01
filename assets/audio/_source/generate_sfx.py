"""Generates every VEILBREAK combat sound effect from scratch (no samples).

All sounds are synthesised with numpy from noise and sine partials, so the
audio is 100% original work of this project (see assets/audio/LICENSES.md).
Run:  python3 assets/audio/_source/generate_sfx.py
Output: assets/audio/<sfx_id>/<sfx_id>_01.wav and _02.wav (44.1 kHz, 16-bit mono).
"""
import os
import wave

import numpy as np

SAMPLE_RATE = 44100
OUTPUT_ROOT = os.path.join(os.path.dirname(__file__), "..")


def time_axis(duration):
    """Returns the sample time axis for a sound of the given duration."""
    return np.arange(int(SAMPLE_RATE * duration)) / SAMPLE_RATE


def envelope(t, attack, decay_rate):
    """Fast linear attack followed by an exponential decay."""
    return np.minimum(t / max(attack, 1e-5), 1.0) * np.exp(-decay_rate * t)


def band_pass_sweep(noise, start_hz, end_hz, resonance):
    """State-variable band-pass filter whose centre frequency glides over time."""
    count = len(noise)
    cutoff = np.geomspace(start_hz, end_hz, count)
    coefficient = 2.0 * np.sin(np.pi * cutoff / SAMPLE_RATE)
    low = band = 0.0
    out = np.zeros(count)
    for index in range(count):
        high = noise[index] - low - resonance * band
        band += coefficient[index] * high
        low += coefficient[index] * band
        out[index] = band
    return out


def whoosh(rng, duration, start_hz, peak_hz, end_hz, peak_at):
    """Air-cut whoosh: swept filtered noise with a bell-shaped loudness curve."""
    t = time_axis(duration)
    noise = rng.standard_normal(len(t))
    split = int(len(t) * peak_at)
    swept = np.concatenate([
        band_pass_sweep(noise[:split], start_hz, peak_hz, 0.35),
        band_pass_sweep(noise[split:], peak_hz, end_hz, 0.35),
    ])
    bell = np.exp(-((t - duration * peak_at) / (duration * 0.22)) ** 2)
    return swept * bell


def metal(rng, duration, base_hz, ratios, decay_rate, brightness):
    """Metallic ring built from inharmonic partials with slightly random tuning."""
    t = time_axis(duration)
    out = np.zeros(len(t))
    for order, ratio in enumerate(ratios):
        detune = 1.0 + rng.uniform(-0.01, 0.01)
        gain = brightness ** order
        partial_decay = decay_rate * (1.0 + 0.45 * order)
        out += gain * np.sin(2 * np.pi * base_hz * ratio * detune * t) * np.exp(-partial_decay * t)
    return out


def thump(duration, start_hz, end_hz, decay_rate):
    """Low body thump: a sine whose pitch drops quickly."""
    t = time_axis(duration)
    frequency = end_hz + (start_hz - end_hz) * np.exp(-28.0 * t)
    phase = 2 * np.pi * np.cumsum(frequency) / SAMPLE_RATE
    return np.sin(phase) * envelope(t, 0.002, decay_rate)


def click(rng, duration, decay_rate, start_hz, end_hz):
    """Short filtered-noise transient that gives an impact its edge."""
    t = time_axis(duration)
    noise = rng.standard_normal(len(t))
    return band_pass_sweep(noise, start_hz, end_hz, 0.6) * envelope(t, 0.001, decay_rate)


def mix(*layers):
    """Sums layers of different lengths, padding the shorter ones with silence."""
    length = max(len(layer) for layer in layers)
    out = np.zeros(length)
    for layer in layers:
        out[:len(layer)] += layer
    return out


def delayed(layer, seconds):
    """Prepends silence so a layer starts later inside a mix."""
    return np.concatenate([np.zeros(int(SAMPLE_RATE * seconds)), layer])


# Inharmonic partial sets (bar/plate-like ratios) used by the metal sounds.
BLADE = [1.0, 2.76, 5.4, 8.93, 13.34]
PLATE = [1.0, 1.59, 2.14, 2.92, 3.6, 4.3]


def build(sfx_id, variant, rng):
    """Returns the waveform for one sound id; variant 1 is pitched slightly higher."""
    shift = 1.0 if variant == 0 else 1.07
    if sfx_id == "sfx_swing_sword":
        return whoosh(rng, 0.30, 500 * shift, 2600 * shift, 900, 0.55)
    if sfx_id == "sfx_swing_heavy":
        return mix(whoosh(rng, 0.48, 180 * shift, 1100 * shift, 300, 0.6),
                   0.5 * whoosh(rng, 0.48, 90, 420 * shift, 120, 0.62))
    if sfx_id == "sfx_swing_dual":
        return mix(whoosh(rng, 0.18, 900 * shift, 3600 * shift, 1500, 0.5),
                   delayed(whoosh(rng, 0.18, 1000 * shift, 4000 * shift, 1700, 0.5), 0.11))
    if sfx_id == "sfx_weapon_light":
        return mix(0.7 * metal(rng, 0.22, 1900 * shift, BLADE, 26, 0.55),
                   0.6 * click(rng, 0.05, 90, 6000, 2500))
    if sfx_id == "sfx_weapon_heavy":
        return mix(0.8 * metal(rng, 0.42, 820 * shift, PLATE, 12, 0.7),
                   0.6 * click(rng, 0.08, 60, 4500, 1200),
                   0.5 * thump(0.2, 190, 70, 22))
    if sfx_id == "sfx_impact_light":
        return mix(0.9 * thump(0.16, 240 * shift, 95, 30),
                   0.5 * click(rng, 0.06, 70, 3200, 900))
    if sfx_id == "sfx_impact_heavy":
        return mix(1.0 * thump(0.34, 190 * shift, 52, 14),
                   0.6 * click(rng, 0.14, 32, 2400, 400),
                   0.25 * metal(rng, 0.3, 310 * shift, PLATE, 16, 0.6))
    if sfx_id == "sfx_impact_critical":
        return mix(1.0 * thump(0.5, 230 * shift, 40, 9),
                   0.6 * click(rng, 0.16, 28, 5200, 500),
                   0.45 * metal(rng, 0.5, 1480 * shift, BLADE, 9, 0.6),
                   0.3 * delayed(whoosh(rng, 0.3, 3000, 900, 200, 0.2), 0.04))
    if sfx_id == "sfx_weapon_block":
        return mix(0.8 * metal(rng, 0.26, 520 * shift, PLATE, 30, 0.5),
                   0.7 * click(rng, 0.07, 55, 2600, 700),
                   0.5 * thump(0.14, 150, 80, 32))
    if sfx_id == "sfx_parry":
        return mix(0.7 * metal(rng, 0.65, 2350 * shift, BLADE, 7, 0.75),
                   0.4 * metal(rng, 0.65, 3530 * shift, [1.0, 1.5, 2.01], 9, 0.7),
                   0.5 * click(rng, 0.04, 110, 9000, 4000))
    if sfx_id == "sfx_defeat":
        t = time_axis(1.2)
        rumble = band_pass_sweep(rng.standard_normal(len(t)), 700 * shift, 60, 0.5) * envelope(t, 0.01, 3.2)
        return mix(1.0 * thump(1.2, 150 * shift, 30, 3.6),
                   0.55 * rumble,
                   0.25 * metal(rng, 1.0, 196 * shift, PLATE, 4.5, 0.6))
    raise ValueError("Unknown sound id: " + sfx_id)


SFX_IDS = [
    "sfx_weapon_light", "sfx_weapon_heavy", "sfx_impact_light", "sfx_impact_heavy",
    "sfx_impact_critical", "sfx_weapon_block", "sfx_parry", "sfx_defeat",
    "sfx_swing_sword", "sfx_swing_heavy", "sfx_swing_dual",
]


def write_wav(path, samples):
    """Normalises to -1.5 dBFS, adds short fades against clicks and writes a 16-bit WAV."""
    fade = int(SAMPLE_RATE * 0.004)
    samples = samples.copy()
    samples[:fade] *= np.linspace(0, 1, fade)
    samples[-fade:] *= np.linspace(1, 0, fade)
    samples = samples / np.max(np.abs(samples)) * 0.84
    data = (samples * 32767).astype("<i2")
    with wave.open(path, "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(SAMPLE_RATE)
        handle.writeframes(data.tobytes())


def main():
    """Writes two deterministic variants of every sound id."""
    for number, sfx_id in enumerate(SFX_IDS):
        folder = os.path.join(OUTPUT_ROOT, sfx_id)
        os.makedirs(folder, exist_ok=True)
        for variant in range(2):
            rng = np.random.default_rng(4000 + number * 10 + variant)
            write_wav(os.path.join(folder, "%s_%02d.wav" % (sfx_id, variant + 1)), build(sfx_id, variant, rng))


if __name__ == "__main__":
    main()
