"""
Generates crisp custom Thulla Master launcher icons for Android mipmap folders
and Web PWA icons using the real extracted Ace of Spades and TM card back assets.
"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AS_PATH = os.path.join(ROOT, "assets", "cards", "AS.png")
BACK_PATH = os.path.join(ROOT, "assets", "cards", "card_back.png")


def build_master_icon(size=512):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Glossy royal-blue rounded square background with gold border
    pad = int(size * 0.04)
    radius = int(size * 0.22)
    draw.rounded_rectangle(
        [pad, pad, size - pad, size - pad],
        radius=radius,
        fill=(19, 91, 181, 255),
        outline=(255, 213, 79, 255),
        width=max(4, size // 32),
    )

    # Subtle bright top highlight
    draw.rounded_rectangle(
        [pad + size // 18, pad + size // 18, size - pad - size // 18, size // 2],
        radius=radius // 2,
        fill=(41, 145, 240, 110),
    )

    # Load card back (tilted left) and Ace of Spades (tilted right)
    card_w = int(size * 0.44)
    card_h = int(card_w / 0.714)

    back = Image.open(BACK_PATH).convert("RGBA").resize((card_w, card_h), Image.Resampling.LANCZOS)
    back_rot = back.rotate(16, expand=True, resample=Image.Resampling.BICUBIC)

    ace = Image.open(AS_PATH).convert("RGBA").resize((card_w, card_h), Image.Resampling.LANCZOS)
    ace_rot = ace.rotate(-12, expand=True, resample=Image.Resampling.BICUBIC)

    bx = int(size * 0.14)
    by = int((size - back_rot.height) * 0.52)
    img.alpha_composite(back_rot, (bx, by))

    ax = int(size - ace_rot.width - size * 0.12)
    ay = int((size - ace_rot.height) * 0.48)
    img.alpha_composite(ace_rot, (ax, ay))

    return img


def main():
    master = build_master_icon(512)

    android_targets = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    res_dir = os.path.join(ROOT, "android", "app", "src", "main", "res")
    for folder, sz in android_targets.items():
        out = os.path.join(res_dir, folder, "ic_launcher.png")
        os.makedirs(os.path.dirname(out), exist_ok=True)
        master.resize((sz, sz), Image.Resampling.LANCZOS).save(out, "PNG", optimize=True)

    web_targets = {
        os.path.join(ROOT, "web", "favicon.png"): 64,
        os.path.join(ROOT, "web", "icons", "Icon-192.png"): 192,
        os.path.join(ROOT, "web", "icons", "Icon-512.png"): 512,
        os.path.join(ROOT, "web", "icons", "Icon-maskable-192.png"): 192,
        os.path.join(ROOT, "web", "icons", "Icon-maskable-512.png"): 512,
    }
    for out, sz in web_targets.items():
        os.makedirs(os.path.dirname(out), exist_ok=True)
        master.resize((sz, sz), Image.Resampling.LANCZOS).save(out, "PNG", optimize=True)

    print("[icons] Generated custom Thulla Master Android & Web icons!")


if __name__ == "__main__":
    main()
