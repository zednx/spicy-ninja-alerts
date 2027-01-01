"""Synthesises the addon's sounds into SpicyNinjaAlerts/Media/Sounds (Ogg Vorbis), plus quieter
copies (60%) in Sounds/quiet.

    python3 tools/sounds.py

Needs numpy and ffmpeg on the PATH. Every sound is made here from sine waves and noise, so they are
ours to share under the addon's licence.

  alarm    a ninja in your group, or inviting you: blade draw, two taiko hits and a gong
  spotted  a ninja nearby: blade draw and one low hit
  denied   NINJA DENIED: a stamp slam, a buzzer and a gong
  vanish   a puff of smoke (a ninja left by themselves, or a card is dismissed)
  sting    a short high blade ring (chat and LFG warnings)
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "SpicyNinjaAlerts", "Media", "Sounds")
rng = np.random.default_rng(11)


def t_of(seconds):
    return np.arange(int(SR * seconds)) / SR


def env(n, attack, decay):
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-t / decay)


def lowpass(x, cutoff):
    # one-pole, run twice
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    for _ in range(2):
        acc = 0.0
        for i in range(len(x)):
            acc = (1 - a) * x[i] + a * acc
            y[i] = acc
        x = y.copy()
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def place(buf, sound, at):
    i = int(at * SR)
    end = min(len(buf), i + len(sound))
    buf[i:end] += sound[: end - i]


def taiko(pitch=62, length=1.2, strength=1.0):
    t = t_of(length)
    f = pitch * (1 + 0.9 * np.exp(-t * 28))  # the skin's pitch drops right after the hit
    phase = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(phase) * env(len(t), 0.002, 0.30)
    body += 0.35 * np.sin(phase * 2.01) * env(len(t), 0.002, 0.12)
    slap = lowpass(rng.normal(0, 1, len(t)) * env(len(t), 0.0005, 0.018), 2400) * 1.6
    return (body + slap) * strength


def gong(base=98, length=3.2, strength=0.6):
    t = t_of(length)
    out = np.zeros_like(t)
    # inharmonic partials with slow beating, the upper ones blooming a little late
    for ratio, amp, decay, bloom in [(1.0, 1.0, 1.9, 0.01), (1.52, 0.55, 1.3, 0.05), (2.36, 0.42, 1.0, 0.12),
                                     (3.01, 0.30, 0.8, 0.18), (4.17, 0.20, 0.6, 0.22), (5.43, 0.12, 0.45, 0.25)]:
        beat = 1 + 0.08 * np.sin(2 * np.pi * (0.7 + ratio * 0.3) * t)
        out += amp * np.sin(2 * np.pi * base * ratio * t) * beat * env(len(t), bloom, decay)
    crash = highpass(rng.normal(0, 1, len(t)), 3000) * env(len(t), 0.001, 0.25) * 0.25
    return (out + crash) * strength


def blade(length=0.9, strength=0.5, rise=True):
    """A sword leaving its scabbard: a scrape rising in pitch, then a ring."""
    t = t_of(length)
    noise = rng.normal(0, 1, len(t))
    scrape_len = int(0.22 * SR)
    scrape = highpass(noise[:scrape_len], 1800)
    sweep = np.linspace(0.3, 1, scrape_len) if rise else np.ones(scrape_len)
    scrape *= sweep * np.hanning(scrape_len * 2)[:scrape_len] * 0.6
    ring = np.zeros_like(t)
    for f, a in [(2637, 1), (3951, 0.6), (5274, 0.35), (6840, 0.2)]:
        ring += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * (1 + 0.03 * np.sin(2 * np.pi * 7 * t))
    ring *= env(len(t), 0.004, 0.32) * 0.35
    out = np.zeros_like(t)
    out[:scrape_len] += scrape
    place(out, ring, 0.18)
    return out * strength


def whoosh(length=0.7, strength=0.6, up=False):
    t = t_of(length)
    noise = rng.normal(0, 1, len(t))
    # a band of noise whose centre sweeps (two lowpasses: a crude band-pass that moves in steps)
    out = np.zeros_like(t)
    steps = 14
    seg = len(t) // steps
    for s in range(steps):
        frac = s / steps
        cut = 400 + (3800 * frac if up else 3800 * (1 - frac))
        chunk = noise[s * seg:(s + 1) * seg + 200]
        band = lowpass(chunk, cut) - lowpass(chunk, cut * 0.35)
        place(out, band[:seg] * np.hanning(seg), s * seg / SR)
    shape = np.sin(np.linspace(0, np.pi, len(t))) ** 1.5
    return out * shape * strength * 3


def buzzer(length=0.55, strength=0.35, f=82):
    t = t_of(length)
    wave_ = np.sign(np.sin(2 * np.pi * f * t)) * 0.6 + np.sign(np.sin(2 * np.pi * f * 1.5 * t)) * 0.3
    wave_ = lowpass(wave_, 1400)
    shape = np.clip(t / 0.01, 0, 1) * np.clip((length - t) / 0.06, 0, 1)
    return wave_ * shape * strength


def stamp_slam(strength=1.0):
    t = t_of(0.5)
    thump = np.sin(2 * np.pi * 52 * (1 + 1.5 * np.exp(-t * 40)) * t) * env(len(t), 0.001, 0.12)
    crack = lowpass(rng.normal(0, 1, len(t)), 3500) * env(len(t), 0.0005, 0.03) * 1.4
    return (thump * 1.2 + crack) * strength


def reverb(x, amount=0.25):
    out = x.copy()
    for delay, gain in [(0.029, 0.5), (0.043, 0.42), (0.061, 0.35), (0.089, 0.28), (0.127, 0.2), (0.173, 0.14)]:
        d = int(delay * SR)
        out[d:] += x[:-d] * gain * amount * 2
    return out


def master(x, peak=0.79):
    x = reverb(x)
    x = np.tanh(x * 1.4) / np.tanh(1.4)  # a little saturation: louder, no clipping
    x *= peak / max(1e-6, np.max(np.abs(x)))
    fade = int(0.02 * SR)
    x[-fade:] *= np.linspace(1, 0, fade)
    return x


def write_ogg(x, name, quiet=False):
    folder = os.path.join(OUT, "quiet") if quiet else OUT
    os.makedirs(folder, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        path = tmp.name
    pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    stereo = np.stack([pcm, pcm], axis=1)
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(stereo.tobytes())
    out = os.path.join(folder, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", "5", out], check=True)
    os.unlink(path)
    print("wrote", os.path.relpath(out, ROOT))


def make(name, x):
    x = master(x)
    write_ogg(x, name)
    write_ogg(x * 0.6, name, quiet=True)


def alarm():
    buf = np.zeros(int(SR * 3.4))
    place(buf, blade(strength=0.55), 0.0)
    place(buf, taiko(58, strength=1.0), 0.42)
    place(buf, taiko(66, strength=0.85), 0.62)
    place(buf, gong(92, strength=0.55), 0.66)
    return buf


def spotted():
    buf = np.zeros(int(SR * 1.8))
    place(buf, blade(strength=0.6), 0.0)
    place(buf, taiko(54, length=1.3, strength=0.9), 0.40)
    return buf


def denied():
    buf = np.zeros(int(SR * 3.0))
    place(buf, whoosh(0.35, 0.4, up=False), 0.0)
    place(buf, stamp_slam(1.2), 0.30)
    place(buf, taiko(46, length=1.0, strength=0.8), 0.30)
    place(buf, buzzer(0.6, 0.32), 0.55)
    place(buf, gong(73, length=2.3, strength=0.45), 0.55)
    return buf


def vanish():
    buf = np.zeros(int(SR * 1.0))
    place(buf, whoosh(0.8, 0.7, up=True), 0.0)
    return buf


def sting():
    buf = np.zeros(int(SR * 0.9))
    place(buf, blade(0.85, 0.7, rise=False), 0.0)
    return buf


if __name__ == "__main__":
    make("alarm", alarm())
    make("spotted", spotted())
    make("denied", denied())
    make("vanish", vanish())
    make("sting", sting())
