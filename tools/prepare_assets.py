"""
Prepare and optimize curated assets for Thulla Master.
Preserves all original files in extracted/, analysis/, and device_capture/.
Outputs to assets/cards/, assets/tables/, assets/avatars/, assets/vfx/, assets/audio/.
"""
import hashlib
import os
import shutil
import subprocess
from PIL import Image, ImageStat

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")

CARDS_DST = os.path.join(ASSETS, "cards")
TABLES_DST = os.path.join(ASSETS, "tables")
AVATARS_DST = os.path.join(ASSETS, "avatars")
VFX_DST = os.path.join(ASSETS, "vfx")
AUDIO_DST = os.path.join(ASSETS, "audio")

for d in (CARDS_DST, TABLES_DST, AVATARS_DST, VFX_DST, AUDIO_DST):
    os.makedirs(d, exist_ok=True)


def colorfulness(path):
    with Image.open(path) as img:
        rgb = img.convert("RGB").resize((64, 96))
        r, g, b = rgb.split()
        rg = ImageStat.Stat(Image.merge("RGB", (r, g, Image.new("L", rgb.size)))).stddev
        yb = ImageStat.Stat(Image.merge("RGB", (Image.new("L", rgb.size), g, b))).stddev
        return sum(rg) + sum(yb)


def prepare_cards():
    src = os.path.join(ROOT, "extracted", "remote_assets", "cards")
    count = 0
    for card in sorted(os.listdir(src)):
        folder = os.path.join(src, card)
        if not os.path.isdir(folder):
            continue
        scored = []
        for fn in os.listdir(folder):
            if not fn.lower().endswith(".png"):
                continue
            p = os.path.join(folder, fn)
            try:
                with Image.open(p) as im:
                    w, h = im.size
                if w == 210 and h == 280:
                    scored.append((colorfulness(p), fn))
            except Exception:
                pass
        if not scored:
            for fn in os.listdir(folder):
                if fn.lower().endswith(".png"):
                    scored.append((0, fn))
        scored.sort(reverse=True)
        best = os.path.join(folder, scored[0][1])
        dst = os.path.join(CARDS_DST, f"{card}.png")
        with Image.open(best) as im:
            im.save(dst, "PNG", optimize=True)
        count += 1

    # Card back
    back_src = os.path.join(ROOT, "analysis", "extracted", "images", "Sprite_card-back_41.png")
    with Image.open(back_src) as im:
        im.save(os.path.join(CARDS_DST, "card_back.png"), "PNG", optimize=True)
    print(f"[cards] Prepared {count} faces + card_back.png")


