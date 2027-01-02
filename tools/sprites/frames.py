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
# キャラだけのポーズ（scripts/poses_<キャラ>.gd）。全員共通のポーズに足す
OWN = {"ren": {}}
for c in OWN:
    for k, v in re.findall(r'"(\w+)":\s*\[([^\]]+)\]', (ROOT / ("scripts/poses_%s.gd" % c)).read_text(encoding="utf-8")):
        n = [float(x) for x in v.split(",")]
        OWN[c][k] = list(zip(n[::2], n[1::2]))
SPIN = {"ren": {"rise%d" % i: i * 45 for i in range(1, 8)}}     # 対空技で1回転（ポーズ名 → 回した角度）
OWN_TRANS = {"ren": [("idle", "wind1", (0.5,)), ("wind6", "idle", (0.5,))]}

def knee(hip, foot, l1=18.0, l2=18.6):
    """腰と足首から、前に曲がるひざの位置を求める。"""
    dx, dy = foot[0] - hip[0], foot[1] - hip[1]
    d = min(math.hypot(dx, dy), l1 + l2 - 0.05)
    a = math.acos(max(-1, min(1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)))) + 0.10
    t = math.atan2(dy, dx) - a
    return (hip[0] + l1 * math.cos(t), hip[1] + l1 * math.sin(t))


# キャラごとの絵だけの構え。コマ選びはこれまでどおり poses.gd の座標で行うので、ゲーム側は変わらない。
# REN: 総合格闘技の構え（足を前後に開いてひざを曲げ、後ろのかかとを上げ、あごを引いて両拳を顔の前に）
# 腕と頭は元の構えの形のまま、体ごと少し下げる
_HIP = (-1.0, -33.8)
_LEGS = [(12, -17.8), (14, 0), (-6.8, -17.4), (-14.5, 0)]


def _stance(name, dx=-1.5, dy=2.2, hand=None):
    up = [(x + dx, y + dy) for x, y in RAW[name][:7]]
    up[0] = _HIP
    if hand:
        up[4] = hand                               # 届く位置は変えない
    return up + _LEGS


# しゃがみ（2人とも）: 奥の足はひざを立て、手前の足はひざを床近くまで折ってつま先で支える。
# 太ももとすねは立っているときと同じ長さにして、縮んだのではなく折り曲げたとわかるようにする
_FOLD_F = [(13.5, -19.5), (11, 0)]
_FOLD_B = [(6.5, -5.2), (-15, 0)]


def _squat(name, front=True, keep_hand=False, hip=(-3, -18), dx=-2.0, dy=2.0):
    p = RAW[name]
    up = [hip] + [(x + dx, y + dy) for x, y in p[1:7]]
    if keep_hand:
        up[4] = p[4]
    return up + (_FOLD_F if front else p[7:9]) + _FOLD_B


_SQUAT = {n: _squat(n) for n in ("crouch", "cblock", "churt")}
_SQUAT.update({n: _squat(n, keep_hand=True) for n in ("clp2", "cmp2")})
_SQUAT.update({n: _squat(n, front=False, hip=(-3, -17), dx=-1.0, dy=0.5) for n in ("clk2", "cmk2", "chk2")})
_SQUAT["chk1"] = _squat("chk1", hip=(-3, -17), dx=-1.0, dy=0.0)
_SQUAT["chp2"] = RAW["chp2"][:7] + [knee((1, -26), (12, -1)), (12, 0), knee((1, -26), (-10, -3)), (-12, 0)]
_SQUAT["crouch"][3:5] = [(12, -30.5), (21, -39.5)]
# けりの構え: 太ももを上げ、すねを下に折りたたむ
_ACT = {"lk1": RAW["lk1"][:8] + [(11, -17)] + RAW["lk1"][9:], "hk1": RAW["hk1"][:8] + [(10, -24)] + RAW["hk1"][9:],
         "jlk": RAW["jlk"][:8] + [(12, -23)] + RAW["jlk"][9:]}
# 玉: 両手を上下に重ねて前へ出す（上の手は指を上、下の手は指を下へ。2026-12-31 ユーザー依頼）
_ACT["fb2"] = RAW["fb2"][:3] + [(16.5, -51.5), (25.5, -53.5), (14, -46.5), (25.0, -45.0)] + RAW["fb2"][7:]
_HEEL_C = {**{n: 1.0 for n in _SQUAT}, "chp2": 0.5}

