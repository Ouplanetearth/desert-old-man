#!/usr/bin/env python3
"""Generate 6 offline Vietnamese narration OGG files via edge-tts + ffmpeg."""
import json
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_PATH = os.path.join(ROOT, "assets", "data", "intro_cutscene.json")
OUT_DIR = os.path.join(ROOT, "assets", "audio", "narration")
VOICE = "vi-VN-NamMinhNeural"
RATE = "-8%"
PITCH = "-4Hz"

os.makedirs(OUT_DIR, exist_ok=True)


def generate_one(scene):
    sid = scene["id"]
    text = scene["subtitle"]
    dur = float(scene.get("duration", 10.0))
    mp3_path = os.path.join(OUT_DIR, f"{sid}.mp3")
    ogg_path = os.path.join(OUT_DIR, f"{sid}.ogg")

    if os.path.exists(ogg_path) and os.path.getsize(ogg_path) > 4096:
        print(f"SKIP {sid}.ogg (already exists, {os.path.getsize(ogg_path)} bytes)")
        return True

    ok = False
    for attempt in range(1, 4):
        try:
            subprocess.run(
                [
                    "edge-tts",
                    "--voice",
                    VOICE,
                    f"--rate={RATE}",
                    f"--pitch={PITCH}",
                    "--text",
                    text,
                    "--write-media",
                    mp3_path,
                ],
                check=True,
                timeout=60,
            )
            if os.path.exists(mp3_path) and os.path.getsize(mp3_path) > 1000:
                subprocess.run(
                    [
                        "ffmpeg",
                        "-y",
                        "-loglevel",
                        "error",
                        "-i",
                        mp3_path,
                        "-c:a",
                        "libvorbis",
                        "-q:a",
                        "4",
                        ogg_path,
                    ],
                    check=True,
                )
                os.remove(mp3_path)
                print(f"OK {sid}.ogg ({os.path.getsize(ogg_path)} bytes)")
                ok = True
                break
        except Exception as exc:
            print(f"WARN {sid} attempt {attempt}: {exc}", file=sys.stderr)
            time.sleep(2 * attempt)

    if not ok:
        print(f"FALLBACK silent timing OGG for {sid} ({dur}s)", file=sys.stderr)
        subprocess.run(
            [
                "ffmpeg",
                "-y",
                "-loglevel",
                "error",
                "-f",
                "lavfi",
                "-i",
                "anullsrc=channel_layout=mono:sample_rate=22050",
                "-t",
                str(dur),
                "-c:a",
                "libvorbis",
                "-q:a",
                "2",
                ogg_path,
            ],
            check=True,
        )
    return ok


def main():
    with open(DATA_PATH, "r", encoding="utf-8") as f:
        scenes = json.load(f)["scenes"]
    tts_ok = 0
    for sc in scenes:
        if generate_one(sc):
            tts_ok += 1
    print(f"Narration ready: {tts_ok}/{len(scenes)} real edge-tts voices.")


if __name__ == "__main__":
    main()
