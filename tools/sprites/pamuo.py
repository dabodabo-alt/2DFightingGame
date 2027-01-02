"""PAMUO（ジンベエザメの獣人）のポーズと描き方。

ポーズはここが元。build.py を実行すると scripts/poses_pamuo.gd（ゲーム側のポーズ）も書き出す。
  pose(腰, 上体の前傾, 奥の手, 手前の手, 奥の足, 手前の足, ...)。ひじとひざの位置は長さから計算する。
  flip=1 は相手に背中を向けた姿勢（自分の前が +x として書き、最後に左右を反転する。尾が相手側へ伸びる）
  tail=(付け根の向き, 先の向き) 度。180 = 真後ろ、90 = 真下、270 = 真上
"""
import math

import numpy as np

import figure
import frames
from figure import BAND, BELT, GI, HAIR, MISC, NONE, SKIN, Canvas, Part, S, rot
from frames import knee

ROOT = frames.ROOT


def V(*p):
    return np.array(p, float)


def unit(d):
    ln = max(1e-3, math.hypot(*d))
    return d / ln, ln


# ------------------------------------------------------------------ ポーズ

L1, L2 = 11.5, 12.5                                # 上腕・前腕の長さ


def _elbow(sh, hand, up=False):
    """肩と手から、下に曲がる（up なら上に曲がる）ひじの位置。届かない手は腕の長さまで戻す"""
    d, ln = unit(hand - sh)
    ln = min(max(ln, 4.0), L1 + L2 - 0.1)
    hand = sh + d * ln
    a = math.acos(max(-1, min(1, (L1 * L1 + ln * ln - L2 * L2) / (2 * L1 * ln))))
    c = [sh + rot(d, a) * L1, sh + rot(d, -a) * L1]
    c.sort(key=lambda p: p[1])
    return (c[0] if up else c[1]), hand


def pose(hip, lean, hf, hn, ff, fn, head=None, tail=(158, 172), flip=0, face="normal", hands="fist", tilt=0.0, up=(0, 0), turn=0.0, heel=0.0):
    hip = V(*hip)
    r = math.radians(lean)
    u, f = V(math.sin(r), -math.cos(r)), V(math.cos(r), math.sin(r))
    chest = hip + u * 18.6
    h = math.radians(lean * 0.55 + 21 if head is None else head)
    hd = chest + V(math.sin(h), -math.cos(h)) * 10.4
    ef, hf = _elbow(chest + f * 5.2 - u * 2.4, V(*hf), up[0])
    en, hn = _elbow(chest - f * 6.2 - u * 2.8, V(*hn), up[1])
    kf, kn = V(*knee(hip, ff)), V(*knee(hip, fn))
    for k, q in ((kf, ff), (kn, fn)):              # 床にいる足のひざは、床より下へ行かない
        if q[1] > -4.5:
            k[1] = min(k[1], -5.0)
    J = [hip, chest, hd, ef, hf, en, hn, kf, V(*ff), kn, V(*fn)]
    return _finish(J, tail, flip, face, hands, tilt, turn, heel)


def _finish(J, tail, flip=0, face="normal", hands="fist", tilt=0.0, turn=0.0, heel=0.0):
    if turn:                                       # 腰を中心に、前へ turn 度まわす（宙返り）
        J = [J[0] + rot(p - J[0], math.radians(turn)) for p in J]
        tail = (tail[0] + turn, tail[1] + turn)
    if flip:
        J = [V(-p[0], p[1]) for p in J]
    return {"j": [(round(float(x), 1), round(float(y), 1)) for x, y in J], "tail": tail, "flip": flip, "face": face, "hands": hands, "tilt": tilt, "heel": heel}


def raw(name, tail, **kw):
    return _finish([V(*p) for p in frames.BASE[name]], tail, **kw)


