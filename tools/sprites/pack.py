"""シート（PNG + JSON）をゲーム用の art/<キャラ>.dat にまとめる。使い方: python tools/sprites/pack.py [ren tora kintana]

PNG を Pixelorama などで直したあとに実行する。色は palette.py の BASE の色だけを使う
（違う色は一番近い色に置き換え、何ドットあったか表示する）。
.dat の中身: 見出し JSON の長さ(4バイト) + 見出し JSON + 全コマの色番号を zlib で圧縮したもの
"""
import json
import struct
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image

from palette import BASE

ROOT = Path(__file__).resolve().parents[2]
SHEETS = Path(__file__).resolve().parent / "sheets"


def pack(c):
    im = np.array(Image.open(SHEETS / (c + ".png")).convert("RGBA")).astype(int)
    meta = json.loads((SHEETS / (c + ".json")).read_text(encoding="utf-8"))
    pal = np.array(BASE[c]).astype(int)
    solid = im[:, :, 3] >= 128
    cols, inv = np.unique(im[:, :, :3].reshape(-1, 3), axis=0, return_inverse=True)
    d = ((cols[:, None] - pal[None, 1:, :3]) ** 2).sum(2)
    idx = np.where(solid, (d.argmin(1) + 1)[inv].reshape(solid.shape), 0).astype(np.uint8)
    bad = int((solid & (d.min(1)[inv].reshape(solid.shape) > 0)).sum())
    if bad:
        print("%s: パレットにない色が %d ドットありました（近い色に置き換え）" % (c, bad))
    raw, frames = [], []
    for f in meta["frames"]:
        raw.append(idx[f["y"]:f["y"] + f["h"], f["x"]:f["x"] + f["w"]].tobytes())
        frames.append({"n": f["name"], "to": f["to"], "k": f["kind"], "w": f["w"], "h": f["h"], "ox": f["ox"], "oy": f["oy"],
                       "j": [v for p in f["joints"] for v in p]})
    raw = b"".join(raw)
    head = json.dumps({"scale": meta["scale"], "size": len(raw), "frames": frames}, separators=(",", ":")).encode()
    out = ROOT / "art" / (c + ".dat")
    out.parent.mkdir(exist_ok=True)
    out.write_bytes(struct.pack("<I", len(head)) + head + zlib.compress(raw, 9))
    print("%s: %d コマ, %d KB" % (out.name, len(frames), out.stat().st_size // 1024))


if __name__ == "__main__":
    for c in sys.argv[1:] or ["ren", "tora", "kintana"]:
        pack(c)
