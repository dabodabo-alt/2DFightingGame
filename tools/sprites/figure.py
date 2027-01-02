"""ドット絵の人体を1コマ描く（numpy + Pillow のみ）。

11関節のポーズ（scripts/poses.gd と同じ座標）を受け取り、筋肉・道着・顔の形を高さマップとして重ね、
光を当てて数段階の色に分け、1ドット = 1/S ワールド単位の絵（色番号の配列）にして返す。
色番号 = 素材 * 6 + 濃さ + 1（0 は透明）。素材と濃さの並びは MATS / TONES を参照。
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

S = 1.5          # ドット / ワールド単位
SS = 4           # 1ドットを何分割して計算するか
R = S * SS       # 計算用の細かさ（サンプル / ワールド単位）
MATS = ["gi", "skin", "hair", "band", "belt", "misc"]
GI, SKIN, HAIR, BAND, BELT, MISC = range(6)
TONES = 6        # 0 輪郭 1 濃い影 2 影 3 基本 4 明るい 5 ハイライト
# misc の6色（固定）: 黒目, 口の中, 白目の影, 白目・歯, 金（明るい）, 金
LIGHT = np.array([0.46, -0.70, 0.55])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
NONE = -1e6


def rot(v, a):
    c, s = math.cos(a), math.sin(a)
    return np.array([v[0] * c - v[1] * s, v[0] * s + v[1] * c])


def box_blur(a, r):
    for ax in (0, 1):
        p = np.pad(a, [(r + 1, r) if i == ax else (0, 0) for i in (0, 1)], mode="edge")
        c = np.cumsum(p, axis=ax)
        n = a.shape[ax]
        a = (np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), ax) - np.take(c, np.arange(0, n), ax)) / (2 * r + 1)
    return a


class Part:
    """1つながりの面（例: 前脚のズボン）。高さ h を持ち、塗りの指定をためておく。"""

    def __init__(self, cv, mat):
        self.cv, self.mat = cv, mat
        self.h = np.full(cv.shape, NONE)
        self.m = np.full(cv.shape, mat, np.int8)
        self.off = np.zeros(cv.shape, np.float32)
        self.abs = np.full(cv.shape, -1, np.int8)
        self.bare = False                              # True なら輪郭をつけない（細い指。下地が輪郭になる）
        self.box = [cv.shape[0], 0, cv.shape[1], 0]    # 使った範囲（計算をここだけに絞る）

    def _win(self, x0, y0, x1, y1):
        cv = self.cv
        a = max(0, int((x0 - cv.x0) * R)); b = min(cv.shape[1], int((x1 - cv.x0) * R) + 2)
        c = max(0, int((y0 - cv.y0) * R)); d = min(cv.shape[0], int((y1 - cv.y0) * R) + 2)
        d, b = max(c, d), max(a, b)
        q = self.box
        self.box = [min(q[0], c), max(q[1], d), min(q[2], a), max(q[3], b)]
        return slice(c, d), slice(a, b)

    def limb(self, a, b, prof, za=0.0, zb=0.0, flat=1.0, bow=0.0):
        """a から b へ、太さ prof=[(t, 半径)...] の丸い棒。bow は中心線のふくらみ。"""
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = b - a
        ln = max(1e-3, math.hypot(*d))
        rm = max(p[1] for p in prof) + abs(bow)
        w = self._win(min(a[0], b[0]) - rm, min(a[1], b[1]) - rm, max(a[0], b[0]) + rm, max(a[1], b[1]) + rm)
        X, Y = self.cv.X[w] - a[0], self.cv.Y[w] - a[1]
        t = np.clip((X * d[0] + Y * d[1]) / ln ** 2, 0, 1)
        off = bow * np.sin(np.pi * t)
        px = X - d[0] * t + d[1] / ln * -off
        py = Y - d[1] * t + d[0] / ln * off
        r = np.interp(t, [p[0] for p in prof], [p[1] for p in prof])
        q = r * r - px * px - py * py
        h = np.where(q > 0, za + (zb - za) * t + np.sqrt(np.maximum(q, 0)) * flat, NONE)
        self.h[w] = np.maximum(self.h[w], h)
        return self

    def chain(self, pts, rs, z=0.0, flat=1.0):
        for i in range(len(pts) - 1):
            self.limb(pts[i], pts[i + 1], [(0, rs[i]), (1, rs[i + 1])], z, z, flat)
        return self

    def poly(self, pts, z=0.0, bulge=3.0, rad=3.0):
        """多角形を風船のようにふくらませた面。"""
        pts = np.asarray(pts, float)
        w = self._win(pts[:, 0].min(), pts[:, 1].min(), pts[:, 0].max(), pts[:, 1].max())
        X, Y = self.cv.X[w], self.cv.Y[w]
        m = self.cv.mask(pts)[w]
        d2 = np.full(X.shape, 1e9)
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            e = b - a
            t = np.clip(((X - a[0]) * e[0] + (Y - a[1]) * e[1]) / max(1e-9, e @ e), 0, 1)
            d2 = np.minimum(d2, (X - a[0] - e[0] * t) ** 2 + (Y - a[1] - e[1] * t) ** 2)
        k = 1 - np.minimum(np.sqrt(d2) / rad, 1)
        self.h[w] = np.maximum(self.h[w], np.where(m, z + np.sqrt(1 - k * k) * bulge, NONE))
        return self

    def _segd(self, a, b, r):
        a, b = np.asarray(a, float), np.asarray(b, float)
        w = self._win(min(a[0], b[0]) - r, min(a[1], b[1]) - r, max(a[0], b[0]) + r, max(a[1], b[1]) + r)
        X, Y = self.cv.X[w] - a[0], self.cv.Y[w] - a[1]
        e = b - a
        t = np.clip((X * e[0] + Y * e[1]) / max(1e-9, e @ e), 0, 1)
        return w, np.hypot(X - e[0] * t, Y - e[1] * t), t

    def fold(self, a, b, width=0.8, depth=0.8):
        """しわ・筋肉の溝。端へ行くほど浅い。"""
        w, d, t = self._segd(a, b, width * 3)
        self.h[w] -= depth * np.exp(-(d / width) ** 2) * (0.35 + 0.65 * np.sin(np.pi * np.clip(t, 0.05, 0.95)))
        return self

    def bump(self, c, rx, ry, ang, height):
        c = np.asarray(c, float)
        r = max(rx, ry)
        w = self._win(c[0] - r, c[1] - r, c[0] + r, c[1] + r)
        X, Y = self.cv.X[w] - c[0], self.cv.Y[w] - c[1]
        ca, sa = math.cos(ang), math.sin(ang)
        q = ((X * ca + Y * sa) / rx) ** 2 + ((-X * sa + Y * ca) / ry) ** 2
        self.h[w] += height * np.sqrt(np.maximum(0, 1 - q))
        return self

    def paint(self, pts, mat=None, tone=None, off=None):
        self._apply(self.cv.mask(np.asarray(pts, float)), mat, tone, off)
        return self

    def line(self, a, b, r=0.4, mat=None, tone=None, off=None):
        w, d, _ = self._segd(a, b, r + 0.3)
        m = np.zeros(self.cv.shape, bool)
        m[w] = d < r
        self._apply(m, mat, tone, off)
        return self

    def _apply(self, m, mat, tone, off):
        if mat is not None:
            self.m[m] = mat
        if tone is not None:
            self.abs[m] = tone
        if off is not None:
            self.off[m] += off

    def cut(self, m):
        self.h[m] = NONE
        return self

    def done(self, soft=0.5, gain=1.0):
        cv = self.cv
        w = slice(self.box[0], self.box[1]), slice(self.box[2], self.box[3])
        h = self.h[w]
        mk = h > NONE / 2
        if min(h.shape) < 2 or not mk.any():
            return
        r = max(1, int(soft * R))
        f = box_blur(mk.astype(float), r) + 1e-6
        hb = box_blur(np.where(mk, h, 0.0), r) / f
        gy, gx = np.gradient(hb, 1.0 / R)
        gx, gy = gx * gain, gy * gain
        lum = (-gx * LIGHT[0] - gy * LIGHT[1] + LIGHT[2]) / np.sqrt(gx * gx + gy * gy + 1)
        front = mk & (h > cv.H[w])
        cv.n += 1
        for dst, v in ((cv.H, h), (cv.M, self.m[w]), (cv.L, lum + self.off[w] * 0.3), (cv.A, self.abs[w])):
            dst[w][front] = v[front]
        cv.I[w][front] = cv.n
        cv.B[w][front] = self.bare


class Canvas:
    def __init__(self, x0, y0, w, h):
        """左上のワールド座標 (x0, y0) と、ドット数 w x h。"""
        self.x0, self.y0, self.w, self.hh = x0, y0, w, h
        self.shape = (h * SS, w * SS)
        self.X, self.Y = np.meshgrid(x0 + (np.arange(w * SS) + 0.5) / R, y0 + (np.arange(h * SS) + 0.5) / R)
        self.H = np.full(self.shape, NONE)
        self.M = np.zeros(self.shape, np.int8)
        self.L = np.zeros(self.shape)
        self.A = np.full(self.shape, -1, np.int8)
        self.I = np.zeros(self.shape, np.int16)
        self.B = np.zeros(self.shape, bool)
        self.n = 0
        self.cap = {}                                  # 素材ごとの一番明るい段階（黒い布が灰色に浮かないように）

    def mask(self, pts):
        im = Image.new("1", (self.shape[1], self.shape[0]))
        ImageDraw.Draw(im).polygon([((p[0] - self.x0) * R, (p[1] - self.y0) * R) for p in pts], fill=1)
        return np.array(im)

    def finish(self):
        """影を落とし、色の段階に分け、1ドットごとに多数決でまとめ、輪郭を入れる。"""
        solid = self.H > NONE / 2
        lum = self.L.copy()
        for k, dist in enumerate((1.2, 2.2, 3.2)):      # 手前のパーツが落とす影
            dx, dy = int(round(dist * 0.55 * R)), int(round(-dist * 0.8 * R))
            sh = np.roll(self.H, (-dy, -dx), (0, 1))
            si = np.roll(self.I, (-dy, -dx), (0, 1))
            lum = np.where((sh > self.H + 1.2 + dist * 0.7) & (si != self.I) & (sh > NONE / 2), np.minimum(lum, 0.2), lum)
        tone = np.digitize(lum, [-0.12, 0.30, 0.70, 0.93]) + 1
        for m, t in self.cap.items():
            tone = np.where(self.M == m, np.minimum(tone, t), tone)
        tone = np.where(self.A >= 0, self.A, tone)
        col = np.where(solid, self.M * TONES + tone + 1, 0)

        def cells(a):
            return a.reshape(self.hh, SS, self.w, SS).transpose(0, 2, 1, 3).reshape(self.hh, self.w, SS * SS)
        c, ab, ids, hh = cells(col), cells(self.A), cells(self.I), cells(self.H)
        cov = (c > 0).sum(2)
        cell = np.arange(self.hh * self.w).reshape(self.hh, self.w, 1) * 37 + c
        cnt = np.bincount(cell.ravel(), (1 + 0.9 * (ab >= 0)).ravel(), self.hh * self.w * 37).reshape(self.hh, self.w, 37)[:, :, 1:]
        out = np.where(cov >= SS * SS * 0.5, cnt.argmax(2) + 1, 0)
        # 1ドットの代表の部品番号と高さ
        o = np.argsort(ids, 2)
        pid = np.where(out > 0, np.take_along_axis(ids, o, 2)[:, :, SS * SS // 2], 0)
        hz = np.where(out > 0, np.median(hh, 2), -99.0)
        # 孤立した1ドットを周りになじませる
        fixed = np.median(ab, 2) >= 0
        for _ in range(2):
            p = np.pad(out, 1)
            nb = np.stack([p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]], 2)
            alone = (nb != out[:, :, None]).all(2) & (out > 0) & ~fixed
            best = np.sort(nb, 2)[:, :, 2]
            out = np.where(alone & (best > 0) & ((best - 1) // TONES == (out - 1) // TONES), best, out)
        res = out.copy()
        mat = (out - 1) // TONES
        misc = mat == MISC
        thin = cells(self.B).mean(2) > 0.4
        for ay, ax in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            no = np.roll(out, (ay, ax), (0, 1)); ni = np.roll(pid, (ay, ax), (0, 1)); nh = np.roll(hz, (ay, ax), (0, 1))
            edge = (out > 0) & (no == 0) & ~misc
            edge &= ~thin                          # 細い指は下地が輪郭になる（ここで囲むと指が輪郭色でつぶれる）
            res[edge] = mat[edge] * TONES + 1
            inner = (out > 0) & (no > 0) & (ni != pid) & (nh > hz + 1.0) & ~misc & ~(fixed & (mat != BAND))
            res[inner] = np.minimum(res[inner], mat[inner] * TONES + 1 + (nh[inner] < hz[inner] + 2.2))
        return res.astype(np.uint8)


# ------------------------------------------------------------------ 人体

def draw_figure(joints, spec, size=None, face="normal", hands=("fist", "fist"), yaw=1.0, wind=0.0, phase=0.0, power=0.0, heel=0.0, out=0.0):
    """joints: 11個の (x, y)。spec: キャラごとの設定。戻り値: (色番号の配列, 左上のワールド座標)"""
    J = [np.array(p, float) for p in joints]
    hip, chest, head = J[0], J[1], J[2]
    if size is None:
        xs, ys = [p[0] for p in J], [p[1] for p in J]
        x0 = math.floor((min(min(xs) - 12, head[0] - 31)) * S) / S
        y0 = math.floor((min(ys) - 17) * S) / S
        w = int(math.ceil((max(max(xs) + 13, head[0] + (31 if head[1] > hip[1] - 12 else 12)) - x0) * S)); h = int(math.ceil((max(max(ys), -1, head[1] + 14 if head[1] > hip[1] - 12 else -1) + 6 - y0) * S))
    cv = Canvas(x0, y0, w, h)
    if "vest" in spec:
        cv.cap = {spec["vest"]: 3}
    ax = chest - hip
    L = max(6.0, math.hypot(*ax))
    u = ax / math.hypot(*ax)                      # 腰から胸へ
    f = np.array([-u[1], u[0]])                   # 体の正面側
    b = spec["bulk"]
    P = lambda fx, uy, o=hip: o + f * fx + u * uy
    down = np.array([0.0, 1.0])

    sh_n = P(-(6.5 if spec.get("near_wrap") else 5.6) * yaw * b, -3.0, chest)          # 手前の肩（奥の手 = 引き手）
    sh_f = P(5.0 * yaw * b, -2.6, chest)           # 奥の肩（前に出す手）
    hip_n, hip_f = P(-2.2, -0.5), P(2.4, -0.5)

    leg(cv, spec, hip_f, J[7], J[8], -5.0, True, b)
    bare = "vest" in spec                          # 袖なしの上着
    arm(cv, spec, sh_f, J[3], J[4], -5.5, hands[0], b, True, spec["sleeves"] and not bare, True)   # REN は肩先だけの短い袖。両腕とも同じ太さ・同じ布
    leg(cv, spec, hip_n, J[9], J[10], 1.5, False, b, heel, out)
    torso(cv, spec, P, u, f, L, b, yaw, wind, phase, down)
    head_(cv, spec, head, chest, u, face, wind, phase)
    wrap = spec.get("near_wrap", False)
    if wrap:
        shoulder_rag(cv, sh_n, u, f, J[5])
    if wrap or bare:
        d = J[6] - J[5]                            # 曲げて構えた腕は、ひじを引いて前腕を見せる（伸ばした腕はそのまま）
        q = min(1.0, max(0.0, (14.0 - math.hypot(*d)) / 3.0))
        if d[0] * f[0] + d[1] * f[1] > 4:
            J[5] = J[5] - f * 1.2 * q - u * 1.4 * q
            J[6] = J[6] + f * 2.0 * q
    arm(cv, spec, sh_n, J[5], J[6], 9.5 if wrap or bare else 6.5, hands[1], b, False, spec["sleeves"] and not wrap and not bare, spec["wrist"] or wrap)
    if bare:
        shoulder_strap(cv, spec, sh_n, chest, u, f, b)
    return cv.finish(), (x0, y0)


# ------------------------------------------------------------------ 縦の軸で1回転する体（REN の対空技）

# up2 の関節の奥行き（手前が +）。並びは poses.gd と同じ
SPIN_Z = [0, 0, 0, -5.5, -3.5, 7.0, 4.5, -3.2, -3.2, 3.2, 3.2]
SPIN_AXIS = 2.5


def spin_joints(joints, deg):
    """縦の軸のまわりに deg 度回した関節。手前の側が正面（右）へ動く向き ＝ 背中 → 左 → 正面の順に見える。戻り値: (x, y, 奥行き)"""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [(SPIN_AXIS + (x - SPIN_AXIS) * c + z * s, y, z * c - (x - SPIN_AXIS) * s) for (x, y), z in zip(joints, SPIN_Z)]


def draw_spin(joints, spec, deg, hands=("fist", "fist"), phase=0.0):
    """joints（右向きの up2）を deg 度回した絵。左を向く間は左右を裏返して描き、最後に戻す（光の向きは変えない）"""
    global LIGHT
    J3 = spin_joints(joints, deg)
    left = math.cos(math.radians(deg)) < -0.01
    m = -1.0 if left else 1.0
    turn = math.sin(math.radians(deg))             # + 背中が見える / - 正面が見える
    side = abs(math.cos(math.radians(deg)))
    J = [np.array((x * m, y)) for x, y, _ in J3]
    Z = [z for _, _, z in J3]
    hip, chest, head = J[0], J[1], J[2]
    x0, y0 = math.floor((min(p[0] for p in J) - 26) * S) / S, math.floor((min(p[1] for p in J) - 17) * S) / S
    w, h = int((max(p[0] for p in J) + 26 - x0) * S), int((max(p[1] for p in J) + 10 - y0) * S)
    cv = Canvas(x0, y0, w, h)
    b = spec["bulk"]
    ax = chest - hip
    L = math.hypot(*ax)
    u = ax / L
    f = np.array([-u[1], u[0]])
    P = lambda fx, uy, o=hip: o + f * fx + u * uy
    light = LIGHT
    LIGHT = LIGHT * np.array([m, 1.0, 1.0])
    wide = 1.0 + 0.10 * (1 - side)
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    limbs = []
    for z0, (e, hd), (kn, ft), hk in ((-6.0, (3, 4), (7, 8), hands[0]), (6.0, (5, 6), (9, 10), hands[1])):
        x_sh = z0 * s * m                          # 肩と腰は体の幅の両端
        limbs.append((z0 * c, (Z[e] + Z[hd]) / 2, chest + f * x_sh * 1.05 - u * 2.8, J[e], J[hd], hip + f * (x_sh * 0.45) - u * 0.5, J[kn], J[ft], hk))
    for zs, za, sh, el, hd, hp, kn, ft, hk in limbs:
        near = za > 0.5
        leg(cv, spec, hp, kn, ft, 1.5 if zs > 0.5 else (-5.0 if zs < -0.5 else -1.5), zs < -0.5, b, fs=max(0.45, side))
        if near:
            shoulder_rag(cv, sh, u, f, el)
        arm(cv, spec, sh, el, hd, 9.5 if near else -5.5, hk, b, not near, not near, True)
    torso(cv, spec, P, u, f, L, b, wide, 0.0, phase, np.array([0.0, 1.0]), cx=1.3 * side if turn < -0.1 else 1.3,
          back=(-2.6 * side if turn > 0.1 else None))
    # 首と頭
    h = np.array([cv.x0 + math.floor((head[0] - cv.x0) * S + 0.01) / S, cv.y0 + math.floor((head[1] - cv.y0) * S + 0.01) / S])
    k = Part(cv, SKIN)
    k.limb(chest - u, h + np.array([-0.6 * side, 3.0]), [(0, 3.9 * b), (0.5, 3.0 * b), (1, 2.9 * b)], 2.2, 2.2)
    k.off -= 0.35
    k.done(0.4)
    # 鉢巻の垂れは、回る勢いで外へ、遅れてついてくる
    bx = (-c - s) * 0.85 * m
    d = np.array([bx, 0.25])
    ribbons(cv, h + np.array([-7.2 * side, -0.5]), 0.0, 0.55 * min(1.0, abs(bx)), phase, d / math.hypot(*d), 12.0 if turn > 0.5 else 4.6 if turn > -0.5 else -8.0)
    stamp(cv, spec, h, 0.0, "back" if turn > 0.9 else "back34" if turn > 0.1 else "front" if turn < -0.9 else "shout")
    out = cv.finish()
    LIGHT = light
    return (out[:, ::-1], (-(x0 + w / S), y0)) if left else (out, (x0, y0))


def leg(cv, spec, hip, knee, foot, z, far, b, heel=0.0, out=0.0, fs=1.0):
    """out: 脚を外（画面の手前側）へ開く度合い。ひざは手前へ出るので横から見るとまっすぐに近く、足先は斜め手前を向く"""
    ground = foot[1] > -4.5 and foot[1] > knee[1]
    if out and ground:
        knee = knee + ((hip + foot) / 2 - knee) * 0.7 * out
        foot = foot + np.array([0, 1.0 * out])     # 手前の床を踏むので、画面では少し下
    turned = ground and out >= 0.5
    if turned:
        heel = 0.0
    d = foot - knee
    ln = max(1.0, math.hypot(*d))
    d = d / ln
    ankle = foot - d * (3.4 if ground else 1.0)
    if not ground:
        heel = 0.0
    if heel:                                      # かかとを上げる（つま先の付け根が支点）
        ball = foot + np.array([5.6, 0.0])
        ankle = ball + rot((-5.8, -3.2), heel)
        d = ankle - knee
        ln = max(1.0, math.hypot(*d)); d = d / ln
    n = np.array([-d[1], d[0]])                   # すねの後ろ側が +（右向きに立ったとき -x）
    # 足首と足
    k = Part(cv, SKIN)
    k.limb(knee + d * ln * 0.55, ankle, [(0, 2.9), (0.6, 2.2), (1, 2.0)], z, z)
    ta = 0.0 if ground else math.atan2(d[1], d[0]) - math.radians(68)
    o = foot + (np.array([0, 0.4]) if ground else d * 1.2)
    F = lambda x, y: o + rot((x * fs, y), ta)      # fs < 1: 足先が手前や奥を向いて短く見える
    if heel:
        F = lambda x, y: ball + (rot((x - 5.6, y), heel) if x < 5.6 else np.array([x - 5.6, y])) + np.array([0, 0.4])
    if turned:                                    # 斜め手前を向いた足: 甲が見え、つま先が下に並ぶ（右端が親指）
        k.poly([F(-2.7, -4.8), F(1.9, -4.9), F(4.4, -3.0), F(6.8, -1.3), F(7.4, 0.2), F(6.4, 1.5), F(1.6, 1.7), F(-1.2, 0.9), F(-3.0, -1.4)],
               z, 2.6, 2.4)
        k.paint([F(0.4, 0.0), F(7.6, -0.7), F(7.6, 1.1), F(0.8, 1.2)], tone=3)      # 指先は明るく、間に短い線
        for x in (2.0, 4.0, 6.0):
            k.line(F(x, 1.2), F(x - 0.2, 0.0), 0.36, tone=1)
        k.fold(F(-1.0, -1.6), F(2.6, -2.2), 0.7, 0.7)
    else:
        k.poly([F(-3.0, -0.4), F(-2.9, -2.6), F(-1.6, -4.6), F(1.6, -4.7), F(4.4, -3.1), F(7.4, -2.1), F(8.6, -1.0), F(8.4, 0.2), F(-2.2, 0.3)],
               z, 2.6, 2.4)
        k.fold(F(5.9, -0.2), F(6.1, -1.9), 0.4, 0.8)
        k.line(F(7.0, 0.1), F(7.1, -1.3), 0.3, tone=1)
        k.line(F(5.7, 0.1), F(5.8, -1.0), 0.3, tone=1)
        k.fold(F(-0.6, -2.0), F(1.4, -1.8), 0.7, 0.8)
    k.done(0.35)
    # ズボン
    g = Part(cv, GI)
    g.limb(hip, knee, [(0, 5.3 * b), (0.35, 5.2 * b), (0.8, 4.3 * b), (1, 4.0 * b)], z, z + 1.0)
    hem = knee + (ankle - knee) * 0.80
    g.limb(knee, hem, [(0, 4.0 * b), (0.35, 4.3 * b), (0.75, 4.2 * b), (1, 4.5 * b)], z + 1.0, z, bow=0.5)
    td = knee - hip
    tl = max(1.0, math.hypot(*td)); td = td / tl
    tn = np.array([-td[1], td[0]])
    # しわ: 股から放射、ひざ裏、すそのたるみ
    T = lambda t, s: hip + td * tl * t + tn * s
    C = lambda t, s: knee + (hem - knee) * t + n * s
    g.fold(T(0.12, -4.6), T(0.50, 0.6), 0.75, 1.1)
    g.fold(T(0.30, 4.6), T(0.62, -0.4), 0.75, 1.0)
    g.fold(T(0.66, -4.0), T(0.92, 0.6), 0.65, 1.0)
    g.fold(T(0.96, 3.6), T(0.86, -1.6), 0.65, 1.0)
    g.fold(C(0.22, 3.8), C(0.48, -0.8), 0.7, 1.1)
    g.fold(C(0.44, -4.2), C(0.72, 0.8), 0.7, 1.0)
    g.fold(C(0.70, 4.2), C(0.92, -0.6), 0.7, 1.1)
    if turned:                                    # 手前を向いたひざの丸みと、その下のしわ
        g.bump(knee + tn * -0.6, 3.6, 3.8, 0, 1.5)
        g.fold(knee + td * 3.4 + tn * 2.6, knee + td * 3.4 - tn * 2.8, 0.6, 1.1)
    # すそはぎざぎざに切れている
    e = (hem - knee) / max(1e-3, math.hypot(*(hem - knee)))
    en = np.array([-e[1], e[0]])
    for i, s in enumerate((-4.2, -1.9, 0.5, 2.9)):
        c = hem + en * s + e * 4.6
        g.cut(cv.mask([c + en * 1.2, c - en * 1.2, c - e * (2.9 if i % 2 else 3.7)]))
    if far:
        g.off -= 0.45
    g.done(0.5, 1.15)


def shoulder_rag(cv, sh, u, f, elbow):
    """袖をちぎった肩口。腕の後ろから布の端がのぞく。"""
    d = elbow - sh
    d = d / max(1.0, math.hypot(*d))
    d = d * 0.6 - u * 0.4                          # 布は肩から少し垂れる
    d = d / math.hypot(*d)
    n = np.array([d[1], -d[0]])
    n = n if n @ f < 0 else -n                     # 背中側が +
    Q = lambda s, t: sh + n * s + d * t
    g = Part(cv, GI)
    g.poly([Q(-2.8, -4.4), Q(0, -5.4), Q(4.4, -4.6), Q(5.6, -1.6), Q(7.4, 0.6), Q(5.7, 1.4), Q(6.6, 4.4), Q(4.6, 3.2), Q(3.6, 5.6), Q(2.0, 2.0),
            Q(-2.0, 2.0), Q(-4.9, 8.0), Q(-4.6, 2.0)], 5.4, 3.0, 2.4)
    g.off += 0.35
    g.done(0.35, 1.1)


def shoulder_strap(cv, spec, sh, chest, u, f, b):
    """袖なしの上着の肩: 首の横から肩の付け根にかぶさり、腕の前を通ってわきへ下りる。"""
    Q = lambda x, y: sh + f * x + u * y
    g = Part(cv, spec["vest"])
    g.poly([Q(-3.4, 3.6), Q(-0.6, 6.2), Q(3.6, 7.0), Q(6.0, 5.4), Q(7.0, 1.0), Q(7.4, -4.4), Q(5.0, -5.4), Q(3.9, -1.0), Q(2.0, 2.0), Q(-0.6, 3.2)],
           13.6, 2.4, 1.8)
    g.fold(Q(1.6, 5.6), Q(5.2, 0.6), 0.5, 0.9)
    g.done(0.35)


def arm(cv, spec, sh, elbow, hand, z, kind, b, far, sleeve, wrist_on):
    d1 = elbow - sh
    l1 = max(1.0, math.hypot(*d1)); d1 = d1 / l1
    d2 = hand - elbow
    l2 = max(1.0, math.hypot(*d2)); d2 = d2 / l2
    zf = z + 2.5
    k = Part(cv, SKIN)
    n1, n2 = np.array([-d1[1], d1[0]]), np.array([-d2[1], d2[0]])
    slim = spec.get("near_wrap", False)
    k.limb(sh, elbow, [(0, 3.3), (0.45, 3.0), (1, 2.5)] if slim else [(0, 3.8 * b), (0.45, 3.4 * b), (1, 2.9 * b)], z, z + 1)
    wrist = hand - d2 * 1.8
    k.limb(elbow, wrist, [(0, 2.5), (0.32, 3.0), (0.75, 2.5), (1, 2.1)] if slim else [(0, 2.8 * b), (0.32, 3.4 * b), (0.75, 2.5 * b), (1, 2.1 * b)], z + 1, zf, bow=0.3)
    if not sleeve and not slim:
        k.bump(sh + d1 * 0.4, 4.2 * b, 3.6 * b, math.atan2(d1[1], d1[0]), 0.7 if spec.get("near_wrap") else 1.5)
        k.fold(sh + d1 * 3.9 + n1 * 3.0, sh + d1 * 4.6 - n1 * 2.4, 0.55, 1.3)
    if slim:                                       # 肩の丸みと、力こぶとの境、ひじの内側の溝
        fr = n1 if n1 @ d2 > 0 else -n1
        k.bump(sh + d1 * 0.4, 3.4, 3.2, 0, 0.8)
        k.fold(sh + d1 * l1 * 0.46 - fr * 2.8, sh + d1 * l1 * 0.38 + fr * 1.6, 0.5, 1.1)
        k.fold(elbow - d1 * 1.8 + fr * 3.0, elbow - d1 * 1.0 + fr * 0.2, 0.5, 1.2)
    k.fold(elbow + d2 * 1.2 + n2 * 2.2, elbow + d2 * l2 * 0.55 + n2 * 0.2, 0.55, 1.0)
    if wrist_on and not spec.get("near_wrap"):
        a, c = hand - d2 * 5.6, hand - d2 * 2.2
        w = 3.1 * b
        if spec.get("stripes"):                    # 茶色の革バンド（帯の色の影で塗る）
            k.paint([a + n2 * w, c + n2 * w, c - n2 * w, a - n2 * w], mat=BELT, tone=1)
            k.line(a + d2 * 0.5 + n2 * w, a + d2 * 0.5 - n2 * w, 0.34, mat=BELT, tone=0)
            up = n2 if n2[1] < 0 else -n2
            k.line(a + d2 * 1.6 + up * 1.3 * b, c - d2 * 0.4 + up * 1.3 * b, 0.42, mat=BELT, tone=2)
        else:
            k.paint([a + n2 * w, c + n2 * w, c - n2 * w, a - n2 * w], mat=BAND)
        k.fold(a + n2 * w, a - n2 * w, 0.4, 0.8)
        for t in (0.35, 0.68):
            q = a + (c - a) * t
            k.fold(q + n2 * w, q - n2 * w + d2 * 0.8, 0.3, 0.6)
    if spec.get("stripes"):                        # 虎じま: 腕の両側から中へ向かう、先の細い短い筋
        for o, d, n, r, marks in ((sh, d1, n1, 3.9 * b, ((0.12, 1), (0.34, -1), (0.56, 1), (0.80, -1))),
                                  (elbow, d2, n2, 3.3 * b, ((0.06, -1), (0.24, 1), (0.42, -1)))):
            ln = l1 if d is d1 else l2
            last = -9.0
            for t, s in marks:
                if ln * t - last < 2.3:            # 縮んで見える腕では間引く
                    continue
                last = ln * t
                p = o + d * ln * t + n * s * r
                q = p - n * s * r * 0.55 + d * 1.2
                e = q - n * s * r * 0.38 - d * 0.5
                k.line(p, q, 0.46, tone=0)
                k.line(q, e, 0.40, tone=0)
    k.done(0.4, 1.1)
    if wrist_on and spec.get("near_wrap"):         # 前腕に巻いた布
        g = Part(cv, BAND)
        a, c = hand - d2 * min(7.0, l2 * 0.56), hand - d2 * 1.7
        g.limb(a, c, [(0, 3.3), (0.5, 3.2), (1, 2.8)], z + 1.6, zf + 0.7)
        m = max(3, int(round(math.hypot(*(c - a)) / 1.7)))
        for i in range(m):
            q = a + (c - a) * ((i + 0.5) / m)
            g.line(q + n2 * 4 - d2 * 0.5, q - n2 * 4 + d2 * 0.5, 0.36, tone=2 if i % 2 else 1)
        g.done(0.4)
    if sleeve:
        g = Part(cv, GI)
        tip = sh + d1 * l1 * (0.36 if spec.get("near_wrap") else 0.92)
        g.limb(sh, tip, [(0, 4.2), (0.5, 3.9), (1, 3.9)] if slim else [(0, 4.5 * b), (0.5, 4.3 * b), (1, 4.2 * b)], z + 0.6, z + 1.9)
        g.fold(sh + d1 * l1 * 0.3 + n1 * 4, sh + d1 * l1 * 0.62 - n1 * 1.5, 0.7, 1.2)
        g.fold(sh + d1 * l1 * 0.55 - n1 * 4, sh + d1 * l1 * 0.85 + n1 * 1.0, 0.7, 1.1)
        for i, s in enumerate((-3.2, -0.6, 2.0)):
            c = tip + n1 * s + d1 * 4.6
            g.cut(cv.mask([c + n1 * 1.3, c - n1 * 1.3, c - d1 * (3.4 if i % 2 else 2.4)]))
        if far:
            g.off -= 0.3
        g.done(0.5, 1.15)
    hand_(cv, hand, math.atan2(d2[1], d2[0]), zf + 0.8, kind, b)


def hand_(cv, p, a, z, kind, b):
    F = lambda x, y: p + rot((x * b, y * b), a)
    k = Part(cv, SKIN)
    if kind in ("open", "up", "down"):            # 開いた手。up / down は手のひらを前へ向け、指を上 / 下へ
        thumb = (-0.4, -1.6, -80, 3.6)
        if kind != "open":
            v = 1 if kind == "up" else -1
            e = 0.80 * b                          # 玉の手は少し小さめ
            F = lambda x, y: p + rot((x * e, y * e), math.radians(-52)) * np.array([1, v])
            thumb = (1.0, 1.9, 62, 3.0)
        k.poly([F(-2.2, -1.9), F(0.4, -2.5), F(2.2, -2.3), F(2.8, -0.4), F(2.4, 1.9), F(0.8, 2.6), F(-2.0, 1.9)], z, 2.4, 2.4)
        for y in (1.2, -0.1, -1.3):               # 指の付け根のくぼみ
            k.fold(F(0.7, y * 0.8), F(2.6, y), 0.42, 0.8)
        k.fold(F(-1.4, 1.5), F(0.6, 0.6), 0.6, 0.8)      # 親指の付け根のふくらみの影
        k.done(0.25, 1.1)
        # 細い指: 輪郭色の下地を1本ごとに敷き、その上に肌を細くのせる。指の間にも輪郭が残って1本ずつ見える
        q = 1.0 if kind == "open" else 0.88
        for i, (x, y, t, l) in enumerate((thumb, (1.6, 1.8, 22, 3.6), (2.2, 0.6, 5, 4.8), (2.0, -0.7, -12, 5.2), (1.5, -1.8, -30, 4.7))):
            t1, t2 = math.radians(t), math.radians(t - 12)      # 先は少し反る
            m = (x + math.cos(t1) * l * 0.55, y + math.sin(t1) * l * 0.55)
            p3 = [F(x, y), F(*m), F(m[0] + math.cos(t2) * l * 0.45, m[1] + math.sin(t2) * l * 0.45)]
            g = Part(cv, SKIN)
            g.chain(p3, [1.5 * q, 1.5 * q, 1.35 * q], z + 1.2, 0.3)
            g.abs[g.h > NONE / 2] = 0
            g.done(0.2)
            g = Part(cv, SKIN)
            g.bare = True
            g.chain(p3, [0.95 * q, 0.85 * q, 0.72 * q], z + 2.6, 0.5)
            on = g.h > NONE / 2                   # 付け根は影、関節から先は明るく。奥になる指ほど一段暗い
            X, Y = cv.X - p3[0][0], cv.Y - p3[0][1]
            d = p3[2] - p3[0]
            w = (X * d[0] + Y * d[1]) / (d @ d)
            g.abs[on] = np.digitize(w, [0.22, 0.66] if i in (0, 3, 4) else [0.42, 0.88])[on] + 2
            g.done(0.2)
        return
    k.poly([F(-2.4, -2.3), F(-0.6, -3.3), F(2.6, -3.2), F(3.9, -1.9), F(4.0, 1.7), F(2.8, 3.1), F(-0.4, 3.2), F(-2.4, 2.2)], z, 1.9, 2.2)
    k.off += 0.5                                  # 先まで肌色を保つ（以前は茶色くつぶれていた）
    for y in (-1.3, 0.1, 1.5):                    # 指の境目
        k.line(F(2.0, y), F(3.7, y), 0.3, tone=2)
    k.line(F(1.4, -2.4), F(1.4, 1.2), 0.3, tone=2)
    k.limb(F(-0.8, 2.0), F(1.8, 1.4), [(0, 1.2 * b), (1, 1.0 * b)], z + 1.4, z + 1.6)
    k.done(0.3)


def rope(part, a, b, r=1.35, cell=0.67):
    d = b - a
    ln = math.hypot(*d); d = d / ln
    X, Y = part.cv.X - a[0], part.cv.Y - a[1]
    t, s = X * d[0] + Y * d[1], -X * d[1] + Y * d[0]
    on = (t > 0) & (t < ln) & (np.abs(s) < r)
    part.m[on] = BAND
    part.abs[on] = np.where((np.floor(t / cell) + np.floor((s + 9) / cell)) % 2 == 0, 3, 1)[on]


def torso(cv, spec, P, u, f, L, b, yaw, wind, phase, down, cx=1.3, back=None):
    """cx: 前の合わせ目の位置。back: 背中を見せるときの背骨の位置（None なら前）"""
    y = yaw
    cloth = spec.get("vest", GI)
    # 胴
    t = Part(cv, cloth)
    t.poly([P(-5.4 * b, -1), P(-5.3 * b, L * 0.3), P(-7.6 * b * y, L * 0.66), P(-8.0 * b * y, L * 0.86), P(-5.6 * b * y, L + 0.6),
            P(-2.2, L + 2.6), P(2.8, L + 2.4), P(5.6 * b * y, L + 0.4), P(7.4 * b * y, L * 0.84), P(7.0 * b * y, L * 0.64),
            P(5.2 * b, L * 0.3), P(5.2 * b, -1)], 0.0, 5.6, 6.0)
    top = L + 2.6
    if back is not None:                           # 背中: えりの後ろ、肩甲骨、背骨にそったしわ
        t.bump(P(back - 3.2, L * 0.72), 2.9, 3.4, 0, 1.3).bump(P(back + 3.2, L * 0.72), 2.9, 3.4, 0, 1.3)
        t.line(P(back - 3.0, top - 0.6), P(back + 3.0, top - 0.6), 0.9, mat=cloth, off=0.75)
        t.line(P(back - 3.2, top - 2.0), P(back + 3.2, top - 2.0), 0.33, mat=cloth, tone=1)
        t.fold(P(back, L * 0.92), P(back + 0.3, L * 0.14), 0.7, 1.2)
        for q in (-1, 1):
            t.fold(P(back + q * 5.6, L * 0.62), P(back + q * 1.0, L * 0.40), 0.7, 1.1)
            t.fold(P(back + q * 4.8, L * 0.34), P(back + q * 0.8, L * 0.18), 0.7, 1.1)
    elif spec["sleeves"]:
        v0 = L * 0.34
        op = [P(cx - 3.6, top), P(cx + 3.0, top), P(cx + 2.9, L * 0.86), P(cx + 0.4, v0), P(cx - 3.2, L * 0.86)]
        t.bump(P(cx - 1.9, L * 0.76), 3.0, 2.4, 0, 1.2).bump(P(cx + 2.2, L * 0.76), 2.4, 2.3, 0, 1.0)
        t.paint(op, mat=SKIN, off=-0.15)
        t.fold(P(cx + 0.3, top - 1), P(cx + 0.3, v0 + 1), 0.45, 1.0)
        t.fold(P(cx - 3.0, L * 0.64), P(cx + 2.4, L * 0.63), 0.5, 0.9)
        # えり
        for p, q in ((P(cx - 4.4, top), P(cx - 3.9, L * 0.84)), (P(cx - 3.9, L * 0.84), P(cx + 3.4, L * 0.12)),
                     (P(cx + 3.8, top - 0.4), P(cx + 3.6, L * 0.84)), (P(cx + 3.6, L * 0.84), P(cx + 0.9, v0 + 0.6))):
            t.line(p, q, 0.95, mat=cloth, off=0.75)
            o = (q - p) / max(1e-3, math.hypot(*(q - p)))
            o = np.array([-o[1], o[0]]) * 1.15
            t.line(p + o, q + o, 0.33, mat=cloth, tone=1)
        t.fold(P(-7 * b, L * 0.70), P(-2.8, L * 0.46), 0.75, 1.2)
        t.fold(P(-6 * b, L * 0.44), P(-1.0, L * 0.26), 0.75, 1.2)
        t.fold(P(-5 * b, L * 0.22), P(-0.6, L * 0.14), 0.6, 1.0)
        t.fold(P(6.4 * b, L * 0.54), P(3.0, L * 0.30), 0.7, 1.0)
    else:
        # 前の開いた袖なし: 胸と腹筋
        op = [P(cx - 4.6, top), P(cx + 3.6, top), P(cx + 4.7, L * 0.8), P(cx + 3.6, L * 0.4), P(cx + 2.6, 0), P(cx - 2.8, 0), P(cx - 4.2, L * 0.4), P(cx - 5.4, L * 0.8)]
        t.paint(op, mat=SKIN)
        t.bump(P(cx - 2.6, L * 0.78), 3.4, 2.9, 0, 2.2).bump(P(cx + 2.4, L * 0.78), 2.7, 2.7, 0, 1.9)
        t.fold(P(cx, L * 0.96), P(cx, 1), 0.45, 1.1)
        t.fold(P(cx - 5.2, L * 0.62), P(cx - 0.4, L * 0.60), 0.45, 1.2)
        t.fold(P(cx + 4.4, L * 0.62), P(cx + 0.4, L * 0.60), 0.45, 1.2)
        for k in (0.47, 0.33, 0.2):
            t.fold(P(cx - 2.4, L * k), P(cx + 2.1, L * k), 0.4, 1.0)
        for i in range(len(op) - 1):
            if i in (2, 3, 5, 6):
                t.line(op[i], op[i + 1], 0.4, mat=GI, tone=1)
                q = (op[i + 1] - op[i]); q = np.array([-q[1], q[0]]) / max(1e-3, math.hypot(*q))
                s = 1.0 if i < 4 else 1.0
                t.line(op[i] - q * s, op[i + 1] - q * s, 0.5, mat=GI, off=0.8)
        t.fold(P(-7 * b, L * 0.60), P(-5.0, L * 0.36), 0.6, 1.0)
    if spec.get("sash"):                           # 肩から斜めに掛けた市松の紐
        p, q = P(-3.9, L + 2.6), P(5.6, L * 0.30)
        if back is not None:
            p, q = P(back + 3.8, L + 2.4), P(-5.6, L * (0.30 - back * 0.03))
        o = Part(cv, BAND)
        o.limb(p, q, [(0, 1.4), (1, 1.4)], 8.6, 7.4, 0.35)
        rope(o, p, q)
        o.done(0.3)
    t.done(0.5, 1.1)
    if "vest" in spec:                            # 腰まわり: 上着の下にズボンの上端がのぞかないようにする
        s = Part(cv, cloth)
        s.poly([P(-5.8 * b, 2.6), P(-5.6 * b, 7.4), P(5.3 * b, 7.0), P(5.4 * b, 2.6)], 6.6, 1.6, 2.0)
        s.done(0.45)
    # 道着のすそ（帯の下）。重力で下がる
    hang = -u * 0.45 + down * 0.55
    hang = hang / math.hypot(*hang)
    s = Part(cv, cloth)
    w0 = 5.5 * b
    H = lambda fx, l: P(fx, 1.6) + hang * l + f * (fx * 0.10 * l / 3)
    s.poly([H(-w0, 0), H(w0, 0), H(w0 + 0.4, 6.2), H(2.6, 7.6), H(1.4, 4.6), H(-0.4, 8.0), H(-w0 - 0.6, 6.6)], *((7.4, 1.8, 2.4) if "vest" in spec else (3.6, 5.2, 4.5)))
    s.fold(H(-3.4, 1), H(-4.4, 6), 0.6, 1.1).fold(H(-1.2, 1), H(-1.6, 6.5), 0.6, 1.1).fold(H(3.0, 1), H(3.8, 5.5), 0.6, 1.0)
    s.done(0.45, 1.1)
    # 帯
    o = Part(cv, BELT)
    o.poly([P(-5.9 * b, 3.5), P(5.8 * b, 3.5), P(5.9 * b, 0.7), P(-6.0 * b, 0.7)], 5.6, 4.4, 3.2)
    o.line(P(-5.6 * b, 2.0), P(5.4 * b, 2.2), 0.28, tone=1)
    o.done(0.35)
    if back is not None:
        return
    kn = P(cx + 0.8, 1.9)
    o = Part(cv, BELT)
    for i, (dx, ln) in enumerate(((-1.7, 8.2), (2.0, 7.2))):
        sw = math.sin(phase + i * 1.3) * 0.9 - wind * 3.4
        a = kn + np.array([dx * 0.45, 0.8]); m = kn + np.array([dx + sw * 0.5, ln * 0.55]); e = kn + np.array([dx * 1.25 + sw * 1.5, ln * (1 - 0.25 * abs(wind))])
        o.chain([a, m, e], [1.1, 1.15, 1.25], 9.4, 0.6)
    o.poly([kn + (-2.0, -1.5), kn + (2.0, -1.7), kn + (2.2, 1.2), kn + (-1.8, 1.5)], 10.0, 2.0, 1.6)
    o.done(0.3)


_heads = {}


def stamp_angle(a):
    return 0.0 if abs(a) < math.radians(8) else a


def stamp(cv, spec, h, a, face):
    """手描きの頭（heads/<キャラ>_<表情>.png）を貼る。中心 STAMP_C が頭の関節。"""
    key = spec["name"] + "_" + face
    if key not in _heads:
        from palette import BASE
        im = np.array(Image.open(Path(__file__).parent / "heads" / (key + ".png")).convert("RGBA")).astype(int)
        pal = np.array(BASE[spec["name"]]).astype(int)
        i = ((im[:, :, None, :3] - pal[None, None, 1:, :3]) ** 2).sum(3).argmin(2) + 1
        _heads[key] = np.where(im[:, :, 3] >= 128, i, 0)
    tex = _heads[key]
    c, s = math.cos(-a), math.sin(-a)
    X, Y = (cv.X - h[0]) * S, (cv.Y - h[1]) * S
    tx = np.floor(X * c - Y * s + spec["stamp"][0]).astype(int)
    ty = np.floor(X * s + Y * c + spec["stamp"][1]).astype(int)
    on = (tx >= 0) & (ty >= 0) & (tx < tex.shape[1]) & (ty < tex.shape[0])
    v = np.where(on, tex[ty.clip(0, tex.shape[0] - 1), tx.clip(0, tex.shape[1] - 1)], 0)
    p = Part(cv, SKIN)
    p.box = [0, cv.shape[0], 0, cv.shape[1]]
    p.h[v > 0] = 7.5
    p.m[v > 0] = ((v - 1) // TONES)[v > 0]
    p.abs[v > 0] = ((v - 1) % TONES)[v > 0]
    p.done(0.2)


def ribbons(cv, k, a, wind, phase, back=None, z=4.6):
    """長い鉢巻の垂れ。結び目から後ろへ少し出て、重みで下へ垂れる。wind が強いほど後ろへ流れる。"""
    back = rot((-1, 0), a) if back is None else back
    w = min(1.0, abs(wind))
    n = 9
    for i, ln in enumerate((23.0, 17.5)):
        t = Part(cv, BAND)
        p = k + np.array([0, i * 0.9])
        pts = [p]
        for j in range(1, n):
            q = j / (n - 1)
            g = (0.20 + 0.18 * i) * (1 - q) + (0.92 + 0.08 * i) * q      # 0 = 後ろ、1 = 真下
            g = g * (1 - 0.62 * w) + math.sin(phase - j * 0.75 + i * 1.3) * 0.13 * (0.3 + q)
            d = back * (1 - g) + np.array([0.0, 1.0]) * g
            if p[1] > -2.0 and d[1] > 0 and z == 4.6:                                # 床に着いたら床にそう
                d = np.array([back[0] if abs(back[0]) > 0.2 else -1.0, 0.0])
            d = d / max(1e-6, math.hypot(*d))
            p = p + d * ln / (n - 1)
            pts.append(p)
        t.chain(pts, [0.8, 0.9, 1.0, 1.1, 1.25, 1.35, 1.4, 1.35, 1.2], z - i, 0.6)
        e = pts[-1] - pts[-2]; e = e / math.hypot(*e); m = np.array([-e[1], e[0]])
        t.cut(cv.mask([pts[-1] + e * 2.4 + m * 1.1, pts[-1] + e * 2.4 - m * 1.1, pts[-1] - e * 0.9]))   # 先は二股
        t.off += 0.1
        t.done(0.45, 0.6)


def head_(cv, spec, h, chest, u, face, wind, phase):
    # 顔の細部がコマごとに揺れないよう、頭の位置はドットの升目にそろえる
    h = np.array([cv.x0 + math.floor((h[0] - cv.x0) * S + 0.01) / S, cv.y0 + math.floor((h[1] - cv.y0) * S + 0.01) / S])
    d = h - chest
    a = math.atan2(d[1], d[0]) + math.pi / 2 - math.radians(14)
    if abs(a) < 1.0:
        a *= 0.7
    sc = spec.get("head", 1.0)
    F = lambda x, y: h + rot((x * sc, y * sc), a)
    # 首
    k = Part(cv, SKIN)
    k.limb(chest + u * -1.0, F(-0.6, 3.0), [(0, 3.9 * spec["bulk"]), (0.5, 3.0 * spec["bulk"]), (1, 2.9 * spec["bulk"])], 2.2, 2.2)
    k.fold(F(1.2, 5.5), chest + rot((1.4, -0.5), 0), 0.5, 1.0)
    k.off -= 0.35
    k.done(0.4)
    if spec.get("stamp"):
        if spec.get("ribbon", True):
            ribbons(cv, h + rot((-7.2, -0.5), stamp_angle(a)), stamp_angle(a), wind, phase)
        stamp(cv, spec, h, stamp_angle(a), face)
        return
    # 鉢巻のたなびき
    kx = F(-5.9, -1.4)
    back = rot((-1, 0), a * 0.5)
    t = Part(cv, BAND)
    for i in range(2):
        ln = 11.5 - i * 2.5
        pts = [kx]
        for j in range(1, 5):
            q = j / 4
            sag = (5.5 - 4.5 * wind + i * 2.6) * q * q + math.sin(phase + j * 1.4 + i) * 1.1 * q
            pts.append(kx + back * ln * q * (0.72 + 0.28 * wind) + np.array([0, sag]))
        t.chain(pts, [0.8, 1.2, 1.35, 1.3, 1.0], 1.0 + i, 0.7)
    t.done(0.3)
    # 顔
    k = Part(cv, SKIN)
    k.poly([F(-3.0, -5.0), F(3.4, -5.6), F(5.0, -3.6), F(5.1, -1.4), F(5.7, 0.2), F(6.5, 1.5), F(5.6, 2.3), F(5.7, 3.5), F(5.2, 4.4),
            F(4.9, 6.0), F(3.4, 6.8), F(1.2, 6.2), F(-1.6, 4.2), F(-3.0, 1.0)], 3.0, 5.0, 4.6)
    k.fold(F(-0.6, 2.2), F(2.0, 4.4), 0.8, 1.1)       # ほお
    k.paint([F(-3, 1.4), F(-0.4, 3.0), F(2.2, 5.4), F(3.6, 6.9), F(0, 7)], off=-0.9)
    k.line(F(5.0, 1.9), F(5.9, 2.1), 0.35, tone=1)    # 鼻の下
    k.line(F(4.5, -0.6), F(5.0, 1.0), 0.35, off=-0.9)
    # 目・まゆ
    if face == "hurt":
        k.line(F(1.3, 0.5), F(3.6, 1.1), 0.36, mat=MISC, tone=0)      # つぶった目
        k.line(F(1.0, -0.9), F(3.7, -1.2), 0.36, mat=HAIR, tone=1)
        k.paint([F(2.6, 3.2), F(5.4, 2.9), F(5.2, 5.0), F(3.2, 5.2)], mat=MISC, tone=1)
        k.line(F(3.0, 3.4), F(5.2, 3.2), 0.34, mat=MISC, tone=3)
    else:
        # 白目2ドット + 黒目1ドット、その上に1ドットのまゆ（間に肌を残す）
        k.paint([F(1.3, 0.4), F(3.3, 0.4), F(3.3, 1.5), F(1.6, 1.5)], mat=MISC, tone=3)
        k.paint([F(2.6, 0.3), F(3.35, 0.3), F(3.35, 1.6), F(2.6, 1.6)], mat=MISC, tone=0)
        k.line(F(1.0, -1.1), F(3.6, -0.45), 0.36, mat=HAIR, tone=1)
        k.line(F(4.95, 0.7), F(4.95, 1.1), 0.3, mat=MISC, tone=0)
        if face == "shout":
            k.paint([F(2.7, 3.0), F(5.5, 2.8), F(5.1, 5.1), F(3.2, 5.0)], mat=MISC, tone=1)
            k.line(F(3.0, 3.2), F(5.3, 3.0), 0.36, mat=MISC, tone=3)
        else:
            k.line(F(2.9, 4.0), F(5.4, 3.7), 0.36, tone=1)
    k.done(0.35, 0.9)
    # 耳
    e = Part(cv, SKIN)
    e.poly([F(-2.9, -1.0), F(-1.4, -1.4), F(-0.8, 0.0), F(-1.4, 2.2), F(-2.4, 2.0)], 6.8, 1.6, 1.0)
    e.line(F(-1.9, -0.3), F(-1.8, 1.0), 0.3, tone=1)
    e.done(0.2)
    # 髪
    g = Part(cv, HAIR)
    g.poly([F(-2.6, 1.6), F(-1.8, -1.0), F(-1.2, -2.4), F(4.6, -3.0), F(5.2, -4.4), F(3.8, -6.6), F(0.6, -7.9), F(-3.0, -7.4),
            F(-5.6, -5.2), F(-6.4, -1.8), F(-5.6, 1.6), F(-4.2, 3.6)], 3.4, 5.2, 4.6)
    for pts, z in spec["hair"]:
        g.poly([F(*p) for p in pts], z, 2.0, 1.4)
    for p, q in spec["strands"]:
        g.fold(F(*p), F(*q), 0.45, 1.2)
    g.done(0.35, 1.2)
    # 鉢巻
    o = Part(cv, BAND)
    o.poly([F(-6.3, -3.0), F(-1.0, -3.7), F(5.2, -4.8), F(5.4, -3.0), F(-0.8, -1.8), F(-6.2, -1.1)], 7.0, 2.6, 2.2)
    o.done(0.3)
    if spec["fringe"]:
        g = Part(cv, HAIR)
        for pts in spec["fringe"]:
            g.poly([F(*p) for p in pts], 9.2, 1.5, 1.2)
        g.done(0.3)
    o = Part(cv, BAND)
    o.poly([F(-7.0, -2.7), F(-5.6, -2.9), F(-5.4, -0.5), F(-6.8, -0.3)], 9.0, 1.4, 1.0)
    o.done(0.2)


REN = {
    "name": "ren", "bulk": 1.0, "head": 0.93, "sleeves": True, "wrist": False,
    "near_wrap": True, "sash": True,               # 手前の手首に赤い布、斜めの紐
    "stamp": (15, 15),                         # 頭は heads/ren_*.png。数字は絵の中での頭の関節の位置
}
TORA = {
    "name": "tora", "bulk": 1.13, "head": 0.93, "sleeves": True, "wrist": True,
    "vest": BAND,                                  # 袖なしの黒い上着（帯の下のすそも同じ色）
    "stripes": True,                               # 腕の虎じま
    "stamp": (17, 13), "ribbon": False,            # 頭は heads/tora_*.png。鉢巻なし
}