_I = dict(ff=(15, 0), fn=(-17, 0), heel=0.4)
_C = dict(ff=(13, 0), fn=(-15, 0), heel=0.7)
POSES = {
    "idle": pose((-3, -31.5), 24, (24, -45), (8.5, -45.5), **_I),
    "crouch": pose((-4, -17.5), 30, (22, -32), (9, -30), tail=(165, 185), **_C),
    "jump_up": pose((0, -38), 12, (14, -58), (-6, -38), (5, -7), (-7, -5), tail=(125, 105)),
    "jump": pose((0, -36), 22, (19, -52), (2, -45), (9, -15), (-11, -14), tail=(165, 200)),
    "block": pose((-4, -31.5), 6, (13, -59), (13, -50), tail=(150, 165), **_I),
    "cblock": pose((-4, -17.5), 14, (17, -42), (16, -34), tail=(165, 185), **_C),
    "hurt": pose((-3, -33), -18, (5, -38), (-21, -36), (11, 0), (-13, 0), head=-28, tail=(140, 120), face="hurt"),
    "churt": pose((-4, -18), -8, (12, -24), (-18, -24), head=-20, tail=(165, 180), face="hurt", **_C),
    "air_hurt": raw("air_hurt", (60, 20), face="hurt"),
    "down": raw("down", (12, -6), face="hurt"),
    "roll": raw("roll", (120, 40)),
    "win": pose((0, -34.5), 4, (11, -74), (-11, -36), (10, 0), (-9, 0), head=16, tail=(170, 220), face="shout", tilt=-14, up=(1, 0)),
    "dash_f": pose((3, -27), 44, (24, -36), (0, -36), (20, 0), (-18, 0), tail=(178, 186), heel=1.0),
    "dash_b": pose((-3, -34), 2, (16, -48), (4, -46), (11, -10), (-13, -6), tail=(140, 130)),
    # 立ちパンチ: 弱 = 奥の手の突き、中 = 手前の手の突き、強 = 頭突き
    "lp1": pose((-3, -31.5), 22, (15, -47), (8, -45), **_I),
    "lp2": pose((0, -31.5), 27, (32, -53), (8, -45), **_I),
    "mp1": pose((-4, -31), 16, (20, -47), (-13, -41), **_I),
    "mp2": pose((5, -30), 36, (20, -35), (34, -49), (18, 0), (-17, 0), heel=0.6),
    "hp1": pose((-7, -31), -6, (11, -44), (-17, -36), (13, 0), (-16, 0), head=8),
    "hp2": pose((2, -29.5), 60, (4, -26), (-14, -40), (18, 0), (-20, 0), head=78, tail=(176, 190), face="shout", heel=0.7),
    # 立ちキック: 弱 = すねけり、中 = 横げり、強 = 尾びれの振り回し
    "lk1": pose((0, -33.5), 12, (18, -50), (5, -46), (11, -17), (-9, 0)),
    "lk2": pose((0, -33.5), -2, (15, -50), (-3, -43), (33, -20), (-8, 0), tail=(150, 150)),
    "hk1": pose((-1, -34), 4, (16, -51), (0, -44), (12, -25), (-7, 0), tail=(150, 150)),
    "mk2": pose((1, -34), -24, (7, -48), (-20, -40), (37, -40), (-6, 0), head=-6, tail=(135, 120)),
    "tail1": pose((-5, -30), 14, (14, -43), (8, -42), (11, 0), (-13, 0), tail=(140, 105), flip=1),
    "tail2": pose((-15, -30), 46, (16, -34), (2, -32), (3, 0), (-25, 0), tail=(188, 196), flip=1, face="shout"),
    # 中段（6+中P）: 大きく口を開けて、上からかみつく
    "ov1": pose((-3, -35.5), -14, (9, -64), (-15, -60), (14, 0), (-12, 0), head=-4, tail=(130, 110), face="shout", hands="open", up=(1, 1), tilt=-16),
    "ov2": pose((5, -29), 50, (33, -33), (24, -26), (19, 0), (-16, 0), head=76, tail=(182, 200), face="shout", hands="open", heel=0.6),
    "ov3": pose((3, -29), 46, (26, -28), (18, -26), (19, 0), (-15, 0), head=72, tail=(175, 190), hands="open", heel=0.6),
    # しゃがみ
    "clp2": pose((-2, -17.5), 32, (31, -34), (10, -29), tail=(165, 185), **_C),
    "cmp2": pose((4, -18), 42, (20, -20), (34, -31), (17, 0), (-12, 0), tail=(165, 185), heel=0.7),
    "chp2": pose((3, -33), 4, (17, -74), (-8, -34), (13, 0), (-8, 0), head=2, tail=(120, 105), face="shout", up=(0, 0), tilt=-24, heel=0.6),
    "clk2": pose((-3, -17), 12, (15, -37), (2, -30), (31, -5), (-13, 0), tail=(165, 185), heel=0.7),
    "chk1": pose((-4, -17), 20, (16, -35), (4, -30), (11, 0), (-15, 0), tail=(165, 185), heel=0.7),
    "cmk2": pose((3, -15), -26, (6, -34), (-20, -4), (38, -6), (-10, 0), tail=(168, 178), heel=0.7),
    "ctail1": pose((-4, -17), 34, (18, -22), (8, -22), (11, 0), (-14, 0), tail=(150, 120), flip=1),
    "ctail2": pose((-15, -15), 60, (18, -7), (2, -5), (0, 0), (-28, 0), tail=(165, 181), flip=1, face="shout"),
    # ジャンプ攻撃: 大P = 両手の振り下ろし、中K = 腹からのしかかる（めくり可）、大K = 尾びれの打ち下ろし（めくり不可）
    "jlp": pose((0, -36), 28, (29, -44), (4, -43), (9, -15), (-11, -14), tail=(165, 200)),
    "jmp": pose((1, -36), 38, (18, -36), (32, -44), (9, -16), (-12, -16), tail=(165, 200)),
    "jhp": pose((1, -36), 44, (34, -31), (28, -25), (8, -17), (-13, -18), tail=(185, 220), face="shout"),
    "jlk": pose((0, -35), 10, (16, -50), (-2, -44), (12, -25), (-10, -14), tail=(155, 180)),
    "jmk": pose((-6, -32), 78, (26, -42), (0, -50), (-30, -20), (-36, -30), head=88, tail=(192, 216), face="shout", hands="open", up=(1, 1)),
    "jtail1": pose((-2, -38), 26, (14, -46), (4, -44), (9, -19), (0, -17), tail=(130, 95), flip=1),
    "jtail2": pose((-11, -37), 48, (16, -40), (2, -36), (3, -13), (-10, -11), tail=(174, 152), flip=1, face="shout"),
    # 突進: ため → 泳ぐように低く進む → 突き。rstop は途中停止
    "rush1": pose((-9, -25.5), 36, (16, -32), (-20, -33), (9, 0), (-24, 0), tail=(185, 205), heel=0.6),
    "rush2": pose((-2, -25), 62, (-2, -24), (-20, -38), (17, 0), (-31, 0), head=76, tail=(180, 192), heel=1.0),
    "rush3": pose((3, -27), 46, (41, -42), (-8, -36), (21, 0), (-27, 0), tail=(176, 190), face="shout", heel=0.9),
    "rstop": pose((-5, -27), 2, (18, -45), (1, -43), (17, 0), (-16, 0), tail=(165, 200), heel=0.3),
    # すべり込み: 腹ばいで床を泳ぐ
    "slide1": pose((-5, -18), 48, (22, -16), (4, -18), (12, 0), (-20, 0), tail=(175, 190), heel=0.8),
    "slide2": pose((-5, -11.5), 79, (35, -8), (-2, -7), (-40, -11), (-41, -15), head=90, tail=(192, 222), face="shout"),
    # 飛び上がり頭突き
    "up2": pose((0, -33), 14, (9, -27), (-11, -30), (4, -6), (-7, -5), head=6, tail=(100, 78), face="shout", tilt=-62),
    # 尾びれ宙返り
    "flip1": pose((0, -31), 46, (20, -28), (10, -26), (11, -13), (0, -11), tail=(195, 230)),
    "flip2": pose((2, -32), 46, (20, -30), (10, -28), (12, -16), (2, -14), tail=(190, 200), turn=75),
    "flip3": pose((4, -33), 46, (20, -32), (10, -30), (12, -18), (2, -16), tail=(190, 190), turn=150),
    "flip4": pose((9, -32), 40, (22, -34), (12, -32), (14, -18), (3, -14), tail=(182, 172), turn=222, face="shout"),
    # 超必殺: 吸い込み → かみつき → 尾びれで打ち上げ / 突進の連続攻撃のしめ
    "gulp1": pose((-4, -29), 8, (21, -27), (-20, -44), (15, 0), (-17, 0), head=30, tail=(150, 130), face="wide", hands="open", heel=0.3),
    "gulp2": pose((6, -28), 48, (36, -52), (30, -18), (20, 0), (-18, 0), head=68, tail=(182, 200), face="shout", hands="open", heel=0.6, up=(1, 0)),
    "gtail": pose((-12, -29), 66, (14, -14), (0, -10), (4, 0), (-24, 0), tail=(200, 268), flip=1, face="shout"),
    "sfin": pose((9, -30), 52, (42, -56), (36, -22), (24, 0), (-18, 0), head=70, tail=(185, 205), face="wide", hands="open", heel=0.9, up=(1, 0)),
    # 共通の技（タイムストップ・リセットストライク・投げ）
    "fb1": pose((-5, -29), -4, (-2, -38), (-18, -36), (14, 0), (-16, 0), tail=(150, 140), heel=0.3),
    "fb2": pose((2, -30), 24, (33, -50), (28, -42), (17, 0), (-15, 0), face="shout", hands="open", heel=0.4),
    "sr1": pose((-7, -25), -6, (8, -38), (-19, -34), (13, 0), (-18, 0), tail=(170, 200), heel=0.5),
    "sr2": pose((7, -30), 32, (41, -49), (12, -38), (25, 0), (-15, 0), face="shout", hands="open", heel=0.7),
    "sr3": pose((4, -31), 24, (30, -47), (10, -42), (21, 0), (-14, 0), hands="open", heel=0.5),
    "grab1": pose((0, -31.5), 22, (23, -48), (18, -44), (14, 0), (-15, 0), hands="open", heel=0.4),
    "grab2": pose((3, -30.5), 34, (34, -46), (27, -42), (17, 0), (-15, 0), hands="open", heel=0.5, face="shout"),
    "grab_miss": pose((4, -29), 46, (34, -34), (27, -30), (18, 0), (-16, 0), hands="open", heel=0.6),
    "throw_hold": pose((-2, -31), 12, (14, -46), (8, -44), (12, 0), (-12, 0), tail=(184, 196), flip=1),
    "toss_f": pose((-5, -30), 56, (17, -28), (4, -26), (10, 0), (-16, 0), tail=(205, 250), flip=1, face="shout"),
    "toss_b": pose((4, -30), 40, (26, -36), (12, -32), (18, 0), (-13, 0), tail=(196, 226), face="shout", heel=0.5),
}
LOOPS = {"idle": 8, "crouch": 4, "win": 4}

