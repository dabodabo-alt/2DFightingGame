"""ドット絵シートを作る。使い方: python tools/sprites/build.py [ren tora pamuo] [--force]

  1. figure.py で全コマを描き、tools/sprites/sheets/<キャラ>.png と .json に保存
  2. pack.py と同じ処理で、ゲームが読む art/<キャラ>.dat を作る
PNG を手で直してあるとき（前回の出力と違うとき）は、--force がないと上書きしない。
"""
import hashlib
import json
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image

import figure
import pamuo
import pack
from frames import frame_list
from palette import BASE

SHEET_W = 1024


def render(a):
    char, fr = a
    if "spin" in fr:
        idx, (x0, y0) = figure.draw_spin(fr["draw"], getattr(figure, char.upper()), fr["spin"], phase=fr["phase"])
    else:
        idx, (x0, y0) = pamuo.draw(fr["draw"]) if char == "pamuo" else figure.draw_figure(fr["draw"], getattr(figure, char.upper()), face=fr["face"], hands=fr["hands"],
                                           yaw=fr["yaw"], wind=fr["wind"], phase=fr["phase"], heel=fr["heel"], out=fr["out"])
    ys, xs = np.nonzero(idx)
    a, b, c, d = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    return idx[c:d, a:b], (x0 + a / figure.S, y0 + c / figure.S)


def layout(sizes):
    """高さ順ではなく一覧の順のまま並べる（手で直すときに探しやすい）。"""
    pos, x, y, row = [], 1, 1, 0
    for w, h in sizes:
        if x + w + 1 > SHEET_W:
            x, y, row = 1, y + row + 2, 0
        pos.append((x, y))
        x += w + 2
        row = max(row, h)
    return pos, y + row + 1


def main():
    chars = [c for c in sys.argv[1:] if not c.startswith("-")] or ["ren", "tora", "pamuo"]
    pack.SHEETS.mkdir(exist_ok=True)
    with Pool(10) as pool:
        for c in chars:
            fl = pamuo.frame_list() if c == "pamuo" else frame_list(c)
            if c == "pamuo":
                pamuo.write_poses()
            png, js = pack.SHEETS / (c + ".png"), pack.SHEETS / (c + ".json")
            if png.exists() and js.exists() and "--force" not in sys.argv:
                if hashlib.sha1(np.array(Image.open(png).convert("RGBA")).tobytes()).hexdigest() != json.loads(js.read_text(encoding="utf-8"))["sha1"]:
                    print("%s は手で直してあるので上書きしません（上書きするなら --force）" % png)
                    continue
            res = pool.map(render, [(c, f) for f in fl], chunksize=4)
            pos, hh = layout([(i.shape[1], i.shape[0]) for i, _ in res])
            sheet = np.zeros((hh, SHEET_W), np.uint8)
            meta = []
            for f, (i, o), (x, y) in zip(fl, res, pos):
                sheet[y:y + i.shape[0], x:x + i.shape[1]] = i
                meta.append({"name": f["name"], "to": f["to"], "kind": f["kind"], "x": x, "y": y, "w": i.shape[1], "h": i.shape[0],
                             "ox": round(float(o[0]), 3), "oy": round(float(o[1]), 3), "joints": f["joints"]})
            rgba = np.array(BASE[c], np.uint8)[sheet]
            Image.fromarray(rgba).save(png, optimize=True)
            sha = hashlib.sha1(rgba.tobytes()).hexdigest()
            js.write_text('{"scale": %s, "sha1": "%s", "frames": [\n' % (figure.S, sha) + ",\n".join(json.dumps(m) for m in meta) + "\n]}\n", encoding="utf-8")
            print(c, len(meta), "frames", sheet.shape)
            pack.pack(c)


if __name__ == "__main__":
    main()