def prepare_tables():
    # Default backyard table from reference screenshots
    default_src = os.path.join(ROOT, "analysis", "extracted", "images", "Sprite_theme_39.png")
    with Image.open(default_src) as im:
        im.convert("RGB").resize((1280, 640), Image.Resampling.LANCZOS).save(
            os.path.join(TABLES_DST, "table_backyard.jpg"), "JPEG", quality=84, optimize=True
        )

    # Pick 3 distinct additional themes by md5 & size diversity
    img_dir = os.path.join(ROOT, "extracted", "remote_assets", "images")
    default_hash = hashlib.md5(open(default_src, "rb").read()).hexdigest()
    seen = {default_hash}
    candidates = []
    for f in sorted(os.listdir(img_dir)):
        if f.startswith("themes_assets_all_19_theme_") and f.endswith(".png"):
            p = os.path.join(img_dir, f)
            h = hashlib.md5(open(p, "rb").read()).hexdigest()
            if h in seen:
                continue
            seen.add(h)
            candidates.append(p)

    # Pick 3 evenly spaced themes
    picks = [candidates[0], candidates[len(candidates) // 3], candidates[2 * len(candidates) // 3]]
    for idx, src in enumerate(picks, start=1):
        with Image.open(src) as im:
            im.convert("RGB").resize((1280, 640), Image.Resampling.LANCZOS).save(
                os.path.join(TABLES_DST, f"table_alt_{idx}.jpg"), "JPEG", quality=84, optimize=True
            )
    print(f"[tables] Prepared 4 optimized table themes (1280x640 JPEG)")


def prepare_avatars():
    img_dir = os.path.join(ROOT, "extracted", "remote_assets", "images")
    seen = set()
    candidates = []
    for f in sorted(os.listdir(img_dir)):
        if f.startswith("avatars_assets_all_f_placeholder_") and f.endswith(".png"):
            p = os.path.join(img_dir, f)
            h = hashlib.md5(open(p, "rb").read()).hexdigest()
            if h in seen:
                continue
            try:
                with Image.open(p) as im:
                    w, ht = im.size
                if w >= 180 and ht >= 180:
                    seen.add(h)
                    candidates.append(p)
            except Exception:
                pass

    step = max(1, len(candidates) // 12)
    selected = candidates[::step][:12]
    for i, src in enumerate(selected, start=1):
        with Image.open(src) as im:
            rgba = im.convert("RGBA")
            rgba.thumbnail((192, 192), Image.Resampling.LANCZOS)
            canvas = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
            ox = (192 - rgba.width) // 2
            oy = (192 - rgba.height) // 2
            canvas.paste(rgba, (ox, oy), rgba)
            canvas.save(os.path.join(AVATARS_DST, f"avatar_{i:02d}.png"), "PNG", optimize=True)
    print(f"[avatars] Prepared {len(selected)} deduplicated avatars (192x192 PNG)")


def prepare_vfx():
    vfx_map = {
        "thulla_banner.png": (
            os.path.join(ROOT, "extracted", "remote_assets", "images", "thulla_assets_all_ed_thulla_2_-1468269195644553427.png"),
            (512, 150),
        ),
        "thulla_explosion.png": (
            os.path.join(ROOT, "extracted", "remote_assets", "images", "thulla_assets_all_ed_explosion_spike01_3534158425386977965.png"),
            (512, 512),
        ),
        "sunburst.png": (
            os.path.join(ROOT, "analysis", "extracted", "images", "Sprite_sunburst_354.png"),
            (512, 512),
        ),
        "bhabhi_ribbon.png": (
            os.path.join(ROOT, "analysis", "extracted", "images", "Sprite_Badge_Bhabhi_356.png"),
            (512, 266),
        ),
    }
    for name, (src, size) in vfx_map.items():
        with Image.open(src) as im:
            rgba = im.convert("RGBA").resize(size, Image.Resampling.LANCZOS)
            rgba.save(os.path.join(VFX_DST, name), "PNG", optimize=True)
    print(f"[vfx] Prepared {len(vfx_map)} VFX sprites")


def prepare_audio():
    audio_src = os.path.join(ROOT, "analysis", "extracted", "audio")
    mapping = {
        "bgm_lobby.mp3": ("Carefree(chosic.com).wav", ["-t", "60", "-b:a", "96k"]),
        "bgm_game.mp3": ("music_premium_private.wav", ["-t", "60", "-b:a", "96k"]),
        "thulla_1.mp3": ("thulla_voice_1.wav", ["-b:a", "128k"]),
        "thulla_2.mp3": ("thulla_voice_2.wav", ["-b:a", "128k"]),
        "thulla_3.mp3": ("thulla_voice_3.wav", ["-b:a", "128k"]),
        "thulla_f1.mp3": ("thulla_female_voice_1.wav", ["-b:a", "128k"]),
        "card_deal.mp3": ("Card_Game_Movement_Deal_Multiple_Fast.wav", ["-b:a", "128k"]),
        "card_play.mp3": ("zapsplat_leisure_playing_card_single_place_down_on_table_001_20464.wav", ["-b:a", "128k"]),
        "card_select.mp3": ("zapsplat_leisure_playing_card_single_movement_in_hand_003_20460_fast.wav", ["-b:a", "128k"]),
        "card_pickup.mp3": ("zapsplat_leisure_playing_card_pick_up_scrape_table_004_20453_fast.wav", ["-b:a", "128k"]),
        "card_shuffle.mp3": ("zapsplat_leisure_playing_cards_deck_flick_through_006_20490.wav", ["-b:a", "128k"]),
        "trick_clean.mp3": ("SFX_Movement_Swoosh_Fast_1.wav", ["-b:a", "128k"]),
        "btn_click.mp3": ("SFX_UI_Button_Click_Generic_1.wav", ["-b:a", "128k"]),
        "btn_close.mp3": ("SFX_UI_Button_Click_Close_2.wav", ["-b:a", "128k"]),
        "player_join.mp3": ("SFX_Pop_Mouth_Med_1.wav", ["-b:a", "128k"]),
        "player_leave.mp3": ("SFX_Pop_Mouth_Low_2.wav", ["-b:a", "128k"]),
        "turn_notify.mp3": ("SFX_UI_Success_Achievement_Pop_1.wav", ["-b:a", "128k"]),
        "win_fanfare.mp3": ("STGR_Success_Energetic_Happy.wav", ["-b:a", "128k"]),
        "confetti.mp3": ("SFX_Confetti_Explosion_Bright_1.wav", ["-b:a", "128k"]),
        "bhabhi_laugh.mp3": ("ochoochogift-winner-laugh-154997.wav", ["-b:a", "128k"]),
        "countdown_tick.mp3": ("SFX_UI_Countdown_End_1.wav", ["-b:a", "128k"]),
    }
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("ffmpeg not found in PATH")

    converted = 0
    for out_name, (src_name, extra_args) in mapping.items():
        src_path = os.path.join(audio_src, src_name)
        dst_path = os.path.join(AUDIO_DST, out_name)
        cmd = [ffmpeg, "-y", "-loglevel", "error", "-i", src_path] + extra_args + [dst_path]
        subprocess.run(cmd, check=True)
        converted += 1
    print(f"[audio] Converted {converted} audio tracks to optimized MP3")


if __name__ == "__main__":
    prepare_cards()
    prepare_tables()
    prepare_avatars()
    prepare_vfx()
    prepare_audio()
    total = sum(
        os.path.getsize(os.path.join(r, f))
        for r, _, fs in os.walk(ASSETS)
        for f in fs
    )
    print(f"[done] Total curated assets size: {total / (1024 * 1024):.2f} MB")