# 中割り (元, 行き先, 位置)
TRANS = [(a, b, t) for a, b, ts in [
    ("idle", "lp1", (.5,)), ("lp1", "lp2", (.55,)), ("lp2", "lp1", (.5,)), ("idle", "mp1", (.55,)), ("mp1", "mp2", (.35, .7)), ("mp2", "mp1", (.5,)),
    ("idle", "hp1", (.55,)), ("hp1", "hp2", (.35, .7)), ("hp2", "hp1", (.5,)), ("idle", "lk1", (.55,)), ("lk1", "lk2", (.55,)), ("lk2", "lk1", (.5,)),
    ("idle", "hk1", (.55,)), ("hk1", "mk2", (.35, .7)), ("mk2", "hk1", (.5,)), ("lp1", "idle", (.5,)), ("mp1", "idle", (.5,)), ("hp1", "idle", (.5,)),
    ("lk1", "idle", (.5,)), ("hk1", "idle", (.5,)), ("tail1", "tail2", (.5,)), ("tail2", "tail1", (.5,)),
    ("idle", "ov1", (.35, .7)), ("ov1", "ov2", (.35, .7)), ("ov2", "ov3", (.5,)), ("ov3", "idle", (.35, .7)),
    ("crouch", "clp2", (.55,)), ("clp2", "crouch", (.5,)), ("crouch", "cmp2", (.55,)), ("cmp2", "crouch", (.5,)), ("crouch", "chp2", (.35, .7)),
    ("chp2", "crouch", (.5,)), ("crouch", "clk2", (.55,)), ("clk2", "crouch", (.5,)), ("chk1", "cmk2", (.55,)), ("cmk2", "chk1", (.5,)),
    ("ctail1", "ctail2", (.5,)), ("ctail2", "ctail1", (.5,)),
    ("jump", "jlp", (.55,)), ("jump", "jmp", (.55,)), ("jump", "jhp", (.5,)), ("jump", "jlk", (.55,)), ("jump", "jmk", (.35, .7)), ("jtail1", "jtail2", (.5,)),
    ("idle", "rush1", (.55,)), ("rush1", "rush2", (.5,)), ("rush2", "rush3", (.5,)), ("rush3", "idle", (.35, .7)), ("rush2", "rstop", (.5,)), ("rstop", "idle", (.5,)),
    ("idle", "slide1", (.5,)), ("slide1", "slide2", (.35, .7)), ("slide2", "crouch", (.35, .7)), ("crouch", "up2", (.5,)),
    ("idle", "gulp1", (.5,)), ("gulp1", "gulp2", (.5,)), ("rush2", "sfin", (.5,)), ("sfin", "idle", (.35, .7)), ("gtail", "crouch", (.5,)),
    ("idle", "fb1", (.55,)), ("fb1", "fb2", (.55,)), ("fb2", "idle", (.5,)), ("sr1", "sr2", (.55,)), ("sr2", "sr3", (.5,)), ("sr3", "idle", (.5,)),
    ("idle", "crouch", (.35, .7)), ("crouch", "idle", (.35, .7)), ("jump", "crouch", (.5,)), ("crouch", "jump_up", (.5,)), ("jump_up", "jump", (.35, .7)),
    ("idle", "hurt", (.6,)), ("hurt", "idle", (.4, .7)), ("crouch", "churt", (.6,)), ("churt", "crouch", (.5,)),
    ("idle", "block", (.6,)), ("block", "idle", (.5,)), ("crouch", "cblock", (.6,)), ("cblock", "crouch", (.5,)),
    ("idle", "dash_f", (.5,)), ("dash_f", "idle", (.4, .7)), ("idle", "dash_b", (.5,)), ("dash_b", "idle", (.4, .7)),
    ("hurt", "air_hurt", (.5,)), ("air_hurt", "down", (.35, .7)), ("down", "crouch", (.35, .7)), ("down", "roll", (.5,)),
    ("idle", "grab1", (.5,)), ("grab1", "grab2", (.55,)), ("grab2", "grab_miss", (.6,)), ("grab_miss", "idle", (.5,)), ("throw_hold", "toss_f", (.5,)),
    ("toss_b", "idle", (.5,)), ("idle", "win", (.35, .7)),
] for t in ts]


