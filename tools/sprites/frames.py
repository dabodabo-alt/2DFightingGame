"""どのコマを描くかの一覧。ポーズの座標は scripts/poses.gd と fighter.gd から読む。"""
import math
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_src = (ROOT / "scripts/poses.gd").read_text(encoding="utf-8")
RAW = {}
for k, v in re.findall(r'"(\w+)":\s*\[([^\]]+)\]', _src):
    n = [float(x) for x in v.split(",")]
    RAW[k] = list(zip(n[::2], n[1::2]))
BASE = dict(RAW)

# キャラごとの絵だけの構え。コマ選びはこれまでどおり poses.gd の座標で行うので、ゲーム側は変わらない。
# REN: 総合格闘技の構え（足を前後に開いてひざを曲げ、後ろのかかとを上げ、あごを引いて両拳を顔の前に）
_LEGS = [(12, -17.5), (14, 0), (-6.5, -17), (-15, 0)]
LOOK = {"ren": {
    "idle": [(-1, -33), (3, -51.5), (7.5, -58.5), (13.5, -43), (20.5, -55.5), (1.5, -40), (14, -50)] + _LEGS,
    "lp1":  [(-1, -33), (3, -51.5), (7.5, -58.5), (11, -43), (16.5, -54), (1.5, -40), (14, -50)] + _LEGS,
    "lp2":  [(0, -33), (5.5, -51.5), (9.5, -58.5), (17, -53.5), (28, -56), (2.5, -40), (15.5, -50.5)] + _LEGS,
    "mp1":  [(-2, -33), (1, -51.5), (5, -58.5), (7, -44), (11, -54), (0.5, -40), (12, -49.5)] + _LEGS,
    "mp2":  RAW["mp2"][:5] + [(3, -44), (14.5, -55)] + RAW["mp2"][7:],
    "hp2":  RAW["hp2"][:5] + [(8, -43), (19.5, -53.5)] + RAW["hp2"][7:],
}}
HEEL = {"ren": {"idle": 0.42, "lp1": 0.42, "lp2": 0.5, "mp1": 0.42, "mp2": 0.3}}
ROLL_CENTER = (3.0, -15.0)       # fighter.gd の ROLL_CENTER

SHOUT = {"hp2", "hk2", "chp2", "chk2", "fb2", "up2", "ov2", "sr2", "jhp", "jhk", "toss_f", "toss_b", "win"}
HURT = {"hurt", "churt", "air_hurt", "down"}
OPEN = {"fb2", "grab1", "grab2", "grab_miss", "throw_hold", "toss_f", "toss_b", "sr2"}
AIR = {"jump", "jump_up", "jlp", "jmp", "jhp", "jlk", "jmk", "jhk", "up2", "air_hurt"}
MOVING = {"dash_f": 1.0, "dash_b": -0.5, "up2": 0.2, "jump_up": 0.1}

# (元のポーズ, 行き先のポーズ, 中割りの位置)
MOVES = [("lp1", "lp2"), ("mp1", "mp2"), ("hp1", "hp2"), ("lk1", "lk2"), ("hk1", "mk2"), ("hk1", "hk2"),
         ("chk1", "cmk2"), ("chk1", "chk2"), ("fb1", "fb2"), ("sr1", "sr2")]
TRANS = []
for a, c in MOVES:
    base = "crouch" if a == "chk1" else "idle"
    TRANS += [(base, a, (0.55,)), (a, c, (0.55,)), (c, a, (0.5,)), (a, base, (0.5,))]
TRANS += [("crouch", c, (0.55,)) for c in ("clp2", "cmp2", "chp2", "clk2", "up2")]
TRANS += [(c, "crouch", (0.5,)) for c in ("clp2", "cmp2", "chp2", "clk2")]
TRANS += [("jump", c, (0.55,)) for c in ("jlp", "jmp", "jhp", "jlk", "jmk", "jhk")]
TRANS += [("idle", "ov1", (0.35, 0.7)), ("ov1", "ov2", (0.4, 0.75)), ("ov2", "ov3", (0.6,)), ("ov3", "idle", (0.4, 0.7)),
          ("sr2", "sr3", (0.5,)), ("sr3", "idle", (0.4, 0.7)), ("fb2", "idle", (0.35, 0.7)),
          ("idle", "crouch", (0.35, 0.7)), ("crouch", "idle", (0.35, 0.7)), ("jump", "crouch", (0.5,)),
          ("crouch", "jump_up", (0.5,)), ("jump_up", "jump", (0.35, 0.7)),
          ("idle", "hurt", (0.6,)), ("hurt", "idle", (0.4, 0.7)), ("crouch", "churt", (0.6,)), ("churt", "crouch", (0.5,)),
          ("idle", "block", (0.6,)), ("block", "idle", (0.5,)), ("crouch", "cblock", (0.6,)), ("cblock", "crouch", (0.5,)),
          ("idle", "dash_f", (0.5,)), ("dash_f", "idle", (0.4, 0.7)), ("idle", "dash_b", (0.5,)), ("dash_b", "idle", (0.4, 0.7)),
          ("hurt", "air_hurt", (0.5,)), ("air_hurt", "down", (0.35, 0.7)), ("down", "crouch", (0.35, 0.7)), ("down", "roll", (0.5,)),
          ("idle", "grab1", (0.5,)), ("grab1", "grab2", (0.55,)), ("grab2", "grab_miss", (0.6,)), ("grab_miss", "idle", (0.5,)),
          ("grab2", "throw_hold", (0.5,)), ("throw_hold", "toss_f", (0.4, 0.75)), ("throw_hold", "toss_b", (0.4, 0.75)),
          ("toss_f", "idle", (0.5,)), ("toss_b", "idle", (0.5,)), ("idle", "win", (0.35, 0.7))]


