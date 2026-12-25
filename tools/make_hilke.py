"""Maakt Hilke uit de vrije (CC0) MakeHuman-bestanden: lichaam, huid, ogen, haar, kleren en schoenen.
Nodig: bpy, numpy, pillow, een kopie van github.com/makehumancommunity/mpfb2 en de map `data` van MakeHuman 1.1.1
(Ubuntu-pakket makehuman-data).
Uitvoeren: python3 tools/make_hilke.py <map van mpfb2> <map data van MakeHuman> <werkmap voor texturen>"""
import sys, gzip, json, math, random, os
import numpy as np
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image, ImageDraw, ImageFilter

D = sys.argv[1] + "/src/mpfb/data/"; M = sys.argv[2] + "/"; T = sys.argv[3] + "/"
os.makedirs(T, exist_ok=True)
HEIGHT = 1.68
C = "expression/units/caucasian/"
A = "macrodetails/"
TARGETS = [(A + "caucasian-female-young", 1), (A + "universal-female-young-averagemuscle-averageweight", 1),
           (A + "proportions/female-young-averagemuscle-averageweight-idealproportions", .55),
           ("torso/torso-scale-horiz-decr", .30), ("torso/torso-vshape-decr", .35),
           ("buttocks/buttocks-volume-incr", .8), ("hip/hip-scale-horiz-incr", .30), ("hip/hip-scale-depth-incr", .15),
           ("legs/l-upperleg-fat-incr", .22), ("legs/r-upperleg-fat-incr", .22),
           ("head/head-oval", .5), ("eyes/l-eye-scale-incr", .30), ("eyes/r-eye-scale-incr", .30),
           ("nose/nose-scale-horiz-decr", .25), ("mouth/mouth-scale-horiz-incr", .12),
           (C + "mouth-corner-puller", .30), (C + "mouth-elevation", .10)]

# --- basismodel met texturecoordinaten
V, VT, F, FT = [], [], [], []
JV = {}; g = None
for l in open(D + "3dobjs/base.obj"):
    if l.startswith("v "): V.append([float(x) for x in l.split()[1:4]])
    elif l.startswith("vt "): VT.append([float(x) for x in l.split()[1:3]])
    elif l.startswith("g "): g = l[2:].strip()
    elif l.startswith("f "):
        p = [q.split("/") for q in l.split()[1:]]
        if "joint" in g: JV.setdefault(g, set()).update(int(q[0]) - 1 for q in p)
        elif g == "body": F.append([int(q[0]) - 1 for q in p]); FT.append([int(q[1]) - 1 for q in p])
V = np.array(V); VT = np.array(VT)
for t, w in TARGETS:
    f = D + "targets/" + t + ".target.gz"
    if not os.path.exists(f): print("ontbreekt:", t); continue
    for l in gzip.open(f, "rt"):
        if l[0] in "#\n": continue
        p = l.split(); V[int(p[0])] += w * np.array([float(x) for x in p[1:4]])
V[:, 1] -= V[:13380, 1].min(); V *= HEIGHT / V[:13380, 1].max() * 10


def bl(p):
    p = np.asarray(p, float) * .1
    return np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)


P = bl(V)
RIG = json.load(open(D + "rigs/standard/rig.game_engine.json")); RIG = RIG.get("bones", RIG)
W = [dict() for _ in V]
for b, l in json.load(open(D + "rigs/standard/weights.game_engine.json"))["weights"].items():
    for i, w in l:
        if b in RIG: W[i][b] = w
joint = {n: P[sorted(s)].mean(0) for n, s in JV.items()}

# --- skelet, met dezelfde namen als Pieter
bpy.ops.wm.read_factory_settings(use_empty=True)
arm = bpy.data.armatures.new("Skelet"); rig = bpy.data.objects.new("Hilke", arm); bpy.context.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")


def pt(e):
    s = e["strategy"]
    if s == "CUBE": return joint[e["cube_name"]]
    if s == "MEAN": return P[e["vertex_indices"]].mean(0)
    if s == "VERTEX": return P[e["vertex_index"]]
    return np.array(e["default_position"])