def write_poses():
    out = ["extends RefCounted", "## PAMUO's poses. Written by tools/sprites/build.py from tools/sprites/pamuo.py: edit that file, not this one.", "", "const RAW := {"]
    for k, p in POSES.items():
        out.append('\t"%s": [%s],' % (k, ", ".join("%g,%g" % q for q in p["j"])))
    (ROOT / "scripts/poses_pamuo.gd").write_bytes(("\n".join(out + ["}"]) + "\n").encode("utf-8"))


def frame_list():
    """frames.frame_list と同じ形の一覧。描くときに使う情報（尾・反転・表情など）は draw に入れる"""
    keep = dict(frames.RAW)
    frames.RAW.clear()
    frames.RAW.update({k: p["j"] for k, p in POSES.items()})
    out = []

    def add(name, to, kind, j, p, q=None, t=0.0, phase=0.0, **kw):
        q = q or p
        s = q if t >= 0.5 else p
        d = {k: s[k] for k in ("flip", "face", "hands")}
        for k in ("tilt", "heel"):
            d[k] = p[k] + (q[k] - p[k]) * t
        a, b = (p["tail"], q["tail"]) if p["flip"] == q["flip"] else (s["tail"], s["tail"])
        d["tail"] = tuple(x + (y - x) * t for x, y in zip(a, b))
        d.update({"phase": phase, "j": j}, **kw)
        out.append({"name": name, "to": to, "kind": kind, "joints": [[round(float(x), 2), round(float(y), 2)] for x, y in j], "draw": d})
    try:
        for n, c in LOOPS.items():
            for i in range(c):
                add("%s_%d" % (n, i), n, "loop", frames.breathe(n, i, c, 1.2 if n == "idle" else 0.8), POSES[n], phase=i * 2 * math.pi / c)
        for i in range(frames.WALK_N):
            add("walk_%d" % i, "walk", "loop", frames.walk(i), POSES["idle"], phase=i * 2 * math.pi / frames.WALK_N)
        cx, cy = frames.ROLL_CENTER
        for i in range(8):
            a = 2 * math.pi * i / 8
            j = [tuple(V(cx, cy) + rot(V(*p) - V(cx, cy), a)) for p in POSES["roll"]["j"]]
            t0, t1 = POSES["roll"]["tail"]
            add("roll_%d" % i, "roll", "roll", j, {**POSES["roll"], "tail": (t0 + i * 45, t1 + i * 45)})
        for k, p in POSES.items():
            if k not in LOOPS and k != "roll":
                add(k, k, "key", p["j"], p)
        for a, b, t in TRANS:
            j = frames.full_legs(frames.lerp(POSES[a]["j"], POSES[b]["j"], t))
            j = [(x, min(y, -5.0)) if i in (7, 9) else (x, y) for i, (x, y) in enumerate(j)]      # ひざが床に埋まらないように
            add("%s_to_%s_%d" % (a, b, round(t * 100)), b, "mid", j, POSES[a], POSES[b], t, phase=t * 3)
    finally:
        frames.RAW.clear()
        frames.RAW.update(keep)
    return out


