"""Gemeenschappelijk gereedschap voor make_hilke.py en make_pieter.py: bouwt een mens uit de vrije (CC0) MakeHuman-bestanden.
Nodig: bpy, numpy, pillow, een kopie van github.com/makehumancommunity/mpfb2 en de map `data` van MakeHuman 1.1.1
(Ubuntu-pakket makehuman-data).
Gebruik: import people_kit; people_kit.start(...); from people_kit import *"""
import sys, gzip, json, math, random, os
import numpy as np
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image, ImageDraw, ImageFilter

D = sys.argv[1] + "/src/mpfb/data/"; M = sys.argv[2] + "/"; T = sys.argv[3] + "/"
os.makedirs(T, exist_ok=True)
NAME = ""


def start(name, targets, height):
    """Vormt het lichaam en maakt het skelet, met voor iedereen dezelfde botnamen."""
    global NAME, V, VT, F, FT, P, RIG, W, H, rig, eyeL, eyeR, eyez, neck
    NAME = name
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
    for t, w in targets:
        f = D + "targets/" + t + ".target.gz"
        if not os.path.exists(f): print("ontbreekt:", t); continue
        for l in gzip.open(f, "rt"):
            if l[0] in "#\n": continue
            p = l.split(); V[int(p[0])] += w * np.array([float(x) for x in p[1:4]])
    V[:, 1] -= V[:13380, 1].min(); V *= height / V[:13380, 1].max() * 10
    P = bl(V)
    RIG = json.load(open(D + "rigs/standard/rig.game_engine.json")); RIG = RIG.get("bones", RIG)
    W = [dict() for _ in V]
    for b, l in json.load(open(D + "rigs/standard/weights.game_engine.json"))["weights"].items():
        for i, w in l:
            if b in RIG: W[i][b] = w
    joint = {n: P[sorted(s)].mean(0) for n, s in JV.items()}

    # --- skelet, met dezelfde namen als Pieter
    bpy.ops.wm.read_factory_settings(use_empty=True)
    arm = bpy.data.armatures.new("Skelet"); rig = bpy.data.objects.new(name, arm); bpy.context.collection.objects.link(rig)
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


def bl(p):
    p = np.asarray(p, float) * .1
    return np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)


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


def skin(texture, tint, gone, hairline, hair, beard=None, sink=0.):
    """Huid met textuur. `gone` zijn punten onder de kleren; de kruin krijgt de kleur van het haar zodat er nooit een
    kale plek is. `beard` geeft per punt hoeveel stoppels er staan, van 0 tot 1.
    `sink` duwt de hoofdhuid onder kort haar wat naar binnen."""
    keep = [i for i, f in enumerate(F) if not all(j in gone for j in f)]
    ids = sorted({j for i in keep for j in F[i]}); mp = {a: b for b, a in enumerate(ids)}
    S = 1024
    im = Image.open(M + "skins/textures/" + texture).convert("RGB").resize((S, S), Image.LANCZOS)
    mask = Image.new("L", (S, S), 0); d = ImageDraw.Draw(mask)
    for i in keep: d.polygon([(VT[j][0] * S, (1 - VT[j][1]) * S) for j in FT[i]], fill=255)
    mask = np.asarray(mask.filter(ImageFilter.MaxFilter(9)), float)[..., None] / 255
    a = np.asarray(im, float) / 255; mean = (a * mask).sum((0, 1)) / mask.sum()
    a = np.clip(a * tint, 0, 1)
    if beard:
        face = Image.new("L", (S, S), 0); d = ImageDraw.Draw(face)
        for i in keep:
            w = np.mean([beard(P[j]) for j in F[i]])
            if w > .01: d.polygon([(VT[j][0] * S, (1 - VT[j][1]) * S) for j in FT[i]], fill=int(w * 255))
        b = np.asarray(face.filter(ImageFilter.GaussianBlur(5)), float)[..., None] / 255; n = np.random.default_rng(2).random((S, S, 1))
        b = b * (.35 + .65 * (n > .45)); a = a * (1 - b * .48) + hair * .6 * b * .48
    save(a * mask + mean * (1 - mask), "huid.jpg")
    hc = np.array([hairline(P[i]) for i in ids])[:, None]; lin = lambda c: np.asarray(c, float) ** 2.2
    cols = 1 - hc * (1 - lin(hair * .8) / lin(mean))
    c0 = np.array([0, eyeL[1] + .08, eyez + .02]); q = P[ids]; b = (q - c0) / np.linalg.norm(q - c0, axis=1)[:, None]
    add("Huid", q - b * hc * sink * np.clip((eyez + .085 - q[:, 2:]) / .03, 0, 1), [[mp[j] for j in F[i]] for i in keep], VT, [FT[i] for i in keep], [W[i] for i in ids], material("huid", "huid.jpg", .52), np.clip(cols, 0, 1))