_IDLE = _stance("idle")
_IDLE[3:5] = [(9.2, -43.0), (18.6, -52.4)]         # 奥の腕も、手前の腕と同じ長さに見える曲げ方
_STAND = {"idle": _IDLE, "lp1": _stance("lp1"), "lp2": _stance("lp2", -0.8, 1.8, (27.5, -56.5)), "mp1": _stance("mp1"),
                "mp2": _stance("mp2", -0.8, 1.8, RAW["mp2"][4]), "hp1": _stance("hp1"), "block": _stance("block")}
LOOK = {c: {**_SQUAT, **_ACT, **_STAND} for c in ("ren", "tora")}   # 2人とも同じ構え（2026-12-31 に TORA も REN に合わせた）
HEEL = {c: {**_HEEL_C, "idle": 0.42, "lp1": 0.42, "lp2": 0.5, "mp1": 0.42, "mp2": 0.5, "hp1": 0.42, "block": 0.42} for c in ("ren", "tora")}


def _lean(p, deg, back=0.8, keep_hand=False):
    """上体を腰から前へ傾ける（腰→胸の角度を deg に）。背中は丸めず、腕は胸と一緒に平行に動かす。腰は少し後ろへ引いてつり合わせる"""
    p = [tuple(q) for q in p]
    hx, hy = p[0]
    r = math.radians(deg) - math.atan2(p[1][0] - hx, hy - p[1][1])
    c, s = math.cos(r), math.sin(r)
    turn = lambda q: (hx - back + (q[0] - hx) * c - (q[1] - hy) * s, hy + (q[0] - hx) * s + (q[1] - hy) * c)
    chest = turn(p[1])
    dx, dy = chest[0] - p[1][0], chest[1] - p[1][1]
    out = [(hx - back, hy), chest, turn(p[2])] + [(x + dx, y + dy) for x, y in p[3:7]] + p[7:]
    if keep_hand:
        out[4] = p[4]                              # 当てる手の位置は変えない
    return out


# 立ちの構えは少し前傾（2人とも。2026-12-31 ユーザー依頼）
LEAN = {"idle": 18, "lp1": 18, "mp1": 17, "block": 15, "lp2": 18, "mp2": 20}
for _c in LOOK:
    LOOK[_c] = {**LOOK[_c], **{_n: _lean(LOOK[_c].get(_n, RAW[_n]), _d, keep_hand=_n in ("lp2", "mp2")) for _n, _d in LEAN.items()}}

# 手前の足（右足）を外（画面の手前側）へ開く度合い。ひざとつま先が斜め手前を向く（2026-12-31 ユーザー依頼）
OUT = {c: {n: 1.0 for n in ("idle", "lp1", "lp2", "mp1", "mp2", "hp1", "hp2", "block")} for c in ("ren", "tora")}
_WIND = {"wind%d" % i: 0.42 for i in range(1, 7)}  # REN の玉（片手で振り抜く）
HEEL["ren"].update({**_WIND, "wind3": 0.7, "wind4": 0.9, "wind5": 0.8})
OUT["ren"].update({n: 1.0 for n in _WIND})
ROLL_CENTER = (3.0, -15.0)       # fighter.gd の ROLL_CENTER

SHOUT = {"hp2", "hk2", "chp2", "chk2", "fb2", "up2", "ov2", "sr2", "jhp", "jhk4", "jhk", "jhk5", "toss_f", "toss_b", "win", "wind4", "wind5"}
HURT = {"hurt", "churt", "air_hurt", "down"}
OPEN = {"fb2", "grab1", "grab2", "grab_miss", "throw_hold", "toss_f", "toss_b", "sr2"}
AIR = {"jump", "jump_up", "jlp", "jmp", "jhp", "jlk", "jmk", "jhk", *("jhk%d" % i for i in range(1, 7)), "up2", "air_hurt"}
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
TRANS += [("jump", c, (0.55,)) for c in ("jlp", "jmp", "jhp", "jlk", "jmk", "jhk1")]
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


WALK_N = 10