# ------------------------------------------------------------------ 絵

def draw(d):
    """1コマ描く。戻り値: (色番号の配列, 左上のワールド座標)"""
    J = [V(-p[0] if d["flip"] else p[0], p[1]) for p in d["j"]]
    x0 = math.floor((min(p[0] for p in J) - 42) * S) / S
    y0 = math.floor((min(p[1] for p in J) - 40) * S) / S
    w = int((max(p[0] for p in J) + 42 - x0) * S)
    h = int((max(max(p[1] for p in J) + 10, 6) - y0) * S)
    cv = Canvas(x0, y0, w, h)
    hip, ch, hd = J[:3]
    u, L = unit(ch - hip)
    f = V(-u[1], u[0])

    def P(x, y, o=hip):
        return o + f * x + u * y
    sn, sf = P(-6.2, -2.8, ch), P(5.2, -2.4, ch)
    hands = {"fist": ("fist", "fist"), "open": ("open", "open")}[d["hands"]]
    tail(cv, P, L, d["tail"], d["phase"])
    leg(cv, P(2.4, -.5), J[7], J[8], -5, True, 0)
    arm(cv, sf, J[3], J[4], -5.5, hands[0], True)
    leg(cv, P(-2.2, -.5), J[9], J[10], 1.5, False, d["heel"])
    torso(cv, P, L, d["phase"])
    head(cv, hd, ch, u, d["face"], math.radians(d["tilt"]))
    arm(cv, sn, J[5], J[6], 9.5, hands[1], False)
    idx = cv.finish()
    if d["flip"]:
        idx = idx[:, ::-1]
        x0 = -(x0 + w / S)
    return idx, (x0, y0)


def spot(k, p, d=(1, 0), n=1.0, r=1.0):
    """白い大きな丸模様（モチーフのぬいぐるみの柄）。d の向きに n だけ細長い。陰影は体と同じにつく。"""
    d = unit(V(*d))[0]
    k.line(p - d * n, p + d * n, r, mat=BAND)