for n, b in RIG.items():
    e = arm.edit_bones.new(n); e.head = pt(b["head"]); e.tail = pt(b["tail"])
    if (e.tail - e.head).length < .005: e.tail = e.head + Vector((0, 0, .03))
    e.roll = b["roll"]
for n, b in RIG.items():
    if b["parent"]: arm.edit_bones[n].parent = arm.edit_bones[b["parent"]]
bpy.ops.object.mode_set(mode="OBJECT")
H = {n: np.array(arm.bones[n].head_local) for n in RIG}
eyeL, eyeR = P[14598:14670].mean(0), P[14670:14742].mean(0); eyez = eyeL[2]; neck = H["neck_01"][2]


# --- hulpjes
def material(name, tex, rough, alpha=False, normal=None):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; s = nt.nodes["Principled BSDF"]
    s.inputs["Roughness"].default_value = rough
    if tex:
        i = nt.nodes.new("ShaderNodeTexImage"); i.image = bpy.data.images.load(T + tex); nt.links.new(i.outputs[0], s.inputs["Base Color"])
        if alpha: nt.links.new(i.outputs[1], s.inputs["Alpha"])
    if normal:
        i = nt.nodes.new("ShaderNodeTexImage"); i.image = bpy.data.images.load(T + normal); i.image.colorspace_settings.name = "Non-Color"
        k = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(i.outputs[0], k.inputs["Color"]); nt.links.new(k.outputs[0], s.inputs["Normal"])
    return m


def add(name, verts, faces, uv, uvf, weights, mat, cols=None, subd=0):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in verts], [], [tuple(f) for f in faces]); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    u = me.uv_layers.new(name="UV"); u.data.foreach_set("uv", np.array([uv[i] for f in uvf for i in f], float).ravel())
    c = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    col = np.ones((len(verts), 4))
    if cols is not None: col[:, :3] = cols
    c.data.foreach_set("color", col.ravel()); me.color_attributes.active_color = c; me.color_attributes.render_color_index = 0
    gs = {}
    for i, w in enumerate(weights):
        for b, x in w.items():
            if x < .002: continue
            if b not in gs: gs[b] = o.vertex_groups.new(name=b)
            gs[b].add([i], x, "REPLACE")
    me.materials.append(mat); me.shade_smooth(); o.parent = rig
    if subd: o.modifiers.new("s", "SUBSURF").levels = subd
    o.modifiers.new("rig", "ARMATURE").object = rig
    return o


def soft(o, amount):
    """Laat haar het licht vangen als een bol in plaats van per lokje."""
    me = o.data; c = np.array([0, eyeL[1] + .085, 0.]); vs = np.array([v.co for v in me.vertices]); n = np.array([v.normal for v in me.vertices])
    b = vs - c; b[:, 2] = np.clip(vs[:, 2] - eyez - .01, 0, None); b /= np.linalg.norm(b, axis=1)[:, None]
    n = np.where((n * b).sum(1)[:, None] < 0, -n, n); q = n * (1 - amount) + b * amount; me.normals_split_custom_set_from_vertices((q / np.linalg.norm(q, axis=1)[:, None]).tolist())


