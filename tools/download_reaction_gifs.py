"""Download and optimize open-source Google Noto Animated Emoji GIFs into assets/gifs/.

All downloaded GIFs are resized to 96x96 with preserved transparency and frame
durations so they stay lightweight (~30-75 KB each) for offline Android + Web.
"""

from __future__ import annotations

import io
import os
import urllib.request
from pathlib import Path
from PIL import Image, ImageSequence

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "gifs"
OUT_DIR.mkdir(parents=True, exist_ok=True)

# (filename, unicode_codepoint, description)
GIFS = [
    # Laughing (3)
    ("laugh_tears.gif", "1f602", "Face with Tears of Joy"),
    ("laugh_rofl.gif", "1f923", "Rolling on the Floor Laughing"),
    ("laugh_grin.gif", "1f606", "Grinning Squinting Face"),
    # Frustrated (2)
    ("frustrated_steam.gif", "1f624", "Face with Steam From Nose"),
    ("frustrated_rage.gif", "1f92c", "Face with Symbols on Mouth"),
    # Crying (2)
    ("crying_loud.gif", "1f62d", "Loudly Crying Face"),
    ("crying_tear.gif", "1f622", "Crying Face"),
    # Game-appropriate reactions (5)
    ("shocked.gif", "1f631", "Face Screaming in Fear / Shocked"),
    ("fire.gif", "1f525", "Fire / On a Roll"),
    ("cool.gif", "1f60e", "Smiling Face with Sunglasses"),
    ("clap.gif", "1f44f", "Clapping Hands / Well Played"),
    ("party.gif", "1f389", "Party Popper / Victory"),
]

TARGET_SIZE = (96, 96)


def optimize_gif(raw_bytes: bytes, dest: Path) -> tuple[int, int]:
    with Image.open(io.BytesIO(raw_bytes)) as img:
        n_frames = getattr(img, "n_frames", 1)
        # Keep ~24-35 frames so animations are buttery-smooth yet lightweight
        step = max(1, n_frames // 30)
        frames = []
        durations = []
        for i in range(0, n_frames, step):
            img.seek(i)
            fr = img.convert("RGBA").resize(TARGET_SIZE, Image.Resampling.LANCZOS)
            alpha = fr.getchannel("A")
            rgb = fr.convert("RGB").quantize(colors=255, method=Image.Quantize.MEDIANCUT)
            mask = Image.eval(alpha, lambda a: 255 if a <= 100 else 0)
            rgb.paste(255, mask)
            frames.append(rgb)
            dur = img.info.get("duration", 40) * step
            durations.append(max(20, int(dur)))

        frames[0].save(
            dest,
            save_all=True,
            append_images=frames[1:],
            optimize=False,
            duration=durations,
            loop=0,
            transparency=255,
            disposal=2,
        )
    return dest.stat().st_size, len(frames)


def main() -> None:
    total = 0
    for filename, codepoint, desc in GIFS:
        url = f"https://fonts.gstatic.com/s/e/notoemoji/latest/{codepoint}/512.gif"
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=20) as resp:
            raw = resp.read()
        dest = OUT_DIR / filename
        size, count = optimize_gif(raw, dest)
        total += size
        print(f"OK  {filename:<22} {count:>2} frames  ({desc}) -> {size / 1024:.1f} KB")
    print(f"Total: {len(GIFS)} GIFs, {total / 1024:.1f} KB")


if __name__ == "__main__":
    main()