def lerp(a, b, t):
    return [(p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t) for p, q in zip(a, b)]


def knee(hip, foot, l1=18.0, l2=18.6):
    """腰と足首から、前に曲がるひざの位置を求める。"""
    dx, dy = foot[0] - hip[0], foot[1] - hip[1]
    d = min(math.hypot(dx, dy), l1 + l2 - 0.05)
    a = math.acos(max(-1, min(1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)))) + 0.10
    t = math.atan2(dy, dx) - a
    return (hip[0] + l1 * math.cos(t), hip[1] + l1 * math.sin(t))


def walk(i, n=8):
    """前歩き。足は地面で後ろへ流れ、浮いて前へ戻る。後ろ歩きは逆順に再生する。"""
    j = [list(p) for p in RAW["idle"]]
    ph = 2 * math.pi * i / n
    bob = -0.9 * math.cos(2 * ph) - 0.4
    for k in range(7):
        j[k][1] += bob
        j[k][0] += 1.0
    sw = math.sin(ph) * 1.6
    j[3][0] += sw * 0.6; j[4][0] += sw; j[5][0] -= sw * 0.6; j[6][0] -= sw
    hip = j[0]
    for kn, ft, p in ((7, 8, ph), (9, 10, ph + math.pi)):
        x = 1.5 + 10.5 * math.cos(p)
        y = -5.5 * max(0.0, -math.sin(p))
        j[ft] = [x, y]
        j[kn] = list(knee(hip, (x, y - 1.0)))
    return [tuple(p) for p in j]


def breathe(name, i, n, amp=1.0):
    j = [list(p) for p in RAW[name]]
    s = (1 - math.cos(2 * math.pi * i / n)) / 2 * amp
    for k in range(7):
        j[k][1] += s * (0.5 if k == 0 else 1.0)
    j[4][0] += s * 0.6; j[6][0] += s * 0.5
    for k in (7, 9):
        j[k][0] += s * 0.5
    return [tuple(p) for p in j]


def frame_list(char=""):
    """[{name, to, kind, joints, draw, face, hands, wind, phase, yaw, heel}]。kind: key / mid / loop / roll
    joints = コマ選び用（poses.gd）、draw = 絵にするときの姿勢（LOOK）"""
    base = _frames()
    if char not in LOOK:
        return [{**x, "draw": x["joints"], "heel": 0.0} for x in base]
    RAW.update(LOOK[char])
    look = _frames(HEEL.get(char, {}))
    RAW.update(BASE)
    return [{**x, "draw": y["joints"], "heel": y["heel"]} for x, y in zip(base, look)]


def _frames(heel={}):
    out = []

    def add(name, to, kind, joints, src=None, **kw):
        s = src or to
        out.append({"name": name, "to": to, "kind": kind, "joints": [[round(x, 2), round(y, 2)] for x, y in joints],
                    "face": "hurt" if s in HURT else ("shout" if s in SHOUT else "normal"),
                    "hands": ["open" if s in OPEN else "fist"] * 2,
                    "wind": MOVING.get(to, 0.0), "phase": (len(out) * 1.7) % 6.28, "yaw": 1.0, "heel": heel.get(name, 0.0), **kw})
    for i in range(8):
        add("idle_%d" % i, "idle", "loop", breathe("idle", i, 8, 1.3), phase=i * math.pi / 4, heel=heel.get("idle", 0.0))
    for i in range(8):
        add("walk_%d" % i, "walk", "loop", walk(i), phase=i * math.pi / 4, wind=0.35)
    for i in range(4):
        add("crouch_%d" % i, "crouch", "loop", breathe("crouch", i, 4, 0.8), phase=i * math.pi / 2)
    for i in range(4):
        add("win_%d" % i, "win", "loop", breathe("win", i, 4, 0.8), phase=i * math.pi / 2)
    for i in range(8):
        a = 2 * math.pi * i / 8
        c, s = math.cos(a), math.sin(a)
        j = [(ROLL_CENTER[0] + (x - ROLL_CENTER[0]) * c - (y - ROLL_CENTER[1]) * s,
              ROLL_CENTER[1] + (x - ROLL_CENTER[0]) * s + (y - ROLL_CENTER[1]) * c) for x, y in RAW["roll"]]
        add("roll_%d" % i, "roll", "roll", j)
    looped = {"idle", "crouch", "win", "roll", "walk1", "walk2"}
    for k in RAW:
        if k not in looped:
            add(k, k, "key", RAW[k])
    for a, b, ts in TRANS:
        for t in ts:
            add("%s_to_%s_%d" % (a, b, round(t * 100)), b, "mid", lerp(RAW[a], RAW[b], t), src=b if t >= 0.5 else a,
                heel=heel.get(a, 0.0) * (1 - t) + heel.get(b, 0.0) * t)
    return out
