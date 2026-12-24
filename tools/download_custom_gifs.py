"""Download and optimize the 9 user-selected Pixabay & Gifer GIFs into assets/gifs/."""

from __future__ import annotations

import io
import urllib.request
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "gifs"
OUT_DIR.mkdir(parents=True, exist_ok=True)

CUSTOM_GIFS = [
    (
        "custom_wizard.gif",
        "https://cdn.pixabay.com/animation/2026/03/03/12/18/12-18-34-510_256.gif",
        "Elder Wizard Meditation",
    ),
    (
        "custom_thumbs_up.gif",
        "https://cdn.pixabay.com/animation/2024/11/15/23/32/23-32-23-113_256.gif",
        "Funny Thumbs Up",
    ),
    (
        "custom_tiger_clap.gif",
        "https://cdn.pixabay.com/animation/2024/04/10/11/31/11-31-50-24_256.gif",
        "Clapping Tiger",
    ),
    (
        "custom_shaking_punk.gif",
        "https://cdn.pixabay.com/animation/2025/01/27/04/23/04-23-13-557_256.gif",
        "Shaking Punk",
    ),
    (
        "custom_egg_throw.gif",
        "https://cdn.pixabay.com/animation/2024/12/20/20/38/20-38-56-777_256.gif",
        "Throwing Egg",
    ),
    (
        "custom_gifer_il6.gif",
        "https://i.gifer.com/IL6.gif",
        "Gifer IL6",
    ),
    (
        "custom_gifer_7mor.gif",
        "https://i.gifer.com/7Mor.gif",
        "Gifer 7Mor",
    ),
    (
        "custom_gifer_snk.gif",
        "https://i.gifer.com/SNK.gif",
        "Gifer SNK",
    ),
    (
        "custom_gifer_7nuj.gif",
        "https://i.gifer.com/7Nuj.gif",
        "Gifer 7Nuj",
    ),
]

MAX_DIM = 120


def optimize_gif(raw_bytes: bytes, dest: Path) -> tuple[int, int]:
    with Image.open(io.BytesIO(raw_bytes)) as img:
        n_frames = getattr(img, "n_frames", 1)
        step = max(1, n_frames // 28)
        frames = []
        durations = []
        w, h = img.size
        scale = min(1.0, MAX_DIM / max(w, h))
        new_size = (max(1, int(round(w * scale))), max(1, int(round(h * scale))))

        has_transparency = "transparency" in img.info or img.mode == "RGBA"

        for i in range(0, n_frames, step):
            img.seek(i)
            fr = img.convert("RGBA").resize(new_size, Image.Resampling.LANCZOS)
            if has_transparency:
                alpha = fr.getchannel("A")
                rgb = fr.convert("RGB").quantize(colors=255, method=Image.Quantize.MEDIANCUT)
                mask = Image.eval(alpha, lambda a: 255 if a <= 100 else 0)
                rgb.paste(255, mask)
                frames.append(rgb)
            else:
                frames.append(
                    fr.convert("RGB").quantize(colors=256, method=Image.Quantize.MEDIANCUT)
                )
            dur = img.info.get("duration", 50) * step
            durations.append(max(25, int(dur)))

        save_kwargs = {
            "save_all": True,
            "append_images": frames[1:],
            "optimize": False,
            "duration": durations,
            "loop": 0,
            "disposal": 2,
        }
        if has_transparency:
            save_kwargs["transparency"] = 255
        frames[0].save(dest, **save_kwargs)
    return dest.stat().st_size, len(frames)


def main() -> None:
    total = 0
    for filename, url, desc in CUSTOM_GIFS:
        req = urllib.request.Request(
            url,
            headers={
                "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)",
                "Referer": "https://pixabay.com/",
            },
        )
        with urllib.request.urlopen(req, timeout=25) as resp:
            raw = resp.read()
        dest = OUT_DIR / filename
        size, count = optimize_gif(raw, dest)
        total += size
        print(f"OK  {filename:<24} {count:>2} frames  ({desc}) -> {size / 1024:.1f} KB")
    print(f"Total: {len(CUSTOM_GIFS)} custom GIFs, {total / 1024:.1f} KB")


if __name__ == "__main__":
    main()