def fitted(path):
    """Leest een kledingstuk van MakeHuman en past het op dit lichaam."""
    z = np.load(M + path + ".npz", allow_pickle=False); sc = {}; rows = []; gone = set(); part = None
    for l in open(M + path + ".mhclo"):
        p = l.split()
        if not p or p[0][0] == "#": continue
        if p[0] in ("x_scale", "y_scale", "z_scale"):
            k = "xyz".index(p[0][0]); sc[k] = abs(V[int(p[1])][k] - V[int(p[2])][k]) / float(p[3])
        elif p[0] == "verts": part = "v"
        elif p[0] == "delete_verts": part = "d"
        elif part == "v" and p[0].isdigit(): rows.append([float(x) for x in p] if len(p) > 1 else [int(p[0])] * 3 + [1, 0, 0, 0, 0, 0])
        elif part == "d":
            q = " ".join(p).split(); i = 0
            while i < len(q):
                if i + 2 < len(q) and q[i + 1] == "-": gone.update(range(int(q[i]), int(q[i + 2]) + 1)); i += 3
                else: gone.add(int(q[i])); i += 1
    r = np.array(rows); ix = r[:, :3].astype(int); w = r[:, 3:6]
    v = (V[ix] * w[:, :, None]).sum(1) + r[:, 6:9] * np.array([sc.get(k, 1.) for k in range(3)])
    we = []
    for a, b in zip(ix, np.clip(w, 0, None)):
        d = {}
        for i, x in zip(a, b):
            for n, y in W[i].items(): d[n] = d.get(n, 0) + x * y
        s = sum(d.values()) or 1; we.append({n: x / s for n, x in d.items()} if d else {"head": 1.})
    return bl(v), z["fvert"].tolist(), z["texco"], z["fuvs"].tolist(), we, gone


def lum(a): return a[..., 0] * .3 + a[..., 1] * .59 + a[..., 2] * .11
def load(p, size, mode="RGB"): return np.asarray(Image.open(M + p).convert(mode).resize((size, size), Image.LANCZOS), float) / 255
def save(a, name): Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8")).save(T + name, quality=90)


# --- kleren: okergeel shirt met een eigen print, donkere jeans
cl = "clothes/female_casualsuit01/female_casualsuit01"
Z = 1024
a = load(cl + "_diffuse.png", Z); ao = load(cl + "_ao.png", Z, "L")[..., None]
yy, xx = np.mgrid[0:Z, 0:Z] / Z
orange = np.clip((a[..., 0] - a[..., 2]) * 4, 0, 1)[..., None]
shirt = (yy < .43) | ((xx > .725) & (yy > .57) & (yy < .86) & ((xx > .765) | (yy > .60)))
f = a.copy()
box = (slice(int(.15 * Z), int(.32 * Z)), slice(int(.70 * Z), int(.875 * Z))); src = (box[0], slice(int(.22 * Z), int(.22 * Z) + box[1].stop - box[1].start))
f[box] = a[src]; orange[box] = 0  # het oude logo wordt gewone stof
l = lum(f); l = l / np.median(l[shirt & (lum(a) < .6)]); l = np.clip(l, .55, 1.35)[..., None]
trim = np.clip((.72 - l) * 6, 0, 1)
cloth = np.array([.66, .41, .13]) * l; cloth = cloth * (1 - trim) + np.array([.30, .15, .08]) * trim; cloth = cloth * (1 - orange) + np.array([.30, .15, .08]) * orange
# print: de Roque Nublo voor een lage zon
sun = Image.new("L", (400, 400), 0); d = ImageDraw.Draw(sun); d.ellipse((55, 25, 345, 315), fill=255)
for k in range(4): d.rectangle((0, 236 + k * 24, 400, 239 + k * 25), fill=0)
rock = Image.new("L", (400, 400), 0); d = ImageDraw.Draw(rock)
d.polygon([(20, 350), (60, 318), (112, 306), (150, 290), (168, 282), (172, 200), (164, 160), (180, 104), (206, 84), (232, 98), (240, 150), (234, 210), (242, 284),
           (276, 294), (282, 246), (296, 222), (312, 240), (316, 298), (352, 320), (384, 350)], fill=255)
for im, c in ((sun, (.88, .78, .58)), (rock, (.22, .10, .06))):
    pa = np.asarray(im.rotate(-90).resize((int(.125 * Z),) * 2, Image.LANCZOS), float)[..., None] / 255
    y0, x0 = int(.2325 * Z - pa.shape[0] / 2), int(.805 * Z - pa.shape[1] / 2); q = cloth[y0:y0 + pa.shape[0], x0:x0 + pa.shape[1]]
    q[:] = q * (1 - pa * .95) + np.array(c) * pa * .95