def tail(cv, P, L, ang, ph):
    q = lambda x, y: P(x, L * .62 + y)
    k = Part(cv, SKIN)                             # 背びれ: 先の丸いひれ
    k.poly([q(-5, 8.5), q(-10, 8.6), q(-15, 7.6), q(-17.6, 5.4), q(-17.6, 2.8), q(-15, 1.6), q(-11.5, .4), q(-5, -4)], -3, 2.8, 3)
    spot(k, q(-15.4, 4.9), q(0, 1) - q(0, 0), 1.0, 1.25); spot(k, q(-10, 4.0), q(1, 0) - q(0, 0), .8, 1.1)
    k.done(.4)
    k = Part(cv, SKIN)                             # 2枚目の小さい背びれ
    g = lambda x, y: P(x, L * .18 + y)
    k.poly([g(-4, 4.2), g(-8, 4.2), g(-11, 3.2), g(-11.8, 1.4), g(-10.4, .2), g(-7.5, -.4), g(-4, -2)], -3.4, 2.2, 2.4)
    spot(k, g(-9.8, 1.9), g(0, 1) - g(0, 0), .4, 1.0)
    k.done(.4)
    k = Part(cv, SKIN)                             # 尾: 腰の後ろから伸びて、先の丸い尾びれ
    p = [P(-3, 2.5)]
    for i in range(5):
        a = math.radians(ang[0] + (ang[1] - ang[0]) * (i / 4) + math.sin(ph - i * .5) * (2 + i * 1.5))
        p.append(p[-1] + V(math.cos(a), math.sin(a)) * 5.0)
    k.chain(p, [5.8, 5.2, 4.3, 3.5, 2.8, 2.4], -7, .9)
    d, _ = unit(p[-1] - p[-2])
    n = V(-d[1], d[0])
    if n[1] > 0 or (abs(n[1]) < .2 and n[0] > 0):
        n = -n
    T = lambda x, y: p[-1] + d * x + n * y
    k.limb(T(0, 0), T(5.6, 9.2), [(0, 3.4), (.5, 4.5), (1, 3.5)], -7, -7, .8)
    k.limb(T(0, 0), T(4.2, -6.6), [(0, 3.4), (.5, 4.0), (1, 3.1)], -7, -7, .8)
    for c, e, m, rr in ((p[1] + n * 2.0, d, 1.0, 1.2), (p[2] - n * 1.4, d, .6, 1.0), (p[3] + n * 1.0, d, .9, 1.1),
                        (T(.2, -.4), n, .5, .9), (T(5.4, 7.6), d + n, .9, 1.3), (T(3.6, -5.6), d - n, .6, 1.1)):
        spot(k, c, e, m, rr)
    k.off -= .2
    k.done(.45)


def leg(cv,hip,kn,ft,z,far,heel):
    ground=ft[1]>-4.5 and ft[1]>kn[1]
    d,ln=unit(ft-kn); ank=ft-d*(3.4 if ground else 1)
    ball=ft+V(5.6,0)
    if not ground: heel=0
    if heel: ank=ball+rot((-5.8,-3.2),heel)
    d,ln=unit(ank-kn); n=V(-d[1],d[0])
    k=Part(cv,SKIN)
    k.limb(hip,kn,[(0,5.4),(.4,5.0),(1,3.5)],z,z+1)
    k.limb(kn,ank,[(0,3.3),(.3,3.7),(.7,2.7),(1,2.5)],z+1,z,bow=.7)
    k.bump(kn-n*1,2.7,2.9,0,.8); k.fold(kn+d*3+n*1.5,kn+d*3-n*2.6,.5,.9)
    k.fold(kn+d*ln*.3+n*.2,kn+d*ln*.68+n*.6,.5,.8)
    ta=0 if ground else math.atan2(d[1],d[0])-math.radians(68)
    o=ft+(V(0,.4) if ground else d*1.2)
    F=(lambda x,y:ball+(rot((x-5.6,y),heel) if x<5.6 else V(x-5.6,y))+V(0,.4)) if heel else (lambda x,y:o+rot((x,y),ta))
    k.poly([F(-3,-.4),F(-2.9,-2.6),F(-1.6,-4.6),F(1.6,-4.7),F(4.6,-3.9),F(7.2,-3.3),F(8.5,-1.9),F(8.5,.3),F(-2.2,.4)],z,2.6,2.4)
    k.line(F(7,.1),F(7.1,-1.3),.3,tone=1); k.line(F(5.7,.1),F(5.8,-1),.3,tone=1)
    if True:
        spot(k,kn+d*ln*.22+n*1.3,d,.7,1.1); spot(k,kn+d*ln*.46-n*1.3,d,.4,.85)
        spot(k,F(2.8,-2.9),F(1,0)-F(0,0),.8,.85)
    if far:k.off-=.45
    k.done(.4,1.1)
    if True:   # 足首の布
        w=Part(cv,BELT)
        a=kn+d*ln*.58; c=kn+d*ln*.84
        w.limb(a,c,[(0,3.1),(1,2.7)],z+1.1,z+1.1)
        for t in (.3,.65): q=a+(c-a)*t; w.line(q+n*4,q-n*4+d*.6,.32,tone=2)
        if far:w.off-=.45
        w.done(.35)
    g=Part(cv,GI); td,tl=unit(kn-hip); tn=V(-td[1],td[0])   # ひざ上丈のゆったりしたパンツ
    hem=hip+td*tl*.84
    g.limb(hip,hem,[(0,5.6),(.4,5.9),(1,6.3)],z+1.6,z+2.2)
    T=lambda t,s:hip+td*tl*t+tn*s
    g.fold(T(.1,-4.6),T(.5,.6),.75,1.1); g.fold(T(.3,4.8),T(.66,-.6),.75,1.1); g.fold(T(.56,-5),T(.86,0),.7,1.1)
    g.cut((((cv.X-hem[0])*td[0]+(cv.Y-hem[1])*td[1])>1.2+.5*np.sin(((cv.X-hem[0])*tn[0]+(cv.Y-hem[1])*tn[1])*1.3)))
    g.line(T(.84,-7)+td*-.2,T(.84,7)+td*-.2,.62,mat=BELT)
    if far:g.off-=.45
    g.done(.5,1.15)

