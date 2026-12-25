"""Maakt Pieter en Hilke uit het vrije (CC0) MakeHuman-basismodel.
Nodig: bpy, numpy, scipy en een kopie van github.com/makehumancommunity/mpfb2.
Uitvoeren: python3 tools/make_people.py <map van mpfb2>"""
import sys, gzip, json, math, random
import numpy as np
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy.spatial import ConvexHull

D = sys.argv[1] + "/src/mpfb/data/"
V0, F, G = [], [], []
g = None
for l in open(D + "3dobjs/base.obj"):
    if l.startswith("v "): V0.append([float(x) for x in l.split()[1:4]])
    elif l.startswith("g "): g = l[2:].strip()
    elif l.startswith("f ") and "joint" not in g: F.append([int(p.split("/")[0]) - 1 for p in l.split()[1:]]); G.append(g)
V0 = np.array(V0); G = np.array(G)
RIG = json.load(open(D + "rigs/standard/rig.game_engine.json")); RIG = RIG.get("bones", RIG)
WEI = json.load(open(D + "rigs/standard/weights.game_engine.json"))["weights"]
JV = {}
g = None; f = []
for l in open(D + "3dobjs/base.obj"):
    if l.startswith("g "): g = l[2:].strip()
    elif l.startswith("f ") and "joint" in g: JV.setdefault(g, set()).update(int(p.split("/")[0]) - 1 for p in l.split()[1:])


def target(V, name, w):
    for l in gzip.open(D + "targets/" + name + ".target.gz", "rt"):
        if l[0] in "#\n": continue
        p = l.split(); V[int(p[0])] += w * np.array([float(x) for x in p[1:4]])


def bl(p):
    """Van MakeHuman (y omhoog, dm) naar Blender (z omhoog, m)."""
    p = np.asarray(p, float) * .1
    return np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)


