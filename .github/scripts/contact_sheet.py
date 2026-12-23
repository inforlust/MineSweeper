"""UI テストで撮った画面を、見やすいように 1 枚の画像にまとめる。
使い方: contact_sheet.py <書き出した添付のフォルダ> <出力先フォルダ>"""
import json, pathlib, re, sys
from PIL import Image

src, out = map(pathlib.Path, sys.argv[1:3])
out.mkdir(parents=True, exist_ok=True)
shots = {}
for test in json.loads((src / "manifest.json").read_text()):
    for a in test["attachments"]:
        m = re.match(r"((?:modern|retro)-\d-[a-z]+)", a["suggestedHumanReadableName"])
        if m:
            shots[m[1]] = Image.open(src / a["exportedFileName"]).convert("RGB")
for name, image in shots.items():
    image.save(out / f"{name}.png")
themes = [[shots[k] for k in sorted(shots) if k.startswith(t)] for t in ("modern", "retro")]
w, h, gap = 375, 667, 12
sheet = Image.new("RGB", (max(map(len, themes)) * (w + gap) + gap, 2 * (h + gap) + gap), "white")
for y, row in enumerate(themes):
    for x, image in enumerate(row):
        image.thumbnail((w, h))
        sheet.paste(image, (gap + x * (w + gap), gap + y * (h + gap)))
sheet.save(out / "all.png")
print(f"{len(shots)} screens")
