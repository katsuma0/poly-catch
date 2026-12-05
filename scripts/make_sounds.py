#!/usr/bin/env python3
"""Synthesizes Poly Catch's little arcade sound effects into PolyCatch/Sounds.

Everything is generated from sine and noise, so there are no licensing
questions. Rerun after tweaking.
"""
import os
import wave
import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "PolyCatch", "Sounds")


def env(n, attack=0.005, release=0.08):
    t = np.arange(n) / RATE
    a = np.clip(t / attack, 0, 1)
    r = np.clip((n / RATE - t) / release, 0, 1)
    return a * r


def tone(freq, dur, kind="sine", vol=0.5, slide=0.0):
    n = int(RATE * dur)
    t = np.arange(n) / RATE
    f = freq * (1 + slide * t / dur)
    phase = 2 * np.pi * np.cumsum(f) / RATE
    if kind == "square":
        w = np.sign(np.sin(phase)) * 0.6
    elif kind == "tri":
        w = 2 / np.pi * np.arcsin(np.sin(phase))
    else:
        w = np.sin(phase)
    return w * env(n, release=min(0.08, dur / 2)) * vol


def noise(dur, vol=0.3, lowpass=0.2):
    n = int(RATE * dur)
    w = np.random.default_rng(1).standard_normal(n)
    out = np.zeros(n)
    acc = 0.0
    for i in range(n):
        acc += lowpass * (w[i] - acc)
        out[i] = acc
    return out / (np.abs(out).max() + 1e-9) * vol * env(n, release=dur * 0.8)


def seq(*parts):
    return np.concatenate(parts)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def save(name, data):
    data = np.clip(data, -1, 1)
    pcm = (data * 32000).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(pcm.tobytes())


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    save("pop", tone(520, 0.08, "sine", 0.6, slide=0.8))
    save("snip", mix(tone(900, 0.06, "square", 0.25, slide=-0.5), noise(0.05, 0.2, 0.5)))
    save("unsnip", tone(600, 0.09, "tri", 0.45, slide=0.7))
    save("shutter", mix(noise(0.12, 0.5, 0.35), tone(180, 0.05, "square", 0.2)))
    save("tick", tone(1400, 0.035, "tri", 0.35))
    save("coin", seq(tone(988, 0.06, "square", 0.25), tone(1319, 0.16, "square", 0.25)))
    save("whoosh", noise(0.35, 0.35, 0.06))
    save("stamp", mix(tone(110, 0.18, "sine", 0.8, slide=-0.4), noise(0.08, 0.4, 0.3)))
    notes = [523, 659, 784, 1047]
    save("levelup", seq(*[tone(f, 0.09, "square", 0.22) for f in notes], tone(1319, 0.3, "square", 0.22)))
    save("fanfare", seq(tone(392, 0.12, "tri", 0.4), tone(523, 0.12, "tri", 0.4),
                        mix(tone(659, 0.45, "tri", 0.35), tone(784, 0.45, "tri", 0.25))))
    print("wrote", sorted(os.listdir(OUT)))
