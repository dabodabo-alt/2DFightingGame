"""色番号と色の対応。ゲーム側（scripts/sprites.gd の _ramp）と同じ式。"""
import colorsys
FIXED = ["140c14", "6e1420", "b8a8a0", "f8f4ea", "ffdc64", "d89620"]   # 黒目, 口の中, 白目の影, 白目・歯, 金（明るい）, 金


def hexc(s):
    return tuple(int(s[i:i + 2], 16) / 255 for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def ramp(base, shade):
    """輪郭・濃い影・影・基本・明るい・ハイライト。影は青紫へ、光は黄色へ寄せる。"""
    cool, warm = (0.10, 0.04, 0.16), (1.0, 0.97, 0.84)
    return [mix(shade, cool, 0.80), mix(shade, cool, 0.42), mix(shade, base, 0.12), base, mix(base, warm, 0.26), mix(base, warm, 0.58)]


def palette(gi, gid, skin, skind, hair, band, belt):
    h = lambda c: mix(c, (0.10, 0.04, 0.16), 0.35)
    gi, gid, skin, skind, hair, band, belt = map(hexc, (gi, gid, skin, skind, hair, band, belt))
    out = []
    for a, b in ((gi, gid), (skin, skind), (hair, h(hair)), (band, h(band)), (belt, h(belt))):
        out += ramp(a, b)
    return [(0, 0, 0, 0)] + [tuple(int(round(v * 255)) for v in c) + (255,) for c in out + [hexc(s) for s in FIXED]]


BASE = {"ren": palette("3d6fe0", "2a4aa0", "f2bd94", "c98e6a", "2b1a14", "e83a3a", "1a1a24"),
        "tora": palette("437049", "2a4a33", "f8ba8a", "c98762", "343238", "36343a", "eba424"),
        "kintana": palette("2b2f45", "1b1d30", "5f86a6", "3d5a7c", "28344c", "eef2ee", "f27a4a")}