jean = lum(a)[..., None]; warm = np.clip((a[..., 0] - a[..., 2] - .02) * 5, 0, 1)[..., None]
jean = np.clip(jean * 1.05, 0, 1) ** 1.45 * np.array([.62, .80, 1.12]); jean = jean * (1 - warm) + a * .8 * warm
out = np.where(shirt[..., None], cloth, jean) * (.35 + .65 * ao)
save(out, "kleren.jpg")
n = load(cl + "_normal.png", Z); fine = np.random.default_rng(1).normal(0, .02, (Z, Z, 1)) * [1, 1, 0]; save(n + fine, "kleren_n.jpg")
v, fa, uv, uf, we, gone = fitted(cl)
ank = H["foot_l"][2]
for i, p in enumerate(v):
    if p[2] < ank + .20:  # pijp valt los over de schoen
        c = H["foot_l" if p[0] > 0 else "foot_r"]; o = p[:2] - c[:2]; v[i, :2] += o / np.linalg.norm(o) * .010 * min(1, (ank + .20 - p[2]) / .10)
add("Kleren", v, fa, uv, uf, we, material("stof", "kleren.jpg", .9, normal="kleren_n.jpg"), subd=1)

# --- schoenen: roomwit met roestbruin, zonder merk
sh = "clothes/shoes06/shoes06"
a = load(sh + "_diffuse.png", 512); yy, xx = np.mgrid[0:512, 0:512] / 512
im = Image.fromarray((a * 255).astype("uint8"))
for b, s in (((.42, .78, .55, .85), (.42, .70)), ((.46, .37, .57, .47), (.46, .28))):
    w = [int(x * 512) for x in b]; p = im.crop((int(s[0] * 512), int(s[1] * 512), int(s[0] * 512) + w[2] - w[0], int(s[1] * 512) + w[3] - w[1])); im.paste(p, w[:2])
a = np.asarray(im, float) / 255; blue = np.clip((a[..., 2] - a[..., 0]) * 4, 0, 1)[..., None]; k = lum(a)[..., None]
save((np.clip(k * 1.9 + .28, 0, .92) * np.array([1, .95, .87])) * blue + (k ** .8 * np.array([.85, .55, .36])) * (1 - blue), "schoen.jpg")
v, fa, uv, uf, we, g2 = fitted(sh); k = [i for i, f in enumerate(fa) if v[f][:, 2].mean() < ank + .035]; fa = [fa[i] for i in k]; uf = [uf[i] for i in k]; add("Schoenen", v, fa, uv, uf, we, material("schoen", "schoen.jpg", .7)); gone |= g2

# --- huid; het stuk van de kruin krijgt de kleur van het haar zodat er nooit een kale plek is
HAIR = np.array([.265, .165, .105])
keep = [i for i, f in enumerate(F) if not all(j in gone for j in f)]
ids = sorted({j for i in keep for j in F[i]}); mp = {a: b for b, a in enumerate(ids)}
S = 1024
im = Image.open(M + "skins/textures/young_lightskinned_female_diffuse2.png").convert("RGB").resize((S, S), Image.LANCZOS)
mask = Image.new("L", (S, S), 0); d = ImageDraw.Draw(mask)
for i in keep: d.polygon([(VT[j][0] * S, (1 - VT[j][1]) * S) for j in FT[i]], fill=255)
mask = np.asarray(mask.filter(ImageFilter.MaxFilter(9)), float)[..., None] / 255
a = np.asarray(im, float) / 255; mean = (a * mask).sum((0, 1)) / mask.sum(); k = lum(a)[..., None]
a = np.clip(a * [.86, .76, .68], 0, 1); save(a * mask + mean * (1 - mask), "huid.jpg")


