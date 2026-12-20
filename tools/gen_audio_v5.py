#!/usr/bin/env python3
"""Procedural SFX & ambient music generator (Python stdlib + ffmpeg -> OGG Vorbis)."""
import math
import os
import random
import struct
import subprocess
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_DIR = os.path.join(ROOT, "assets", "audio", "sfx")
MUS_DIR = os.path.join(ROOT, "assets", "audio", "music")
os.makedirs(SFX_DIR, exist_ok=True)
os.makedirs(MUS_DIR, exist_ok=True)

SR = 22050
rng = random.Random(42)


def write_ogg(path, samples):
    wav_path = path.replace(".ogg", ".wav")
    with wave.open(wav_path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        frames = bytearray()
        for s in samples:
            v = max(-1.0, min(1.0, s))
            frames.extend(struct.pack("<h", int(v * 32767)))
        wf.writeframes(bytes(frames))
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path, "-c:a", "libvorbis", "-q:a", "3", path],
        check=True,
    )
    os.remove(wav_path)


def env_ad(t, dur, a=0.01):
    if t < a:
        return t / max(a, 1e-4)
    return max(0.0, 1.0 - (t - a) / max(dur - a, 1e-4))


def gen_noise_wind(dur, base_amp=0.18, mod_freq=0.18, lowpass=0.08):
    out = []
    y = 0.0
    for i in range(int(SR * dur)):
        t = i / SR
        w = rng.uniform(-1.0, 1.0)
        y += lowpass * (w - y)
        gust = 0.65 + 0.35 * math.sin(2 * math.pi * mod_freq * t) + 0.15 * math.sin(2 * math.pi * 0.43 * t)
        # Seamless loop fade near endpoints
        fade = 1.0
        if t < 0.3:
            fade = t / 0.3
        elif t > dur - 0.3:
            fade = (dur - t) / 0.3
        out.append(y * base_amp * gust * fade * 3.0)
    return out


def gen_desert_music(dur=12.0):
    """Subtle atmospheric desert wind + pentatonic oud pluck drone."""
    wind = gen_noise_wind(dur, base_amp=0.10, mod_freq=0.12, lowpass=0.05)
    notes = [146.83, 174.61, 196.0, 220.0, 261.63, 293.66, 220.0, 196.0]  # D minor desert pentatonic
    for idx, freq in enumerate(notes):
        start = idx * 1.45
        for i in range(int(SR * 1.6)):
            pos = int(start * SR) + i
            if pos >= len(wind):
                break
            t = i / SR
            pluck = math.sin(2 * math.pi * freq * t) + 0.35 * math.sin(4 * math.pi * freq * t)
            amp = 0.09 * math.exp(-t * 2.8)
            wind[pos] += pluck * amp
    # Low warm drone
    for i in range(len(wind)):
        t = i / SR
        wind[i] += 0.045 * math.sin(2 * math.pi * 73.42 * t)
    return wind


def gen_sword_swing(pitch=1.0):
    dur = 0.22
    out = []
    lp = 0.0
    for i in range(int(SR * dur)):
        t = i / SR
        cutoff = 0.05 + 0.35 * (t / dur)
        lp += cutoff * (rng.uniform(-1, 1) - lp)
        tone = math.sin(2 * math.pi * (420 - 260 * t / dur) * pitch * t) * 0.22
        out.append((lp * 0.85 + tone) * env_ad(t, dur, 0.015))
    return out


def gen_parry_clang():
    dur = 0.42
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        s = (
            math.sin(2 * math.pi * 1180 * t) * 0.45
            + math.sin(2 * math.pi * 2310 * t) * 0.30
            + math.sin(2 * math.pi * 3420 * t) * 0.20
            + rng.uniform(-0.3, 0.3) * math.exp(-t * 35)
        )
        out.append(s * math.exp(-t * 7.5))
    return out


def gen_gun_shot():
    dur = 0.28
    out = []
    lp = 0.0
    for i in range(int(SR * dur)):
        t = i / SR
        n = rng.uniform(-1, 1)
        lp += 0.25 * (n - lp)
        boom = math.sin(2 * math.pi * (140 * math.exp(-t * 14)) * t) * 0.7
        out.append((n * 0.65 + lp * 0.5 + boom) * math.exp(-t * 11.0))
    return out