def person(name, targets, look):
    random.seed(3); rnd = random.Random(8)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    V = V0.copy()
    for t, w in targets: target(V, t, w)
    V[:, 1] -= V[:13380, 1].min()
    k = look["height"] / V[:13380, 1].max() * 10; V *= k
    P = bl(V)
    top = P[:13380, 2].max()
    joint = {n: P[sorted(s)].mean(0) for n, s in JV.items()}
    # --- skelet
    arm = bpy.data.armatures.new("Skelet"); rig = bpy.data.objects.new(name, arm); bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")
    def pt(e):
        if e["strategy"] == "CUBE": return joint[e["cube_name"]]
        if e["strategy"] == "MEAN": return P[e["vertex_indices"]].mean(0)
        if e["strategy"] == "VERTEX": return P[e["vertex_index"]]
        return np.array(e["default_position"])
    for n, b in RIG.items():
        e = arm.edit_bones.new(n); e.head = pt(b["head"]); e.tail = pt(b["tail"])
        if (e.tail - e.head).length < .005: e.tail = e.head + Vector((0, 0, .03))
        e.roll = b["roll"]
    for n, b in RIG.items():
        if b["parent"]: arm.edit_bones[n].parent = arm.edit_bones[b["parent"]]
    bpy.ops.object.mode_set(mode="OBJECT")
    H = {n: np.array(arm.bones[n].head_local) for n in RIG}
    W = [dict() for _ in V]
    for b, l in WEI.items():
        for i, w in l:
            if b in RIG: W[i][b] = w
    mats = {}
    def mat(n, rough, metal=0.):
        if n not in mats:
            m = bpy.data.materials.new(n); m.use_nodes = True; s = m.node_tree.nodes["Principled BSDF"]
            s.inputs["Roughness"].default_value = rough; s.inputs["Metallic"].default_value = metal
            a = m.node_tree.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Col"; m.node_tree.links.new(a.outputs[0], s.inputs["Base Color"]); mats[n] = m
        return mats[n]
    def add(n, verts, faces, cols, weights, material, subd=0):
        me = bpy.data.meshes.new(n); me.from_pydata([tuple(p) for p in verts], [], [tuple(f) for f in faces]); me.update()
        o = bpy.data.objects.new(n, me); bpy.context.collection.objects.link(o)
        c = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); c.data.foreach_set("color", np.c_[np.asarray(cols, float).reshape(-1, 3), np.ones(len(verts))].ravel())
        me.color_attributes.active_color = c; me.color_attributes.render_color_index = 0
        gs = {}
        for i, w in enumerate(weights):
            for b, x in w.items():
                if b not in gs: gs[b] = o.vertex_groups.new(name=b)
                gs[b].add([i], x, "REPLACE")
        me.materials.append(material); me.shade_smooth(); o.parent = rig
        if subd: s = o.modifiers.new("s", "SUBSURF"); s.levels = subd
        m = o.modifiers.new("rig", "ARMATURE"); m.object = rig
        return o
    def sub(faces, off=0., colf=None, fold=0., vv=None):
        ids = sorted({i for f in faces for i in f}); mp = {a: b for b, a in enumerate(ids)}; q = P[ids].copy(); ff = [[mp[i] for i in f] for f in faces]
        n = np.zeros_like(q)
        for f in ff:
            a, b, c = q[f[0]], q[f[1]], q[f[2]]; m = np.cross(b - a, c - a)
            for i in f: n[i] += m
        n /= np.linalg.norm(n, axis=1)[:, None] + 1e-12
        q0 = q.copy(); q += n * off if np.isscalar(off) else n * off(q)[:, None]
        if fold: q += n * (fold * (np.sin(q0[:, 2] * 95 + q0[:, 0] * 40) * np.sin(q0[:, 0] * 60 + q0[:, 1] * 70)))[:, None]
        return q, ff, [colf(p) for p in q0], [W[i] for i in ids], n
    cen = lambda f: P[f].mean(0)
    body = [f for f, g in zip(F, G) if g == "body"]; tights = [f for f, g in zip(F, G) if g == "helper-tights"]
    wrist = abs(H["hand_l"][0]); neck = H["neck_01"][2]; waist = H["spine_01"][2] + look["waist"]; ank = H["foot_l"][2]
    eyeL, eyeR = P[14598:14670].mean(0), P[14670:14742].mean(0); eyez = eyeL[2]
    # --- huid: hoofd, hals en handen
    skin = np.array(look["skin"]); lips = np.array(look["lips"])
    mouth = np.array([0, P[:13380][np.abs(P[:13380, 0]) < .01][:, 1].min(), eyez - .067])
    def headcol(p):
        c = skin.copy(); f = p[1] < eyeL[1] + .03
        if p[2] > neck:
            ck = math.exp(-((abs(p[0]) - .042) ** 2 + (p[2] - eyez + .038) ** 2) / .0004) if f else 0
            c = c * (1 - .16 * ck) + np.array([.62, .24, .18]) * .16 * ck
            for e in (eyeL, eyeR):
                d = math.hypot(p[0] - e[0], (p[2] - e[2]) * 1.3); c = c * (1 - .28 * math.exp(-(d / .013) ** 2) * f)
            m = math.exp(-((p[0] / .023) ** 4 + ((p[2] - lipz) / .0085) ** 4)) if f else 0
            c = c * (1 - m) + lips * m
            if look["stubble"] and f: s = math.exp(-((p[2] - lipz + .018) / .03) ** 2) * (1 - m) * .30; c = c * (1 - s) + np.array([.16, .10, .07]) * s
        return c
    # lippen: het punt dat onder de neus het verst naar voren steekt
    fr = P[:13380]; cz = fr[(np.abs(fr[:, 0]) < .012) & (fr[:, 2] < eyez - .052) & (fr[:, 2] > eyez - .085)]; lipz = cz[cz[:, 1].argsort()[:12], 2].mean()
    keep = [f for f in body if (cen(f)[2] > neck - .055 and abs(cen(f)[0]) < .14) or abs(cen(f)[0]) > wrist - .035]
    a = sub(keep, 0., headcol); add("Huid", a[0], a[1], a[2], a[3], mat("huid", .55))
    # --- kleren uit het strakke pak van het basismodel
    sh, pa = [], []
    for f in tights:
        c = cen(f)
        if c[2] > waist - .10 and abs(c[0]) < wrist - .012 and c[2] < neck + .012: sh.append(f)
        if c[2] < waist + .015 and c[2] > ank - .035 and abs(c[0]) < .45: pa.append(f)
    shc, pac = np.array(look["shirt"]), np.array(look["pants"])
    def shirtcol(p):
        c = shc * (1 + .10 * math.sin(p[2] * 900) * look["knit"])
        if abs(p[0]) < .016 and p[1] < 0 and look["jacket"]: c = np.array(look["inner"])
        if p[2] > neck - .012: c = c * .82
        if abs(p[0]) > wrist - .035 or p[2] < waist - .075: c = c * .72
        return c
    off = lambda q: .015 + .012 * np.clip((waist + .06 - q[:, 2]) / .14, 0, 1) + look["loose"] * np.clip(1 - np.abs(q[:, 0]) / .2, .4, 1)
    a = sub(sh, off, shirtcol, .0022); add("Trui", a[0], a[1], a[2], a[3], mat("stof", .92), 1)
    def pantcol(p):
        c = pac * (1 + .22 * math.exp(-((p[2] - H["calf_l"][2] - .16) / .13) ** 2) * (p[1] < 0))
        s = abs(p[0]) > .0 and abs(p[1] - H["thigh_l"][1]) < .008
        if p[2] < ank + .02: c = c * .8
        return c * (.8 if s else 1)
    a = sub(pa, lambda q: .007 + look["leg"] * np.clip((H["thigh_l"][2] - q[:, 2]) / .5, 0, 1), pantcol, .0012); add("Broek", a[0], a[1], a[2], a[3], mat("denim", .88), 1)
    # riem
    # --- schoenen
    for s, n in ((1, "l"), (-1, "r")):
        q = P[:13380]; q = q[(q[:, 2] < ank + .035) & (np.sign(q[:, 0]) == s)]
        hu = ConvexHull(q); ce = q.mean(0); vs = sorted(set(hu.simplices.ravel())); mp = {a: b for b, a in enumerate(vs)}
        vv = q[vs]; ff = []
        for t, eq in zip(hu.simplices, hu.equations):
            t = [mp[i] for i in t]; nn = np.cross(vv[t[1]] - vv[t[0]], vv[t[2]] - vv[t[0]]); ff.append(t if nn @ eq[:3] > 0 else t[::-1])
        me = bpy.data.meshes.new("sch"); me.from_pydata([tuple(p) for p in vv], [], ff); o = bpy.data.objects.new("sch", me); bpy.context.collection.objects.link(o)
        r = o.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = .009; sm = o.modifiers.new("s", "SMOOTH"); sm.iterations = 4; sm.factor = .6
        me2 = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o)
        vv = np.array([v.co for v in me2.vertices]); nn = np.array([v.normal for v in me2.vertices]); vv += nn * .010; vv[:, 2] = np.maximum(vv[:, 2], 0.0)
        col = [np.array(look["sole"]) if p[2] < .021 else (np.array(look["shoe"]) * (1.35 if abs(p[0] - H["foot_" + n][0]) < .014 and p[1] < H["foot_" + n][1] - .02 and int(p[2] * 130) % 2 == 0 else 1)) for p in vv]
        ball = H["ball_" + n][1]
        we = [{"ball_" + n: 1.} if p[1] < ball - .01 else ({"foot_" + n: .5, "ball_" + n: .5} if p[1] < ball + .012 else {"foot_" + n: 1.}) for p in vv]
        o = add("Schoen_" + n, vv, [list(p.vertices) for p in me2.polygons], col, we, mat("schoen", .7)); d = o.modifiers.new("d", "DECIMATE"); d.ratio = .4; o.modifiers.move(1, 0)
    # --- ogen
    def sphere(c, r, col):
        vs, fs, cs = [], [], []
        N, M = 14, 18
        for i in range(N + 1):
            t = math.pi * i / N
            for j in range(M):
                u = 2 * math.pi * j / M; d = np.array([math.sin(t) * math.cos(u), -math.cos(t), math.sin(t) * math.sin(u)]); vs.append(c + d * r); cs.append(col(t))
        for i in range(N):
            for j in range(M): fs.append((i * M + j, i * M + (j + 1) % M, (i + 1) * M + (j + 1) % M, (i + 1) * M + j))
        return vs, [f[::-1] for f in fs], cs
    for e in (eyeL, eyeR):
        r = .0122 * look["height"] / 1.75 * 1.02
        vs, fs, cs = sphere(e, r, lambda t: (.01, .008, .006) if t < .2 else ((.17, .085, .04) if t < .48 else (.78, .76, .73)))
        add("Oog", vs, fs, cs, [{"head": 1.}] * len(vs), mat("oog", .15))
    # --- haar
    tree = BVHTree.FromPolygons([tuple(p) for p in P[:13380]], body)
    ctop = np.array([0, P[:13380][P[:13380, 2] > eyez][:, 1].mean() + .0, eyez + .02])
    hv, hf, hc, hw = [], [], [], []
    hc0 = np.array(look["hair"])
    def lock(path, w0, tone, lift=.35, tip=.12):
        n = len(path); b0 = len(hv)
        for i, p in enumerate(path):
            t = i / (n - 1); a = path[min(i + 1, n - 1)] - path[max(i - 1, 0)]; a = a / (np.linalg.norm(a) + 1e-9)
            o = p - np.array([0, ctop[1], min(p[2], ctop[2] + .02)]); o -= a * (o @ a); o /= np.linalg.norm(o) + 1e-9; s = np.cross(a, o)
            w = w0 * (min(1, .55 + t * 2.5) if t < .3 else 1) * (1 if t < .62 else max(tip, 1 - (t - .62) / .38 * (1 - tip)))
            for u, h in ((-1, -.18), (-.45, lift), (.45, lift), (1, -.18)):
                hv.append(p + s * u * w + o * h * w); sh = (.86 + .22 * (h > 0) * (.8 + .2 * math.sin(t * 7 + tone * 20))) * (.8 + .2 * min(1, t * 3)); hc.append(hc0 * tone * sh * (1 + .35 * t * look["fade"]))
                low = min(1, max(0, (neck + .07 - p[2]) / .12)); hw.append({"head": 1 - low * .75, "spine_03": low * .75} if low > 0 else {"head": 1.})
        for i in range(n - 1):
            for u in range(3): k = b0 + i * 4 + u; hf.append((k, k + 1, k + 5, k + 4))
    scalp = []
    for f in body:
        c = cen(f)
        if c[2] < eyez - .06 or abs(c[0]) > .12: continue
        n = np.cross(P[f[1]] - P[f[0]], P[f[2]] - P[f[0]]); n /= np.linalg.norm(n)
        fy = (c[1] - eyeL[1])  # 0 aan het gezicht, groter naar achter
        line = eyez + .068 - .30 * max(0, fy - .045) if fy < .13 else eyez - .02 - .28 * (fy - .13)
        line = max(line, eyez - .052)
        if abs(c[0]) > .066 and fy < (.125 if not look['long'] else .055) and c[2] < eyez + (.03 if not look['long'] else .012): continue  # oren en slapen
        if c[2] > line and n[2] > -.6: scalp.append((c, n, np.linalg.norm(P[f[1]] - P[f[0]])))
    # onderlaag zodat er geen huid doorschijnt
    capf = [f for f in body if any(np.allclose(cen(f), s[0]) for s in scalp)]
    q, ff, cc, ww, nn = sub(capf, .006, lambda p: hc0 * .8); add("Haarkap", q, ff, cc, ww, mat("haar", .55))
    rnd.shuffle(scalp)
    def hug(p, gap):
        co, no, _, d = tree.find_nearest(Vector(p))
        if co is None: return p
        v = p - np.array(co); s = v @ np.array(no)
        return np.array(co) + np.array(no) * gap if s < gap else p
    if look["long"]:
        for c, n, _ in scalp[:430]:
            fy = c[1] - eyeL[1]
            if fy < .055 and c[2] > eyez + .045: continue
            side = max(-1., min(1., c[0] / .055)) if fy > .1 else (1 if c[0] >= 0 else -1); p = c + n * .008; path = [p]; gap = rnd.uniform(.009, .021); wob = rnd.uniform(-.15, .15)
            L = look["long"] * rnd.uniform(.86, 1.04); d = np.array([side * .75, .25, .25]); st = .021; m = int(L / st)
            for i in range(m):
                d = d * .72 + np.array([side * .06 + wob * .25, .13 if p[2] > eyez - .03 else .02, -1.]) * .28; d /= np.linalg.norm(d); p = hug(p + d * st, gap)
                if p[1] < eyeL[1] + .055 and p[2] < eyez + .03 and p[2] > neck: p = np.array([(1 if p[0] >= 0 else -1) * max(abs(p[0]), .074), max(p[1], eyeL[1] + .05), p[2]])
                if p[2] < neck and p[1] < .02: p[1] += .012
                path.append(p)
            lock(path[::1], rnd.uniform(.015, .023), rnd.uniform(.86, 1.12), .16, .3)
        # pony recht over het voorhoofd, tot net boven de bril
        for i in range(64):
            x = -.066 + .132 * (i % 32) / 31; back = .035 if i < 32 else .05; s0 = np.array([x * .62, eyeL[1] + back, eyez + .15])
            co, no, _, _ = tree.find_nearest(Vector(s0)); p = np.array(co) + np.array(no) * .010; path = [p]; end = eyez + .024 + .10 * abs(x) ** 1.0 * (.0 if abs(x) < .05 else -.5) + rnd.uniform(-.004, .004)
            d = np.array([x * .3, -1., .0]); d /= np.linalg.norm(d)
            for j in range(14):
                d = d * .7 + np.array([(x - p[0]) * 5, -.22, -1.]) * .3; d /= np.linalg.norm(d); p = hug(p + d * .0125, .010 + .004 * (i % 3) / 2); path.append(p)
                if p[2] < end: break
            lock(path, .0098, rnd.uniform(.88, 1.1), .16, .5)
    else:
        for c, n, _ in scalp[:520]:
            fy = c[1] - eyeL[1]; h = max(0, min(1, (c[2] - eyez - .02) / .09)); front = max(0, 1 - fy / .09)
            L = .022 + .042 * h + .02 * front * h; p = c + n * .004; path = [p]
            d = n * (.5 + .4 * h) + np.array([.55 * (c[0] > -.02) - .15, -.35 * front + .5 * (1 - front) , .5 * front + .1 - .9 * (1 - h)]); d /= np.linalg.norm(d)
            for i in range(5): d = d + np.array([.12, .10, -.20 - .35 * (1 - h)]) + np.array([rnd.uniform(-.14, .14) for _ in range(3)]); d /= np.linalg.norm(d); p = hug(p + d * L / 5, .006 + .010 * h); path.append(p)
            lock(path, rnd.uniform(.0105, .016), rnd.uniform(.84, 1.15), .2, .12)
    # wenkbrauwen
    for e in (eyeL, eyeR):
        s = 1 if e[0] > 0 else -1
        for i in range(13):
            x = e[0] + s * (-.017 + .038 * i / 12); z = e[2] + .0195 + .004 * math.sin(math.pi * i / 13 * .9); co, no, _, _ = tree.find_nearest(Vector((x, e[1] - .03, z)))
            p = np.array(co) + np.array(no) * .0012; lock([p, p + np.array([s * .006, .0005, .0012]), p + np.array([s * .011, .002, .0008])], .0021 * look["brow"], .75)
    add("Haar", hv, hf, hc, hw, mat("haar", .55)); mats["haar"].use_backface_culling = False
    # --- bril
    if look["glasses"]:
        gv, gf = [], []
        def tube(path, r, closed):
            b0 = len(gv); n = len(path)
            for i, p in enumerate(path):
                a = path[(i + 1) % n if closed else min(i + 1, n - 1)] - path[i - 1 if closed or i else 0]; a /= np.linalg.norm(a); u = np.cross(a, [0, .3, 1.]); u /= np.linalg.norm(u); w = np.cross(a, u)
                for j in range(6): t = j / 6 * 2 * math.pi; gv.append(p + (u * math.cos(t) + w * math.sin(t)) * r)
            for i in range(n if closed else n - 1):
                for j in range(6): k, m = b0 + i * 6, b0 + (i + 1) % n * 6; gf.append((k + j, k + (j + 1) % 6, m + (j + 1) % 6, m + j))
        fy = min(P[:13380][(np.abs(P[:13380, 0]) < .012) & (abs(P[:13380, 2] - eyez + .012) < .01)][:, 1]) + .010
        for e in (eyeL, eyeR):
            s = 1 if e[0] > 0 else -1; ring = []
            for i in range(28):
                t = 2 * math.pi * i / 28; cx, sz = math.cos(t), math.sin(t); r = (abs(cx) ** 3.2 + abs(sz) ** 3.2) ** (-1 / 3.2)
                x = e[0] + s * .002 + cx * r * .0262; ring.append(np.array([x, fy + max(0, abs(x) - .02) ** 2 * 5, e[2] - .003 + sz * r * .0222]))
            tube(ring, .0021, True); o = np.array([e[0] + s * .028, fy + .013, e[2] + .008])
            tube([o, o + np.array([s * .011, .012, 0]), np.array([s * .0765, e[1] + .06, e[2] + .009]), np.array([s * .077, e[1] + .10, e[2] + .004]), np.array([s * .074, e[1] + .118, e[2] - .02])], .0019, False)
        tube([np.array([eyeL[0] - .024, fy, eyez + .004]), np.array([0, fy - .004, eyez + .008]), np.array([eyeR[0] + .024, fy, eyez + .004])], .002, False)
        add("Bril", gv, gf, [(.012, .012, .014)] * len(gv), [{"head": 1.}] * len(gv), mat("bril", .25))
    # --- samenvoegen en bewaren
    dg = bpy.context.evaluated_depsgraph_get()
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in obs:
        for m in list(o.modifiers):
            if m.type != "ARMATURE":
                bpy.context.view_layer.objects.active = o
                with bpy.context.temp_override(object=o, active_object=o): bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); obs[0].name = name + "Lichaam"; obs[0].data.shade_smooth()
    print(name, "driehoeken", sum(len(p.vertices) - 2 for p in obs[0].data.polygons), "hoogte", top)
    bpy.ops.export_scene.gltf(filepath=f"models/{name.lower()}.glb", export_format="GLB", export_yup=True, export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_skins=True, export_image_format="NONE")