def walk(i, n=WALK_N):
    """構えたまま軽く跳ねて進む足運び。沈む → 両足が少し浮いて前へ出る → 着地。足は交差しない。
    逆順に再生すると後ろ歩きになる。"""
    j = [list(p) for p in RAW["idle"]]
    q = i / n

    def hop(t0, t1):
        """t0〜t1 のあいだ浮く。戻り値 (前へ進んだ割合, 高さの割合)。床にいる間は後ろへ流れる"""
        if t0 <= q <= t1:
            u = (q - t0) / (t1 - t0)
            return u * u * (3 - 2 * u), math.sin(math.pi * u)
        return 1.0 - ((q - t1) % 1.0) / (1.0 - t1 + t0), 0.0
    g1, h1 = hop(0.10, 0.62)                       # 前足が先に出て
    g2, h2 = hop(0.20, 0.72)                       # 後ろ足が追いかける
    c1, c2 = j[8][0], j[10][0]
    f1, f2 = (c1 - 5.0 + 6.5 * g1, 3.4 * h1), (c2 - 1.0 + 5.0 * g2, 3.4 * h2)
    up = hop(0.12, 0.70)[1]
    dip = max(0.0, math.cos(2 * math.pi * (q - 0.90)))      # 着地してから次に跳ぶまで、ひざで沈む
    d = 1.0 + 1.4 * dip - 4.0 * up
    hip = j[0]
    for x, h in (f1, f2):                          # 脚が伸びきる高さより上へは行かない
        d = max(d, -h - 1.0 - math.sqrt(36.2 ** 2 - (x - hip[0]) ** 2) - hip[1])
    for k in range(7):
        j[k][1] += d
    for k in (4, 6):                               # 手は少し遅れて弾む
        j[k][1] += 0.8 * up
    for kn, ft, (x, h) in ((7, 8, f1), (9, 10, f2)):
        j[ft] = [x, -h]
        j[kn] = list(knee(hip, (x, -h - 1.0)))
    return [tuple(p) for p in j]


def full_legs(j):
    """浮いている脚は、太ももとすねの長さを保ったままひざを曲げる（関節を直線で補間すると縮んで見える）。"""
    j = [tuple(p) for p in j]
    for kn, ft in ((7, 8), (9, 10)):
        short = min(math.dist(j[0], j[kn]), math.dist(j[kn], j[ft])) < 16.5
        if short and j[ft][1] < -4.5 and math.hypot(j[ft][0] - j[0][0], j[ft][1] - j[0][1]) < 36.0:
            j[kn] = knee(j[0], j[ft])
    return j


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
    RAW.update(OWN.get(char, {}))
    more = OWN_TRANS.get(char, [])
    base = _frames(more=more)
    if char not in LOOK:
        return [{**x, "draw": x["joints"], "heel": 0.0, "out": 0.0} for x in base]
    RAW.update(LOOK[char])
    look = _frames(HEEL.get(char, {}), OUT.get(char, {}), more)
    RAW.clear()
    RAW.update(BASE)
    for y in look:
        if y["to"] not in HURT and y["kind"] in ("key", "mid"):
            y["joints"] = [[round(a, 2), round(b, 2)] for a, b in full_legs(y["joints"])]
    out = [{**x, "draw": y["joints"], "heel": y["heel"], "out": y["out"]} for x, y in zip(base, look)]
    for x in out:                                  # 1回転するコマ: 右向きの up2 を回して描く（figure.py draw_spin）
        if x["name"] in SPIN.get(char, {}):
            x.update(spin=SPIN[char][x["name"]], draw=BASE["up2"])
    return out


def _frames(heel={}, turn={}, more=()):
    out = []

    def add(name, to, kind, joints, src=None, **kw):
        s = src or to
        out.append({"name": name, "to": to, "kind": kind, "joints": [[round(x, 2), round(y, 2)] for x, y in joints],
                    "face": "hurt" if s in HURT else ("shout" if s in SHOUT else "normal"),
                    "hands": ["up", "down"] if s == "fb2" else ["fist", "open"] if s in _WIND else ["open" if s in OPEN else "fist"] * 2,
                    "wind": MOVING.get(to, 0.0), "phase": (len(out) * 1.7) % 6.28, "yaw": 1.0, "heel": heel.get(name, 0.0), "out": turn.get(name, 0.0), **kw})
    for i in range(8):
        add("idle_%d" % i, "idle", "loop", breathe("idle", i, 8, 1.3), phase=i * math.pi / 4, heel=heel.get("idle", 0.0), out=turn.get("idle", 0.0))
    for i in range(WALK_N):
        add("walk_%d" % i, "walk", "loop", walk(i), phase=i * 2 * math.pi / WALK_N, wind=0.2, heel=heel.get("idle", 0.0) * 0.8, out=turn.get("idle", 0.0))
    for i in range(4):
        add("crouch_%d" % i, "crouch", "loop", breathe("crouch", i, 4, 0.8), phase=i * math.pi / 2, heel=heel.get("crouch", 0.0))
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
    for a, b, ts in TRANS + list(more):
        for t in ts:
            add("%s_to_%s_%d" % (a, b, round(t * 100)), b, "mid", lerp(RAW[a], RAW[b], t), src=b if t >= 0.5 else a,
                heel=heel.get(a, 0.0) * (1 - t) + heel.get(b, 0.0) * t,
                out=turn.get(a, 0.0) * (1 - t) + turn.get(b, 0.0) * t)
    return out