def hairline(p):
    """0 = huid, 1 = haar. Volgt het voorhoofd, de slapen en de nek."""
    y = p[1] - eyeL[1]; x = abs(p[0])
    front = eyez + .073 - .9 * max(0, x - .035)                      # boven het voorhoofd, zakkend naar de slapen
    side = eyez + .035 - .55 * (y - .045)                             # achter de slaap
    back = eyez - .055
    line = front if y < .045 else (max(side, back) if y > .045 else front)
    return min(1, max(0, (p[2] - line) / .012 + .5))


hc = np.array([hairline(P[i]) for i in ids]); lin = lambda c: np.asarray(c, float) ** 2.2
cols = 1 - hc[:, None] * (1 - lin(HAIR * .8) / lin(mean))
add("Huid", P[ids], [[mp[j] for j in F[i]] for i in keep], VT, [FT[i] for i in keep], [W[i] for i in ids], material("huid", "huid.jpg", .52), np.clip(cols, 0, 1))

# --- ogen, wimpers en wenkbrauwen
im = Image.open(M + "eyes/materials/brown_eye.png").convert("RGB").resize((256, 256), Image.LANCZOS); a = np.asarray(im, float) / 255
iris = np.clip((a[..., 0] - a[..., 2] - .12) * 5, 0, 1)[..., None]; a = a * (1 - iris) + (a * np.array([.72, 1.7, 1.5]) + np.array([.05, .035, .02])) * iris; save(a, "oog.jpg")
v, fa, uv, uf, we, _ = fitted("eyes/high-poly/high-poly"); k = [i for i, f in enumerate(uf) if not (uv[f][:, 0].mean() > .86 and uv[f][:, 1].mean() < .14)]; fa = [fa[i] for i in k]; uf = [uf[i] for i in k]; add("Oog", v, fa, uv, uf, [{"head": 1.}] * len(v), material("oog", "oog.jpg", .22))
for n, p, c in (("Wimpers", "eyelashes/eyelashes02/eyelashes02", (.05, .035, .03)), ("Wenkbrauwen", "eyebrows/eyebrow010/eyebrow010", (.20, .12, .075))):
    a = np.asarray(Image.open(M + p + ".png").convert("RGBA").resize((256, 256), Image.LANCZOS), float) / 255; a[..., :3] = c; a[..., 3] = np.clip(a[..., 3] * 1.3, 0, 1); save(a, n.lower() + ".png")
    v, fa, uv, uf, we, _ = fitted(p); add(n, v, fa, uv, uf, [{"head": 1.}] * len(v), material("wimper", n.lower() + ".png", .8, True))

# --- haar: lang en golvend, plus een pony van losse lokken
a = load("hair/long01/long01_diffuse.png", Z, "RGBA"); al = a[..., 3:]; k = lum(a)[..., None]
row = (k * al).sum(1, keepdims=True) / (al.sum(1, keepdims=True) + 1e-6)
row = np.convolve(np.pad(row[:, 0, 0], 20, "edge"), np.ones(41) / 41, "valid")[:, None, None]
yy = np.mgrid[0:Z, 0:Z][0][..., None] / Z
tone = np.array([.265, .165, .105]) + np.array([.12, .075, .04]) * np.clip((yy - .35) / .5, 0, 1)
col = (k * al).sum(0, keepdims=True) / (al.sum(0, keepdims=True) + 1e-6)
col = np.convolve(np.pad(col[0, :, 0], 12, "edge"), np.ones(25) / 25, "valid")[None, :, None]; col = col / (k * al).sum() * al.sum()
gloss = np.clip(k / (row + .02) / np.clip(col, .4, 2.5) ** .8, .35, 1.7)
gloss = gloss * np.clip(al * 2 - .6, 0, 1) + 1 - np.clip(al * 2 - .6, 0, 1)  # geen zwarte rand rond doorzichtige lokken
save(np.concatenate([np.broadcast_to(tone, a[..., :3].shape) * gloss ** .85, al], -1), "haar.png")
hm = material("haar", "haar.png", .58, True)
v, fa, uv, uf, we, _ = fitted("hair/long01/long01")