def arm(cv,sh,el,ha,z,kind,far):
    d1,l1=unit(el-sh); d2,l2=unit(ha-el); n1=V(-d1[1],d1[0]); n2=V(-d2[1],d2[0]); zf=z+2.5
    k=Part(cv,SKIN)
    k.limb(sh,el,[(0,3.8),(.45,3.3),(1,2.7)],z,z+1)
    k.limb(el,ha-d2*1.8,[(0,2.7),(.32,3.3),(.75,2.5),(1,2.1)],z+1,zf,bow=.3)
    k.bump(sh+d1*.4,3.9,3.5,0,1.1); k.fold(sh+d1*4+n1*3,sh+d1*4.6-n1*2.2,.5,1.1)
    k.fold(el+d2*1.2+n2*2.2,el+d2*l2*.55+n2*.2,.55,1)
    if True:
        for o,d,n,l,ms in ((sh,d1,n1,l1,((.06,-.9,.9,1.35),(.5,1.1,.5,1.0),(.78,-1.0,.4,.85))),(el,d2,n2,l2,((.24,.7,.7,1.05),))):
            for t,q,m,rr in ms: spot(k,o+d*l*t+n*q,d,m,rr)
    if far:k.off-=.25
    k.done(.4,1.1)
    if True:   # ひじのひれ
        g=Part(cv,SKIN); o=unit(d1-d2)[0]
        if abs(l1)+abs(l2)>12:
            g.poly([el+d1*-3.4+o*1,el+d1*-2+o*4.4,el+o*5.8-d1*.6,el+o*5.9+d2*1,el+d2*2.6+o*4,el+d2*3.6+o*1.4],z-.5,1.8,1.8); g.done(.3)
    a=ha-d2*min(6.6,l2*.55); c=ha-d2*1.7
    w=Part(cv,BELT); w.limb(a,c,[(0,3.2),(1,2.7)],z+1.6,zf+.7)
    for t in (.25,.55,.85): q=a+(c-a)*t; w.line(q+n2*4-d2*.5,q-n2*4+d2*.5,.32,tone=2 if t!=.55 else 1)
    w.done(.4)
    figure.hand_(cv,ha,math.atan2(d2[1],d2[0]),zf+.8,kind,1.0)

def torso(cv,P,L,ph):
    c=1.3
    t=Part(cv,SKIN)
    t.poly([P(-5.2,-1),P(-5,L*.3),P(-7.4,L*.66),P(-7.8,L*.88),P(-5.4,L+.8),P(-2,L+2.8),P(2.8,L+2.4),P(5.6,L+.4),P(7.2,L*.84),P(6.8,L*.62),P(5,L*.3),P(5,-1)],0,5.6,6)
    op=[P(c-3.4,L+3),P(c+4,L+3),P(c+7,L*.9),P(c+7,L*.5),P(c+5,-1),P(c-2.6,-1),P(c-3.6,L*.4),P(c-4.6,L*.8)]
    t.paint(op,mat=BAND)
    t.bump(P(c-1.8,L*.76),3.2,2.7,0,1.7).bump(P(c+2.8,L*.76),2.6,2.6,0,1.5)
    t.fold(P(c+.8,L*.95),P(c+.8,1),.45,1.0)
    t.fold(P(c-4,L*.6),P(c,L*.58),.45,1.1); t.fold(P(c+4.6,L*.6),P(c+1.2,L*.58),.45,1.1)
    t.bump(P(c+1.2,L*.27),4.2,4.4,0,1.5)            # ぽってりした白いお腹
    if True:
        for x,y,m,rr in ((-4.3,.3,.6,1.1),(-5.6,.6,.8,1.35),(-4.2,.86,.4,1.0)): spot(t,P(x,L*y),P(0,1)-P(0,0),m,rr)
    t.done(.5,1.1)
    o=Part(cv,BELT); o.poly([P(-5.9,3.4),P(5.7,3.4),P(5.8,.4),P(-6,.4)],5.6,4.4,3.2); o.line(P(-5.6,1.9),P(5.4,2),.28,tone=1); o.done(.35)
    if True:
        kn=P(-1.6,1.9); o=Part(cv,BELT)
        for i,(x,l) in enumerate(((-2.4,9),(1.2,7.4))):
            sw=math.sin(ph+i)*.8; o.chain([kn,kn+V(x*.5+sw*.5,l*.5),kn+V(x+sw,l)],[1.1,1.3,1.5],9.4,.6)
        o.poly([kn+V(-2,-1.6),kn+V(2,-1.6),kn+V(2,1.4),kn+V(-2,1.4)],10,2,1.6); o.done(.3)