def gen_dodge():
    dur = 0.20
    out = []
    lp = 0.0
    for i in range(int(SR * dur)):
        t = i / SR
        lp += 0.14 * (rng.uniform(-1, 1) - lp)
        out.append(lp * 0.9 * math.sin(math.pi * t / dur))
    return out


def gen_coin():
    dur = 0.32
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        f = 988.0 if t < 0.08 else 1318.5
        out.append((math.sin(2 * math.pi * f * t) + 0.3 * math.sin(4 * math.pi * f * t)) * 0.45 * math.exp(-t * 10.0))
    return out


def gen_door_creak():
    dur = 0.65
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        freq = 165 + 45 * math.sin(t * 7.0) + 25 * math.sin(t * 23.0)
        sq = 1.0 if math.sin(2 * math.pi * freq * t) > 0.2 else -0.6
        out.append(sq * 0.22 * math.sin(math.pi * t / dur) + rng.uniform(-0.08, 0.08) * math.sin(math.pi * t / dur))
    return out


def gen_thunder():
    dur = 1.8
    out = []
    lp = 0.0
    for i in range(int(SR * dur)):
        t = i / SR
        lp += 0.03 * (rng.uniform(-1, 1) - lp)
        sub = math.sin(2 * math.pi * (46 + 12 * math.sin(t * 6)) * t) * 0.35
        out.append((lp * 3.8 + sub) * env_ad(t, dur, 0.05))
    return out


def gen_boss_roar():
    dur = 1.0
    out = []
    lp = 0.0
    for i in range(int(SR * dur)):
        t = i / SR
        f = 95 - 32 * (t / dur) + 8 * math.sin(t * 28)
        saw = (2.0 * ((t * f) % 1.0) - 1.0) * 0.45
        lp += 0.10 * (rng.uniform(-1, 1) - lp)
        out.append((saw + lp * 1.4) * env_ad(t, dur, 0.08))
    return out


def gen_hit():
    dur = 0.12
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        f = 220 * math.exp(-t * 18)
        out.append((math.sin(2 * math.pi * f * t) * 0.65 + rng.uniform(-0.35, 0.35)) * math.exp(-t * 22))
    return out


def gen_ui_click():
    dur = 0.06
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        out.append(math.sin(2 * math.pi * 640 * t) * 0.32 * math.exp(-t * 45))
    return out


def gen_quest_chime():
    dur = 0.7
    out = []
    freqs = [523.25, 659.25, 783.99, 1046.5]
    for i in range(int(SR * dur)):
        t = i / SR
        s = 0.0
        for idx, f in enumerate(freqs):
            dt = t - idx * 0.09
            if dt > 0:
                s += math.sin(2 * math.pi * f * dt) * 0.25 * math.exp(-dt * 5.0)
        out.append(s)
    return out


def main():
    write_ogg(os.path.join(MUS_DIR, "wind_ambience.ogg"), gen_noise_wind(10.0, 0.16, 0.15, 0.05))
    write_ogg(os.path.join(MUS_DIR, "desert_theme.ogg"), gen_desert_music(11.6))
    write_ogg(os.path.join(SFX_DIR, "sword_1.ogg"), gen_sword_swing(1.0))
    write_ogg(os.path.join(SFX_DIR, "sword_2.ogg"), gen_sword_swing(1.18))
    write_ogg(os.path.join(SFX_DIR, "sword_3.ogg"), gen_sword_swing(0.78))
    write_ogg(os.path.join(SFX_DIR, "parry.ogg"), gen_parry_clang())
    write_ogg(os.path.join(SFX_DIR, "gun.ogg"), gen_gun_shot())
    write_ogg(os.path.join(SFX_DIR, "dodge.ogg"), gen_dodge())
    write_ogg(os.path.join(SFX_DIR, "coin.ogg"), gen_coin())
    write_ogg(os.path.join(SFX_DIR, "door_creak.ogg"), gen_door_creak())
    write_ogg(os.path.join(SFX_DIR, "thunder.ogg"), gen_thunder())
    write_ogg(os.path.join(SFX_DIR, "boss_roar.ogg"), gen_boss_roar())
    write_ogg(os.path.join(SFX_DIR, "hit.ogg"), gen_hit())
    write_ogg(os.path.join(SFX_DIR, "ui_click.ogg"), gen_ui_click())
    write_ogg(os.path.join(SFX_DIR, "quest_chime.ogg"), gen_quest_chime())
    print("Generated audio files OK")


if __name__ == "__main__":
    main()