def hairweights(v):
    r = []
    for p in v:
        low = min(1, max(0, (neck + .07 - p[2]) / .14)); r.append({"head": 1 - low * .8, "spine_03": low * .8} if low > 0 else {"head": 1.})
    return r


low = neck - .01; v[:, 2] = np.where(v[:, 2] < low, low + (v[:, 2] - low) * .60, v[:, 2])  # tot halverwege de rug
wave = np.clip((eyez - .02 - v[:, 2]) / .25, 0, 1)
v[:, 1] += np.sin(v[:, 2] * 38 + v[:, 0] * 14) * .009 * wave; v[:, 0] += np.sin(v[:, 2] * 34 + v[:, 1] * 20) * .009 * wave
soft(add("Haar", v, fa, uv, uf, hairweights(v), hm), .7)

tree = BVHTree.FromPolygons([tuple(p) for p in P[:13380]], F); rnd = random.Random(4)
hairtree = BVHTree.FromPolygons([tuple(p) for p in v], fa); mid = np.array([0, eyeL[1] + .08, eyez + .03])


def above(p, gap):
    """Legt een punt op `gap` van de gewone haarlaag (negatief is eronder)."""
    d = p - mid; r = np.linalg.norm(d); d /= r; far = 0; o = mid.copy()
    for _ in range(12):
        co, _n, _i, t = hairtree.ray_cast(Vector(o), Vector(d))
        if co is None: break
        far = np.linalg.norm(np.array(co) - mid); o = np.array(co) + d * .0004
    if not far or far > r + .03: return p
    return mid + d * (max(r, far + gap) if gap > 0 else far + gap)


# haarlijnen voor de pony: fijne strengen met rafelige punten
g_ = np.random.default_rng(7); pw, ph_ = 512, 256; band = np.zeros(pw); tip = np.zeros(pw)
for n_, amp in ((14, .30), (45, .35), (130, .35), (400, .30)): band += amp * np.interp(np.linspace(0, n_, pw), np.arange(n_ + 1), g_.uniform(-1, 1, n_ + 1))
for n_, amp in ((22, .05), (90, .06), (300, .05)): tip += amp * np.interp(np.linspace(0, n_, pw), np.arange(n_ + 1), g_.uniform(0, 1, n_ + 1))
yy = np.linspace(0, 1, ph_)[:, None]; k = 1 + band[None] * (.30 + .12 * np.sin(yy * 5 + band[None] * 3)); k *= .88 + .16 * np.sin(np.pi * np.clip(yy * 1.15, 0, 1))
save(np.concatenate([np.array([.265, .165, .105]) * k[..., None], np.clip((1 - tip[None] - yy) / .035, 0, 1)[..., None]], -1), "pony.png")