def head(cv,h,ch,u,face,tilt=0.0):
    # 顔の細部がコマごとに揺れないよう、位置はドットの升目、傾きは6度きざみにそろえる
    h=V(cv.x0+math.floor((h[0]-cv.x0)*S+.01)/S,cv.y0+math.floor((h[1]-cv.y0)*S+.01)/S)
    a=math.atan2(h[1]-ch[1],h[0]-ch[0])+math.pi/2-math.radians(24)
    a=(a+math.pi)%(2*math.pi)-math.pi
    if abs(a)<1.0: a*=.7
    a=round((a+tilt)/math.radians(6))*math.radians(6)
    F=lambda x,y:h+rot((x,y),a)
    k=Part(cv,SKIN); k.limb(ch-u*2,F(-1.5,0),[(0,6.8),(1,7.2)],1.5,2.0)
    k.paint([F(1.5,2),F(8,4),ch+V(10,2),ch+V(2.5,2)],mat=BAND)
    k.done(.4)
    op={'normal':0.,'shout':3.2,'hurt':2.0,'wide':6.2}[face]
    # 下あご: 白くて幅の広い、平たい口
    j=Part(cv,BAND)
    j.poly([F(-4,2),F(11.4,2+op*.5),F(13.2,3.0+op),F(13.2,4.6+op),F(11.4,6.0+op),F(6,7.0+op*.8),F(0,6.8),F(-4,5)],5.0,3.2,2.8); j.done(.35)
    if op:
        # ピンクの口の中（歯はない）
        m=Part(cv,HAIR); m.poly([F(1.6,1.6),F(12.6,1.0),F(12.4,2.6+op),F(5,2.9+op*.8)],8.4,.5,.9)
        m.paint([F(2.6,1.6),F(12.9,1.0),F(12.0,1.6+op*.5),F(5,1.9+op*.45)],tone=1); m.done(.2)
    k=Part(cv,SKIN)
    # 上あごから頭: 丸くて平たい。前のふちは白
    k.poly([F(-9.0,4.4),F(-9.9,.5),F(-9.4,-3.6),F(-7.0,-6.8),F(-3,-8.4),F(2,-8.6),F(7,-7.6),F(11,-5.4),F(13.6,-2.4),F(14.4,.2),F(13.8,2.2),F(8,3.0),F(2,3.4),F(-3,5.0)],5.2,5.6,5.2)
    k.paint([F(2.6,1.7),F(8.6,.9),F(10.9,-.9),F(11.7,-4.6),F(16,-4),F(16,3),F(9,4),F(3,4.4)],mat=BAND)
    k.line(F(2.0,3.3),F(13.9,2.4),.4,mat=SKIN,tone=0)
    k.line(F(2.0,3.3),F(.8,1.9),.36,tone=0)
    for i in range(3): k.line(F(-6.4+i*2.0,-.3),F(-6.4+i*2.0,3.0),.42,mat=BELT,tone=3)      # 水色の刺しゅうのえら
    for x,y,a0,m,rr in ((-7.2,-3.4,1.2,.5,1.0),(-3.6,-5.6,.2,1.0,1.35),(-3.2,-2.3,.4,.3,.75),(1.0,-3.4,.3,.9,1.3),(2.6,-7.0,.2,.8,.95),(6.4,-4.9,.5,.8,1.15),(1.6,-.1,0,.2,.7),(9.4,-4.3,.8,.2,.7)):
        spot(k,F(x,y),rot((math.cos(a0),math.sin(a0)),a),m,rr)
    if face=='hurt':
        k.line(F(4.9,-3.2),F(8.0,-1.2),.45,mat=MISC,tone=0); k.line(F(4.9,.6),F(8.0,-1.2),.45,mat=MISC,tone=0)
    else:
        # 黒いビーズの目（丸に光の点1つ）。構えた顔に見えるよう、上に短い影をつける
        k.line(F(7.0,-1.1),F(7.3,-1.1),1.75,mat=SKIN,tone=2)
        k.line(F(7.0,-1.0),F(7.3,-1.0),1.3,mat=MISC,tone=0)
        k.line(F(7.7,-1.7),F(7.75,-1.7),.42,mat=MISC,tone=3)
        if face=='shout': k.line(F(4.9,-3.7),F(8.9,-2.5),.5,mat=SKIN,tone=0)
    k.done(.45,1.05)
