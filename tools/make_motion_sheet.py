"""MOTION-1 (DEC-348) evidence sheet.

Puts the shots of tools/capture_skill_motion.gd into one labelled sheet.png, and compares the weapon
pose sheets of tools/capture_weapon_poses.gd rendered before (origin/master) and after BodyRoot, one
per job: each job gets grip_<job>.png (rows e and s of the new render: 6 walk frames, idle, 6 attack
moments) and a pixel diff against the old render.

    python tools/make_motion_sheet.py <shots dir> <old poses dir> <new poses dir>
"""
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

JOBS = ["warrior", "ninja", "lancer", "mechanist", "druid", "mage"]
JOB_NAMES = {"warrior": "劍士", "ninja": "忍者", "lancer": "槍騎兵", "mechanist": "機工", "druid": "德魯伊", "mage": "法師"}
ROWS = [
    ("躍擊 SK-WAR-03：lift 軌道 22px＋落地 squash／震動", [
        ("leap_1_leap_takeoff", "起跳 0.02s"), ("leap_2_leap_peak", "最高點 0.19s"),
        ("leap_3_leap_landing", "落地 0.39s"), ("leap_4_leap_after", "落地後 0.5s")]),
    ("雙重打擊 SK-NIN-01：兩段小步前衝 12px＋8px", [
        ("double_1_before", "施放前"), ("double_2_after_step1", "第一步後 0.055s"),
        ("double_3_between", "兩步之間 0.15s"), ("double_4_after_step2", "第二步後 0.215s")]),
    ("90px 衝刺撞牆／浮橋邊緣（紅線=起點，黃線=牆或橋邊）", [
        ("wall_1_before", "牆：衝刺前"), ("wall_2_after_90px_dash", "牆：停在牆前 2px"),
        ("bridge_1_before", "浮橋：衝刺前"), ("bridge_2_after_90px_dash", "浮橋：停在邊緣前")]),
]
CELL = 320
GRIP_DIRS = [2, 0]  # rows of capture_weapon_poses: s, se, e, ...; we take e (2) and s (0)
POSE_CELL = (64 * 3, 72 * 3)
GRIP_COLS = 13


def font(size):
    for name in ("msjh.ttc", "msjhbd.ttc", "mingliu.ttc", "arial.ttf"):
        try:
            return ImageFont.truetype(name, size)  # Pillow searches the system font folders
        except OSError:
            continue
    return ImageFont.load_default()


def grip_strip(sheet: Image.Image) -> Image.Image:
    w, h = POSE_CELL
    strip = Image.new("RGBA", (w * GRIP_COLS, h * len(GRIP_DIRS)))
    for i, row in enumerate(GRIP_DIRS):
        strip.paste(sheet.crop((0, row * h, w * GRIP_COLS, (row + 1) * h)), (0, i * h))
    return strip


def main(shots_dir: str, old_dir: str, new_dir: str) -> int:
    shots, old, new = Path(shots_dir), Path(old_dir), Path(new_dir)
    title, label = font(26), font(18)
    grip_w = 960
    grip_h = int(grip_w * POSE_CELL[1] * len(GRIP_DIRS) / (POSE_CELL[0] * GRIP_COLS))
    height = 60 + len(ROWS) * (CELL + 70) + 50 + 3 * (grip_h + 40)
    sheet = Image.new("RGB", (max(CELL * 4, grip_w * 2) + 40, height), (24, 26, 32))
    draw = ImageDraw.Draw(sheet)
    draw.text((20, 14), "MOTION-1 技能動作時間軸（DEC-348）", font=title, fill=(255, 255, 255))
    y = 60
    for heading, cells in ROWS:
        draw.text((20, y), heading, font=label, fill=(253, 224, 71))
        y += 30
        for i, (name, caption) in enumerate(cells):
            img = Image.open(shots / f"{name}.png").convert("RGB")
            sheet.paste(img, (20 + i * (CELL + 8), y))
            draw.text((26 + i * (CELL + 8), y + CELL - 26), caption, font=label, fill=(255, 255, 255), stroke_width=2, stroke_fill=(0, 0, 0))
        y += CELL + 40
    draw.text((20, y), "六職業握持比對：BodyRoot 前（origin/master）與後，e／s 兩方向：走路 6 格｜待機｜普攻 6 個時點", font=label, fill=(253, 224, 71))
    y += 34
    report = []
    for i, job in enumerate(JOBS):
        a = Image.open(old / f"weapon_poses_{job}_default_male.png").convert("RGBA")
        b = Image.open(new / f"weapon_poses_{job}_default_male.png").convert("RGBA")
        diff = ImageChops.difference(a, b).getbbox() if a.size == b.size else (0, 0) + a.size
        same = diff is None
        report.append(f"{job}: {'identical' if same else 'DIFFERENT ' + str(diff)} ({a.size[0]}x{a.size[1]} px)")
        strip = grip_strip(b)
        strip.save(shots / f"grip_{job}.png")
        x = 20 + (i % 2) * (grip_w + 10)
        yy = y + (i // 2) * (grip_h + 40)
        sheet.paste(strip.convert("RGB").resize((grip_w, grip_h), Image.NEAREST), (x, yy + 24))
        draw.text((x, yy), f"{JOB_NAMES[job]} {job}：{'與 master 逐像素相同' if same else '有差異'}", font=label,
                  fill=(134, 239, 172) if same else (248, 113, 113))
    sheet.save(shots / "sheet.png")
    (shots / "grip_pixel_diff.txt").write_text("\n".join(report) + "\n", encoding="utf-8")
    print("\n".join(report))
    print(f"sheet -> {shots / 'sheet.png'}")
    return 0 if all("identical" in r for r in report) else 1


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:4]))