# de pony: twee doorlopende lagen, aan de randen onder het andere haar geschoven
fv, ff, fu, fc = [], [], [], []
COLS, ROWS = 45, 18
for layer in range(2):
    grid = np.zeros((COLS, ROWS, 3)); ph = rnd.random() * 9
    for i in range(COLS):
        a_ = i / (COLS - 1) * 2 - 1; x = .074 * a_
        co, no, _, _ = tree.find_nearest(Vector((x * .5, eyeL[1] + .058, eyez + .15))); p = np.array(co) + np.array(no) * .006
        d_ = np.array([x * .35, -1., 0]); path = [p]; end = eyez + .027 - .020 - .20 * max(0, abs(x) - .045) + .0025 * math.sin(i * 1.9 + ph) + .002 * math.sin(i * .7 + ph) + .003 * layer
        for _ in range(60):
            d_ = d_ * .85 + np.array([(x * 1.02 - p[0]) * 5, -.16, -1.]) * .15; d_ /= np.linalg.norm(d_); p = p + d_ * .004
            co, no, _, _ = tree.find_nearest(Vector(p)); co, no = np.array(co), np.array(no); gap = .008 - .003 * layer
            if (p - co) @ no < gap: p = co + no * gap
            path.append(p)
            if p[2] < end: break
        path = np.array(path); le = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
        grid[i] = np.stack([np.interp(np.linspace(0, le[-1], ROWS), le, path[:, k_]) for k_ in range(3)], -1)
    for i in range(COLS):
        for k_ in range(ROWS):
            e_ = min(1, (1 - abs(i / (COLS - 1) * 2 - 1)) / .16, k_ / 4); grid[i, k_] = above(grid[i, k_], -.004 + (.0088 - .0035 * layer) * e_)
    for _ in range(6):
        g_ = grid.copy(); g_[1:-1] = (grid[:-2] + 2 * grid[1:-1] + grid[2:]) / 4; g_[:, 1:-1] = (g_[:, :-2] + 2 * g_[:, 1:-1] + g_[:, 2:]) / 4; grid = g_
    b0 = len(fv); u0, u1 = ((0, 1), (.93, .07))[layer]
    for i in range(COLS):
        for k_ in range(ROWS): t = k_ / (ROWS - 1); fv.append(grid[i, k_]); fu.append((u0 + (u1 - u0) * i / (COLS - 1), 1 - t)); fc.append(np.ones(3) * (1 - .25 * layer) * (.86 + .14 * min(1, t * 3)))
    for i in range(COLS - 1):
        for k_ in range(ROWS - 1): q = b0 + i * ROWS + k_; ff.append((q, q + 1, q + ROWS + 1, q + ROWS))
q = np.cross(np.array(fv[ff[0][1]]) - fv[ff[0][0]], np.array(fv[ff[0][3]]) - fv[ff[0][0]])
if q @ (np.array(fv[ff[0][0]]) - np.array([0, eyeL[1] + .08, eyez])) < 0: ff = [f[::-1] for f in ff]
soft(add("Pony", fv, ff, fu, ff, [{"head": 1.}] * len(fv), material("pony", "pony.png", .58, True), np.clip(fc, 0, 1)), .6)

# --- bril
gv, gf = [], []


def tube(path, r, closed):
    b0 = len(gv); n = len(path)
    for i, p in enumerate(path):
        a = path[(i + 1) % n if closed else min(i + 1, n - 1)] - path[i - 1 if closed or i else 0]; a /= np.linalg.norm(a); u = np.cross(a, [0, .3, 1.]); u /= np.linalg.norm(u); w = np.cross(a, u)
        for j in range(8): t = j / 8 * 2 * math.pi; gv.append(p + (u * math.cos(t) + w * math.sin(t)) * r)
    for i in range(n if closed else n - 1):
        for j in range(8): k, m = b0 + i * 8, b0 + (i + 1) % n * 8; gf.append((k + j, k + (j + 1) % 8, m + (j + 1) % 8, m + j))


B = P[:13380]; fy = B[(np.abs(B[:, 0]) < .012) & (abs(B[:, 2] - eyez + .012) < .01)][:, 1].min() + .008
ear = B[(B[:, 0] > .06) & (abs(B[:, 2] - eyez) < .03)]; ex = np.sort(ear[:, 0])[-1]; ey = ear[ear[:, 0].argmax()][1]
for e in (eyeL, eyeR):
    s = 1 if e[0] > 0 else -1; ring = []
    for i in range(40):
        t = 2 * math.pi * i / 40; cx, sz = math.cos(t), math.sin(t); r = (abs(cx) ** 2.7 + abs(sz) ** 2.7) ** (-1 / 2.7)
        x = e[0] + s * .001 + cx * r * .0245; ring.append(np.array([x, fy + max(0, abs(x) - .02) ** 2 * 5, e[2] - .003 + sz * r * .0205]))
    tube(ring, .0015, True); o = np.array([e[0] + s * .0255, fy + .011, e[2] + .007])
    tube([o, o + np.array([s * .009, .012, 0]), np.array([s * (ex - .008), ey - .04, e[2] + .009]), np.array([s * (ex - .006), ey, e[2] + .006]), np.array([s * (ex - .010), ey + .016, e[2] - .018])], .0014, False)