M = "macrodetails/"
person("Pieter", [(M + "caucasian-male-young", 1), (M + "universal-male-young-averagemuscle-averageweight", .7), (M + "universal-male-young-maxmuscle-averageweight", .3)],
       dict(height=1.82, waist=.02, skin=(.72, .47, .34), lips=(.50, .24, .18), stubble=True, shirt=(.075, .115, .13), inner=(.02, .02, .022), jacket=True, knit=0, loose=.006, pants=(.10, .085, .062), leg=.008,
            shoe=(.16, .085, .045), sole=(.02, .018, .016), hair=(.17, .09, .045), fade=.2, long=0, brow=1.25, glasses=False))
person("Hilke", [(M + "caucasian-female-young", 1), (M + "universal-female-young-averagemuscle-averageweight", 1), ("breast/female-young-averagemuscle-averageweight-averagecup-maxfirmness", .5),
                 ("buttocks/buttocks-volume-incr", 1.), ("hip/hip-scale-horiz-incr", .45), ("legs/l-upperleg-fat-incr", .35), ("legs/r-upperleg-fat-incr", .35)],
       dict(height=1.68, waist=.035, skin=(.78, .54, .42), lips=(.55, .22, .20), stubble=False, shirt=(.42, .27, .13), inner=(.5, .5, .5), jacket=False, knit=1, loose=.004, pants=(.075, .095, .15), leg=.0,
            shoe=(.62, .60, .56), sole=(.75, .74, .72), hair=(.18, .092, .046), fade=.35, long=.40, brow=.9, glasses=True))