def eyes(lashes, brows, brow_color):
    """Ogen, wimpers en wenkbrauwen."""
    im = Image.open(M + "eyes/materials/brown_eye.png").convert("RGB").resize((256, 256), Image.LANCZOS); a = np.asarray(im, float) / 255
    iris = np.clip((a[..., 0] - a[..., 2] - .12) * 5, 0, 1)[..., None]; a = a * (1 - iris) + (a * np.array([.72, 1.7, 1.5]) + np.array([.05, .035, .02])) * iris; save(a, "oog.jpg")
    v, fa, uv, uf, we, _ = fitted("eyes/high-poly/high-poly"); k = [i for i, f in enumerate(uf) if not (uv[f][:, 0].mean() > .86 and uv[f][:, 1].mean() < .14)]; fa = [fa[i] for i in k]; uf = [uf[i] for i in k]; add("Oog", v, fa, uv, uf, [{"head": 1.}] * len(v), material("oog", "oog.jpg", .22))
    for n, p, c in (("Wimpers", f"eyelashes/{lashes}/{lashes}", (.05, .035, .03)), ("Wenkbrauwen", f"eyebrows/{brows}/{brows}", brow_color)):
        a = np.asarray(Image.open(M + p + ".png").convert("RGBA").resize((256, 256), Image.LANCZOS), float) / 255; a[..., :3] = c; a[..., 3] = np.clip(a[..., 3] * 1.3, 0, 1); save(a, n.lower() + ".png")
        v, fa, uv, uf, we, _ = fitted(p); add(n, v, fa, uv, uf, [{"head": 1.}] * len(v), material("wimper", n.lower() + ".png", .8, True))


def watch(strap, case=(.6, .46, .25), dial=(.75, .72, .65), size=1.):
    """Horloge om de linkerpols."""
    wr = H["hand_l"] + (H["lowerarm_l"] - H["hand_l"]) * .10; ax = H["hand_l"] - H["lowerarm_l"]; ax /= np.linalg.norm(ax)
    e1 = np.cross(ax, [0, 1., 0]); e1 /= np.linalg.norm(e1); e1 *= np.sign(e1[2]); e2 = np.cross(ax, e1)
    hv, hf, hcol = [], [], []
    arm_i = [i for i in range(13380) if abs((P[i] - wr) @ ax) < .012 and np.linalg.norm(P[i] - wr) < .06]; q = P[arm_i] - wr; an = np.arctan2(q @ e2, q @ e1); ra = np.hypot(q @ e1, q @ e2)
    K = 28
    for k in range(K):
        t = 2 * math.pi * k / K; dd = np.abs((an - t + math.pi) % (2 * math.pi) - math.pi); r_ = ra[dd < .5].max() + .0015; o_ = e1 * math.cos(t) + e2 * math.sin(t)
        for u, h in ((-.0075, 0), (-.007, .002), (.007, .002), (.0075, 0)): hv.append(wr + o_ * (r_ + h) + ax * u * size); hcol.append(strap)
    for k in range(K):
        for u in range(3): a_, b_ = k * 4 + u, (k + 1) % K * 4 + u; hf.append((a_, a_ + 1, b_ + 1, b_))
    r0 = ra[np.abs(an) < .5].max() + .003
    for rr, h, c in ((.0145, 0, case), (.0145, .0045, case), (.0118, .0052, case), (.0115, .0045, dial), (.0001, .0045, dial)):
        for k in range(20): t = 2 * math.pi * k / 20; hv.append(wr + e1 * (r0 + h) + (e2 * math.cos(t) + ax * math.sin(t)) * rr * size); hcol.append(c)
    for j in range(4):
        for k in range(20): a_ = K * 4 + j * 20; hf.append((a_ + k, a_ + (k + 1) % 20, a_ + 20 + (k + 1) % 20, a_ + 20 + k))
    add("Horloge", hv, hf, [(0, 0)] * len(hv), hf, [{"lowerarm_l": .5, "hand_l": .5}] * len(hv), material("horloge", None, .35), np.array(hcol))


def finish(apart=()):
    """Voegt alles samen en bewaart het. `apart` zijn delen die los blijven, want losse lokken mogen geen schaduw op elkaar werpen."""
    bpy.context.evaluated_depsgraph_get()
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in obs:
        for m in list(o.modifiers):
            if m.type != "ARMATURE":
                bpy.context.view_layer.objects.active = o
                with bpy.context.temp_override(object=o, active_object=o): bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action="DESELECT")
    obs = [o for o in obs if o.name not in apart]
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); obs[0].name = NAME + "Lichaam"; obs[0].data.shade_smooth()
    print(NAME, "driehoeken", sum(len(p.vertices) - 2 for p in obs[0].data.polygons), "hoogte", P[:13380, 2].max())
    bpy.ops.export_scene.gltf(filepath=f"models/{NAME.lower()}.glb", export_format="GLB", export_yup=True, export_animations=False, export_vertex_color="ACTIVE",
                              export_all_vertex_colors=False, export_skins=True, export_image_format="AUTO", export_tangents=False)