tube([np.array([eyeL[0] - .0235, fy, eyez + .002]), np.array([0, fy - .004, eyez + .006]), np.array([eyeR[0] + .0235, fy, eyez + .002])], .0014, False)
add("Bril", gv, gf, [(0, 0)] * len(gv), gf, [{"head": 1.}] * len(gv), material("bril", None, .25), np.ones((len(gv), 3)) * [.016, .012, .012])

# --- horloge om de linkerpols
wr = H["hand_l"] + (H["lowerarm_l"] - H["hand_l"]) * .10; ax = H["hand_l"] - H["lowerarm_l"]; ax /= np.linalg.norm(ax)
e1 = np.cross(ax, [0, 1., 0]); e1 /= np.linalg.norm(e1); e1 *= np.sign(e1[2]); e2 = np.cross(ax, e1)
hv, hf, hcol = [], [], []
arm_i = [i for i in range(13380) if abs((P[i] - wr) @ ax) < .012 and np.linalg.norm(P[i] - wr) < .06]; q = P[arm_i] - wr; an = np.arctan2(q @ e2, q @ e1); ra = np.hypot(q @ e1, q @ e2)
K = 28
for k in range(K):
    t = 2 * math.pi * k / K; dd = np.abs((an - t + math.pi) % (2 * math.pi) - math.pi); r_ = ra[dd < .5].max() + .0015; o_ = e1 * math.cos(t) + e2 * math.sin(t)
    for u, h in ((-.0075, 0), (-.007, .002), (.007, .002), (.0075, 0)): hv.append(wr + o_ * (r_ + h) + ax * u); hcol.append((.10, .035, .015))
for k in range(K):
    for u in range(3): a_, b_ = k * 4 + u, (k + 1) % K * 4 + u; hf.append((a_, a_ + 1, b_ + 1, b_))
r0 = ra[np.abs(an) < .5].max() + .003
for rr, h, c in ((.0145, 0, (.5, .38, .2)), (.0145, .0045, (.6, .46, .25)), (.0118, .0052, (.6, .46, .25)), (.0115, .0045, (.75, .72, .65)), (.0001, .0045, (.75, .72, .65))):
    for k in range(20): t = 2 * math.pi * k / 20; hv.append(wr + e1 * (r0 + h) + (e2 * math.cos(t) + ax * math.sin(t)) * rr); hcol.append(c)
for j in range(4):
    for k in range(20): a_ = K * 4 + j * 20; hf.append((a_ + k, a_ + (k + 1) % 20, a_ + 20 + (k + 1) % 20, a_ + 20 + k))
add("Horloge", hv, hf, [(0, 0)] * len(hv), hf, [{"lowerarm_l": .5, "hand_l": .5}] * len(hv), material("horloge", None, .35), np.array(hcol))

# --- samenvoegen en bewaren
bpy.context.evaluated_depsgraph_get()
obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for o in obs:
    for m in list(o.modifiers):
        if m.type != "ARMATURE":
            bpy.context.view_layer.objects.active = o
            with bpy.context.temp_override(object=o, active_object=o): bpy.ops.object.modifier_apply(modifier=m.name)
bpy.ops.object.select_all(action="DESELECT")
bang = bpy.data.objects["Pony"]; obs.remove(bang)  # apart, want losse lokken mogen geen schaduw op elkaar werpen
for o in obs: o.select_set(True)
bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); obs[0].name = "HilkeLichaam"; obs[0].data.shade_smooth()
print("Hilke driehoeken", sum(len(p.vertices) - 2 for p in obs[0].data.polygons), "hoogte", P[:13380, 2].max())
bpy.ops.export_scene.gltf(filepath="models/hilke.glb", export_format="GLB", export_yup=True, export_animations=False, export_vertex_color="ACTIVE",
                          export_all_vertex_colors=False, export_skins=True, export_image_format="AUTO", export_tangents=False)
