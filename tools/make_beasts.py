"""Maakt de fantasiewezens en de camper in Blender. Nodig: bpy en numpy.
Uitvoeren vanuit de projectmap: python3 tools/make_beasts.py [naam ...]"""
import sys, math, random
import numpy as np
import bpy
from mathutils import Vector, noise
from mathutils.kdtree import KDTree

MATS = {}
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()
def mat(n, rough=.8, metal=0., emit=None, color=None):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True; s = m.node_tree.nodes["Principled BSDF"]; s.inputs["Roughness"].default_value = rough; s.inputs["Metallic"].default_value = metal
    if color: s.inputs["Base Color"].default_value = (*color, 1)
    else:
        a = m.node_tree.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Col"; m.node_tree.links.new(a.outputs[0], s.inputs["Base Color"])
    if emit: s.inputs["Emission Color"].default_value = (*emit, 1); s.inputs["Emission Strength"].default_value = 1.
    MATS[n] = m; return m
def obj(n, v, f, col=None, m=None, smooth=True):
    me = bpy.data.meshes.new(n); me.from_pydata([tuple(p) for p in v], [], [tuple(x) for x in f]); me.update(); o = bpy.data.objects.new(n, me); bpy.context.collection.objects.link(o)
    if col is not None: paint(o, col)
    if m: me.materials.append(m)
    if smooth: me.shade_smooth()
    return o
def paint(o, col):
    if col is None: col = (.5, .5, .5)
    me = o.data; c = me.color_attributes.get("Col") or me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    if callable(col): a = np.array([col(v.co, v.normal) for v in me.vertices], float)
    else: a = np.tile(np.array(col, float), (len(me.vertices), 1))
    c.data.foreach_set("color", np.c_[a, np.ones(len(a))].ravel()); me.color_attributes.active_color = c
def bake(o):
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); n = o.name; bpy.data.objects.remove(o); q = bpy.data.objects.new(n, me); bpy.context.collection.objects.link(q); return q
def fbm(p, s, o=3):
    return sum(noise.noise(Vector(p) * s * 2 ** i) / 2 ** i for i in range(o))
def flesh(balls, vox, sm=3, disp=None, ratio=1.):
    """Gladde huid om een wolk van bollen [(punt, straal)]: metaballs via voxels."""
    mb = []; me = bpy.data.meshes.new("b"); v = []; f = []
    for p, r in balls:
        b = len(v); r = np.array([r] * 3 if np.isscalar(r) else r); N, M = 8, 12
        for i in range(N + 1):
            for j in range(M): t = math.pi * i / N; u = 2 * math.pi * j / M; v.append(np.array(p) + r * [math.sin(t) * math.cos(u), math.sin(t) * math.sin(u), math.cos(t)])
        for i in range(N):
            for j in range(M): f.append((b + i * M + j, b + (i + 1) * M + j, b + (i + 1) * M + (j + 1) % M, b + i * M + (j + 1) % M))
    me.from_pydata([tuple(p) for p in v], [], f); o = bpy.data.objects.new("huid", me); bpy.context.collection.objects.link(o)
    r = o.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = vox; s = o.modifiers.new("s", "SMOOTH"); s.iterations = sm; s.factor = .6; o = bake(o)
    if disp:
        for x in o.data.vertices: x.co += x.normal * disp(x.co, x.normal)
        o.data.update()
    if ratio < 1: d = o.modifiers.new("d", "DECIMATE"); d.ratio = ratio; o = bake(o)
    o.data.shade_smooth(); return o
def chain(pts, n=7):
    """Bollen langs een gladde lijn van (punt, straal)."""
    o = []
    for (a, ra), (b, rb) in zip(pts, pts[1:]):
        a, b = np.array(a, float), np.array(b, float); ra, rb = (np.array([r] * 3 if np.isscalar(r) else r, float) for r in (ra, rb)); k = max(2, int(np.linalg.norm(b - a) / max(.02, min(ra.min(), rb.min())) * 2.2))
        for i in range(k): t = i / k; t2 = t * t * (3 - 2 * t); o.append((a + (b - a) * t, ra + (rb - ra) * t2))
    return o + [(np.array(pts[-1][0], float), pts[-1][1])]
def mirror(pts): return [((-p[0], p[1], p[2]), r) for p, r in pts]
def spike(a, b, r, sides=6, bend=(0, 0, 0), n=5):
    a, b, bend = np.array(a, float), np.array(b, float), np.array(bend, float); v, f = [], []; d = (b - a) / np.linalg.norm(b - a); u = np.cross(d, [0, .1, 1.]); u /= np.linalg.norm(u); w = np.cross(d, u)
    for i in range(n + 1):
        t = i / n; c = a + (b - a) * t + bend * math.sin(math.pi * t) * 1.
        for j in range(sides): q = 2 * math.pi * j / sides; v.append(c + (u * math.cos(q) + w * math.sin(q)) * r * (1 - t) ** .8 + d * 0)
    for i in range(n):
        for j in range(sides): f.append((i * sides + j, i * sides + (j + 1) % sides, (i + 1) * sides + (j + 1) % sides, (i + 1) * sides + j))
    return v, f
def eye(p, r, color, name):
    v, f = [], []; N, M = 8, 10
    for i in range(N + 1):
        for j in range(M): t = math.pi * i / N; u = 2 * math.pi * j / M; v.append(np.array(p) + r * np.array([math.sin(t) * math.cos(u), math.sin(t) * math.sin(u), math.cos(t)]))
    for i in range(N):
        for j in range(M): f.append((i * M + j, (i + 1) * M + j, (i + 1) * M + (j + 1) % M, i * M + (j + 1) % M))
    return obj("oog", v, f, None, mat(name, .3, 0, color, (.02, .01, .01)))
def finish(name, bones, objs, stiff=2.):
    """bones: naam -> (kop, staart, ouder). Gewichten volgens afstand tot het bot."""
    arm = bpy.data.armatures.new("Skelet"); rig = bpy.data.objects.new(name, arm); bpy.context.collection.objects.link(rig); bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")
    for n, (a, b, p) in bones.items(): e = arm.edit_bones.new(n); e.head = a; e.tail = b
    for n, (a, b, p) in bones.items():
        if p: arm.edit_bones[n].parent = arm.edit_bones[p]
    bpy.ops.object.mode_set(mode="OBJECT"); N = list(bones); A = np.array([bones[n][0] for n in N], float); B = np.array([bones[n][1] for n in N], float)
    for o in objs:
        me = o.data; P = np.array([v.co for v in me.vertices]); ab = B - A; t = np.clip(((P[:, None] - A) * ab).sum(2) / (ab ** 2).sum(1), 0, 1); d = np.linalg.norm(P[:, None] - A - ab * t[..., None], axis=2)
        fixed = o.get("bot")
        w = 1 / (d + .004) ** (2 * stiff); 
        if fixed: w[:] = 0; w[:, N.index(fixed)] = 1
        idx = np.argsort(-w, 1)[:, :4]; gs = [o.vertex_groups.new(name=n) for n in N]
        for i in range(len(P)):
            x = w[i, idx[i]]; x = x / x.sum()
            for k, y in zip(idx[i], x):
                if y > .02: gs[k].add([i], float(y), "REPLACE")
        o.parent = rig; m = o.modifiers.new("rig", "ARMATURE"); m.object = rig
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); print(name, sum(len(p.vertices) - 2 for p in objs[0].data.polygons), "driehoeken"); save(name)
def save(name):
    bpy.ops.export_scene.gltf(filepath=f"models/{name}.glb", export_format="GLB", export_yup=True, export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_skins=True, export_image_format="NONE", export_apply=False)
def tint(a, b, t): t = max(0, min(1, t)); return tuple(x + (y - x) * t for x, y in zip(a, b))
def stick(o, bone): o["bot"] = bone; return o
def many(items, col, m, bone=None):
    """Voegt losse stekels samen tot een object."""
    v, f = [], []
    for a, b in items: f += [tuple(i + len(v) for i in x) for x in b]; v += list(a)
    o = obj("d", v, f, col, m); return stick(o, bone) if bone else o

# Alles kijkt naar -y (in Godot wordt dat +z). Meters.
def tibicena():
    """Demonische hond uit de Guanche-verhalen: zwart, ruig, rode ogen."""
    reset(); R = random.Random(2)
    leg = lambda x, y, s: [((x, y, .92), .17 * s), ((x * 1.08, y + .03, .62), .125 * s), ((x * 1.05, y - .05 if y < 0 else y + .16, .36), .068), ((x * 1.05, y + .0 if y < 0 else y + .08, .10), .055), ((x * 1.05, y - .07 if y < 0 else y + .0, .05), (.07, .10, .05))]
    core = chain([((0, .62, .95), .17), ((0, .35, .98), .20), ((0, -.1, 1.0), .25), ((0, -.42, 1.08), .28), ((0, -.68, 1.25), .19), ((0, -.88, 1.42), .17), ((0, -1.0, 1.45), (.15, .17, .14)), ((0, -1.22, 1.38), (.085, .12, .075)), ((0, -1.38, 1.36), (.062, .06, .05))])
    core += chain([((0, -.98, 1.33), .09), ((0, -1.2, 1.255), (.06, .1, .032)), ((0, -1.32, 1.25), (.045, .05, .025))]) + chain([((0, .7, 1.0), .08), ((0, .95, .85), .06), ((0, 1.2, .82), .045), ((0, 1.42, .92), .02)])
    for y, s in ((-.42, 1.), (.5, 1.12)): l = leg(.2, y, s); core += chain(l) + chain(mirror(l))
    fur = lambda p, n: .02 * fbm(p, 9, 3) + .03 * max(0, fbm((p.x * 2, p.y * .7, p.z * 2), 12, 2)) * (1 if p.z > .75 else .3)
    o = flesh(core, .03, 2, fur, .55); paint(o, lambda p, n: tint((.018, .015, .017), (.09, .062, .055), .5 + fbm(p, 6) + .4 * (p.z < .4)))
    o.data.materials.append(mat("vacht", .75)); parts = [o]; sp = []
    for i in range(46):
        t = i / 45; y = -.95 + 1.55 * t; z = 1.55 - .42 * t ** .7 if t > .05 else 1.58; x = R.uniform(-.06, .06); L = (.30 - .17 * t) * R.uniform(.7, 1.15); sp.append(spike((x, y, z - .06), (x * 2.5, y + L * .9, z + L * .55), .034, 4))
    parts.append(many(sp, (.028, .02, .022), mat("vacht", .75)))
    parts.append(stick(many([spike((s * .085, -.92, 1.55), (s * .15, -.86, 1.83), .055, 5) for s in (1, -1)], (.03, .02, .02), mat("vacht")), "head"))
    teeth = [spike((s * (.052 - .006 * i), -1.36 + .055 * i, 1.33), (s * (.052 - .006 * i), -1.365 + .055 * i, 1.33 - (.075 if i == 0 else .035)), .012, 4, n=2) for s in (1, -1) for i in range(5)]
    parts.append(stick(many(teeth, (.75, .7, .58), mat("tand", .4)), "head"))
    parts += [stick(eye((s * .078, -1.12, 1.475), .026, (1., .06, .01), "gloed"), "head") for s in (1, -1)]
    B = {"root": ((0, .5, .98), (0, .1, 1.0), None), "chest": ((0, .1, 1.), (0, -.5, 1.1), "root"), "neck": ((0, -.55, 1.15), (0, -.88, 1.42), "chest"), "head": ((0, -.9, 1.43), (0, -1.38, 1.38), "neck"), "jaw": ((0, -.98, 1.3), (0, -1.32, 1.24), "head"),
         "tail1": ((0, .66, 1.), (0, .98, .86), "root"), "tail2": ((0, .98, .86), (0, 1.42, .92), "tail1")}
    for s, n in ((1, "l"), (-1, "r")):
        B["fu_" + n] = ((s * .2, -.42, .92), (s * .215, -.45, .5), "chest"); B["fl_" + n] = ((s * .215, -.45, .5), (s * .21, -.45, .06), "fu_" + n)
        B["bu_" + n] = ((s * .2, .5, .92), (s * .215, .6, .45), "root"); B["bl_" + n] = ((s * .215, .62, .45), (s * .21, .52, .06), "bu_" + n)
    finish("tibicena", B, parts)

def hagedis():
    """Reuzenhagedis van Gran Canaria (Gallotia stehlini), hier vier meter lang."""
    reset(); R = random.Random(4)
    core = chain([((0, 1.05, .52), .20), ((0, .6, .60), .30), ((0, .0, .62), .34), ((0, -.55, .66), .27), ((0, -.9, .74), .22), ((0, -1.2, .80), (.23, .24, .17)), ((0, -1.55, .76), (.16, .18, .11)), ((0, -1.78, .73), (.09, .08, .07))])
    core += chain([((0, -1.12, .66), (.18, .15, .07)), ((0, -1.5, .625), (.13, .16, .045)), ((0, -1.72, .625), (.07, .07, .035))]) + chain([((0, 1.05, .52), .19), ((0, 1.6, .36), .13), ((.1, 2.2, .22), .08), ((.25, 2.8, .14), .045), ((.4, 3.25, .1), .015)])
    for y, k in ((-.62, 1), (.72, 1.2)):
        l = [((.18, y, .60), .15 * k), ((.52, y + .08 * (1 if y > 0 else -1), .56), .11 * k), ((.62, y - .02, .28), .075 * k), ((.66, y - .08, .07), .06), ((.70, y - .22, .04), (.09, .11, .035))]; core += chain(l) + chain(mirror(l))
    scale = lambda p, n: .010 * fbm((p.x, p.y * 1.0, p.z), 16, 2) + .008 * abs(math.sin(p.y * 32)) * abs(math.sin(p.x * 28 + p.z * 28))
    o = flesh(core, .035, 3, scale, .6)
    def c(p, n):
        b = tint((.10, .085, .055), (.21, .165, .10), .5 + 1.2 * fbm(p, 5)); s = math.exp(-((abs(p.x) - .24) / .05) ** 2) * (math.sin(p.y * 9 + p.x * 3) > .15) * (p.z > .5); b = tint(b, (.05, .30, .28), s * .8)
        return tint(b, (.32, .26, .16), .8 * (n.z < -.45))
    paint(o, c); o.data.materials.append(mat("schubben", .5)); parts = [o]
    sp = [spike((0, y, .60 + .32 * math.cos(y * .9) - (.0 if y < .8 else (y - .8) * .30)), (0, y + .10, .60 + .32 * math.cos(y * .9) + .20 - (.0 if y < .8 else (y - .8) * .34)), .035, 4, n=2) for y in np.arange(-1.0, 1.9, .13)]
    parts.append(many(sp, (.05, .13, .12), mat("schubben")))
    cl = [spike((s * (.66 + .035 * i), y - .30, .04), (s * (.67 + .045 * i), y - .43, .015), .016, 4, n=2) for s in (1, -1) for y in (-.62, .72) for i in range(4)]; parts.append(many(cl, (.03, .025, .02), mat("klauw", .4)))
    te = [spike((s * (.15 - .017 * i), -1.40 - .055 * i, .70), (s * (.15 - .017 * i), -1.40 - .055 * i, .645), .013, 4, n=2) for s in (1, -1) for i in range(6)]; parts.append(stick(many(te, (.7, .66, .55), mat("tand", .4)), "head"))
    parts += [stick(eye((s * .175, -1.36, .86), .04, (1., .55, .05), "gloed"), "head") for s in (1, -1)]
    B = {"root": ((0, .8, .58), (0, .1, .62), None), "chest": ((0, .1, .62), (0, -.7, .68), "root"), "neck": ((0, -.7, .7), (0, -1.08, .78), "chest"), "head": ((0, -1.1, .8), (0, -1.78, .74), "neck"), "jaw": ((0, -1.1, .66), (0, -1.72, .6), "head"),
         "tail1": ((0, 1., .52), (0, 1.6, .36), "root"), "tail2": ((0, 1.6, .36), (.12, 2.3, .2), "tail1"), "tail3": ((.12, 2.3, .2), (.4, 3.25, .1), "tail2")}
    for s, n in ((1, "l"), (-1, "r")):
        B["fu_" + n] = ((s * .2, -.62, .6), (s * .54, -.7, .56), "chest"); B["fl_" + n] = ((s * .54, -.7, .56), (s * .68, -.72, .05), "fu_" + n); B["bu_" + n] = ((s * .2, .72, .6), (s * .54, .8, .56), "root"); B["bl_" + n] = ((s * .54, .8, .56), (s * .68, .68, .05), "bu_" + n)
    finish("hagedis", B, parts)

def trol():
    """Rotstrol: lijf van basalt, mos op de schouders, gloeiende barsten. Bijna vijf meter hoog."""
    reset(); R = random.Random(7)
    core = chain([((0, .1, 1.75), (.62, .5, .45)), ((0, .05, 2.4), (.78, .62, .5)), ((0, -.02, 3.1), (1.0, .72, .55)), ((0, -.1, 3.55), (.8, .6, .4))]) + chain([((0, -.42, 3.72), .36), ((0, -.62, 3.98), (.36, .38, .40)), ((0, -.86, 3.82), (.27, .24, .2))]) + [((0, -.98, 3.98), (.09, .16, .13)), ((0, -.9, 4.14), (.36, .13, .09))]
    arm = [((.95, -.02, 3.42), .42), ((1.35, .05, 2.75), .30), ((1.5, -.1, 2.1), .27), ((1.55, -.42, 1.35), .30), ((1.52, -.55, 1.05), (.33, .36, .32))]; leg = [((.42, .1, 1.7), .42), ((.52, -.02, 1.05), .33), ((.55, .06, .5), .29), ((.56, -.08, .16), (.34, .46, .18))]
    core += chain(arm) + chain(mirror(arm)) + chain(leg) + chain(mirror(leg)) + [((1.5 + dx, -.78, .95 + dz), .11) for dx in (-.17, .0, .17) for dz in (0, .12)] + [((-1.5 + dx, -.78, .95 + dz), .11) for dx in (-.17, .0, .17) for dz in (0, .12)]
    def rough(p, n):
        c = noise.cell_vector(Vector(p) * 3.2); vor = noise.voronoi(Vector(p) * 2.6)[0]; return .10 * (vor[1] - vor[0]) - .05 + .05 * fbm(p, 4)
    o = flesh(core, .062, 2, rough, .7)
    def c(p, n):
        vor = noise.voronoi(Vector(p) * 2.6)[0]; b = tint((.10, .085, .075), (.23, .195, .165), .5 + fbm(p, 3)); b = tint(b, (.09, .16, .045), 1.6 * (n.z - .35) * (p.z > 1.5) + .5 * fbm(p, 2)); return tint(b, (.03, .02, .02), 1.4 - (vor[1] - vor[0]) * 14)
    paint(o, c); o.data.materials.append(mat("rots", .95)); parts = [o]
    for s in (1, -1): parts.append(stick(many([spike((s * .17, -1.0, 3.72), (s * .23, -1.16, 4.05), .06, 6, (0, -.05, 0))], (.62, .55, .42), mat("tand", .5)), "head")); parts.append(stick(eye((s * .16, -.985, 4.045), .05, (1., .42, .04), "gloed"), "head"))
    gl = [spike((x, -.60 + .12 * abs(x), z), (x + dx, -.66 + .12 * abs(x), z + dz), .035, 4) for x, z, dx, dz in ((.1, 2.9, .2, .35), (-.15, 2.7, -.25, .3), (.02, 2.5, -.1, .4), (.3, 3.1, .25, .15), (-.3, 3.05, -.2, .25))]
    parts.append(stick(many(gl, None, mat("gloed")), "chest"))
    pl = [spike((R.uniform(-.8, .8), R.uniform(.1, .5), R.uniform(3.4, 3.7)), (R.uniform(-1., 1.), R.uniform(.4, .9), R.uniform(3.9, 4.35)), R.uniform(.09, .19), 5, n=2) for _ in range(9)]; parts.append(many(pl, (.12, .105, .09), mat("rots"), "chest"))
    # een ontwortelde pijnboom als knots
    parts.append(stick(many([spike((-1.5, -1.9, .75), (-1.55, .5, 1.25), .10, 7), spike((-1.55, .5, 1.25), (-1.5, -2.3, .7), .20, 7)] + [spike((-1.5, -1.6 - .1 * i, .85), (-1.5 + .5 * math.cos(i * 2.4), -1.9 - .1 * i, .85 + .5 * math.sin(i * 2.4)), .05, 4) for i in range(6)], (.13, .075, .045), mat("hout", .9)), "la_r"))
    B = {"root": ((0, .1, 1.7), (0, .08, 2.3), None), "chest": ((0, .08, 2.3), (0, -.05, 3.5), "root"), "head": ((0, -.4, 3.68), (0, -.8, 4.1), "chest"), "jaw": ((0, -.7, 3.75), (0, -.95, 3.68), "head")}
    for s, n in ((1, "l"), (-1, "r")): B["ua_" + n] = ((s * .92, 0, 3.45), (s * 1.42, 0, 2.35), "chest"); B["la_" + n] = ((s * 1.45, 0, 2.35), (s * 1.53, -.6, 1.), "ua_" + n); B["ul_" + n] = ((s * .42, .1, 1.7), (s * .54, 0, .85), "root"); B["ll_" + n] = ((s * .54, 0, .85), (s * .56, -.1, .12), "ul_" + n)
    finish("trol", B, parts, 2.4)

def draak():
    """Vuurdraak van de Mirador del Balcón. Spanwijdte 16 meter."""
    reset(); R = random.Random(9)
    core = chain([((0, 2.2, 0), .55), ((0, 1.2, .1), .85), ((0, -.2, .15), 1.0), ((0, -1.4, .3), .75), ((0, -2.3, .75), .5), ((0, -3.2, 1.3), .4), ((0, -3.95, 1.6), .38), ((0, -4.4, 1.65), (.42, .5, .36)), ((0, -5.1, 1.5), (.27, .4, .2)), ((0, -5.65, 1.42), (.2, .2, .14))])
    core += chain([((0, -4.3, 1.35), (.33, .3, .14)), ((0, -5.0, 1.17), (.21, .3, .09)), ((0, -5.5, 1.15), (.14, .15, .07))]) + chain([((0, 2.2, 0), .5), ((0, 3.6, -.15), .33), ((.2, 5.2, -.1), .2), ((.5, 6.8, .15), .1), ((.8, 7.9, .4), .03)])
    hl = [((.5, 1.4, -.2), .45), ((.85, 1.2, -.9), .32), ((.8, 1.75, -1.5), .17), ((.8, 1.45, -1.95), .13), ((.8, 1.15, -2.0), (.17, .24, .08))]; fl = [((.55, -1.0, -.1), .32), ((.85, -.8, -.75), .19), ((.8, -1.25, -1.2), .13), ((.8, -1.45, -1.28), (.13, .18, .07))]
    ar = [((.6, -.75, .7), .34), ((1.9, -1.2, 1.35), .20), ((3.1, -.5, 1.05), .13), ((3.6, -1.1, 1.15), .1)]
    for l in (hl, fl, ar): core += chain(l) + chain(mirror(l))
    sc = lambda p, n: .035 * abs(math.sin(p.y * 11)) * abs(math.sin((p.x + p.z) * 9)) + .03 * fbm(p, 4)
    o = flesh(core, .10, 2, sc, .75)
    def c(p, n):
        b = tint((.085, .012, .010), (.24, .045, .02), .5 + fbm(p, 1.7)); b = tint(b, (.42, .25, .10), 1.4 * (-n.z - .35) * (abs(p.x) < 1)); return tint(b, (.02, .012, .012), max(0, n.z - .3) * 1.1)
    paint(o, c); o.data.materials.append(mat("drakenhuid", .45)); parts = [o]; sp = []
    P = [(-4.2, 2.0), (-3.4, 1.7), (-2.4, 1.2), (-1.4, .98), (-.2, 1.1), (1.2, .92), (2.2, .52), (3.6, .17), (5.2, .1), (6.8, .25)]
    for y in np.arange(-3.9, 6.7, .36): z = np.interp(y, [a for a, _ in P], [b for _, b in P]); L = .62 * (1 - abs(y + .5) / 9.5); sp.append(spike((np.interp(y, [3.6, 6.8], [0, .5]), y, z - .12), (np.interp(y, [3.6, 6.8], [0, .5]), y + L * .8, z + L), .12 * (1 - abs(y) / 10), 4, n=3))
    parts.append(many(sp, (.035, .018, .015), mat("hoorn", .4)))
    hn = [spike((s * .26, -4.15, 1.9), (s * .75, -3.0, 2.55), .13, 7, (s * .1, .1, -.18)) for s in (1, -1)] + [spike((s * .36, -4.3, 1.6), (s * .75, -3.7, 1.7), .08, 5) for s in (1, -1)] + [spike((s * .3, -4.35, 1.2), (s * .5, -3.9, .95), .07, 5) for s in (1, -1)] + [spike((s * .1, -5.6, 1.5), (s * .14, -5.75, 1.75), .05, 4) for s in (1, -1)]
    parts.append(stick(many(hn, (.05, .035, .028), mat("hoorn")), "head"))
    te = [spike((s * (.24 - .02 * i), -4.75 - .13 * i, 1.38), (s * (.24 - .02 * i), -4.78 - .13 * i, 1.16 if i % 3 else 1.02), .035, 4, n=2) for s in (1, -1) for i in range(8)]; parts.append(stick(many(te, (.75, .68, .5), mat("tand", .4)), "head"))
    parts += [stick(eye((s * .33, -4.72, 1.76), .085, (1., .5, .04), "gloed"), "head") for s in (1, -1)]
    cl = [spike((s * (.68 + .12 * i), y, -2.02 if y > 0 else -1.3), (s * (.68 + .12 * i), y - .32, -2.12 if y > 0 else -1.42), .06, 4, n=2) for s in (1, -1) for y in (.98, -1.55) for i in range(3)]; parts.append(many(cl, (.03, .02, .02), mat("hoorn")))
    # vleugels: vingers met een gebogen vlies
    for s, n in ((1, "l"), (-1, "r")):
        J = np.array([3.6, -1.1, 1.15]); tips = [np.array(t, float) for t in ((8.2, -1.0, 1.7), (7.5, 1.3, 1.35), (5.9, 2.9, 1.0), (4.0, 3.5, .8))]; body = np.array([.55, 2.3, .35]); v, f = [], []; edges = tips + [body]; K, M = 12, 9
        E = [lambda t, a=tips[i]: J + (a - J) * t + np.array([0, 0, .28 * math.sin(math.pi * t)]) for i in range(4)]
        E.append(lambda t: np.array([J, [3.1, -.5, 1.05], [1.9, -1.0, 1.3], [.75, .3, .8], body])[min(3, int(t * 4))] * (1 - (t * 4 - min(3, int(t * 4)))) + np.array([J, [3.1, -.5, 1.05], [1.9, -1.0, 1.3], [.75, .3, .8], body])[min(3, int(t * 4)) + 1] * (t * 4 - min(3, int(t * 4))))
        for a, b in zip(E, E[1:]):
            q = len(v)
            for i in range(K + 1):
                for j in range(M + 1): t = i / K; u = j / M; w = t * (1 - .20 * math.sin(math.pi * u) * t); p = a(w) * (1 - u) + b(w) * u; p[2] -= .30 * math.sin(math.pi * u) * t; v.append(p * [s, 1, 1])
            for i in range(K):
                for j in range(M): k = q + i * (M + 1) + j; f.append((k, k + 1, k + M + 2, k + M + 1))
        wm = mat("vlies", .55); wm.use_backface_culling = False
        parts.append(obj("vleugel", v, f, lambda p, n: tint((.20, .035, .018), (.45, .13, .045), .4 + .8 * fbm(p, 1.2) - .02 * abs(p.x)), wm))
        fg = []
        for t in tips: fg.append(spike(J * [s, 1, 1], t * [s, 1, 1], .10, 6, (0, 0, .28), 8))
        fg.append(spike(J * [s, 1, 1], (J + [.15, -.55, .15]) * [s, 1, 1], .08, 5)); parts.append(many(fg, (.10, .02, .015), mat("drakenhuid")))
    B = {"root": ((0, 1.6, .05), (0, 0, .15), None), "chest": ((0, 0, .15), (0, -1.5, .3), "root"), "neck1": ((0, -1.6, .35), (0, -2.8, 1.0), "chest"), "neck2": ((0, -2.8, 1.0), (0, -3.95, 1.6), "neck1"), "head": ((0, -4.0, 1.65), (0, -5.65, 1.45), "neck2"), "jaw": ((0, -4.2, 1.35), (0, -5.55, 1.12), "head"),
         "tail1": ((0, 2.2, 0), (0, 3.6, -.15), "root"), "tail2": ((0, 3.6, -.15), (.2, 5.2, -.1), "tail1"), "tail3": ((.2, 5.2, -.1), (.8, 7.9, .4), "tail2")}
    for s, n in ((1, "l"), (-1, "r")): B["w1_" + n] = ((s * .55, -.4, .7), (s * 1.9, -1.1, 1.33), "chest"); B["w2_" + n] = ((s * 1.9, -1.1, 1.33), (s * 3.6, -1.0, 1.15), "w1_" + n); B["w3_" + n] = ((s * 3.6, -.6, 1.15), (s * 6.6, 1.2, 1.2), "w2_" + n); B["leg_" + n] = ((s * .5, 1.4, -.2), (s * .8, 1.4, -1.9), "root"); B["arm_" + n] = ((s * .55, -1., -.1), (s * .8, -1.3, -1.2), "chest")
    finish("draak", B, parts, 1.6)

def rbox(c, s, r, col, m, seg=3):
    """Doos met afgeronde randen."""
    h = np.array(s) / 2; v = [np.array(c) + h * [x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]; o = obj("blok", v, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], None, None, False)
    b = o.modifiers.new("b", "BEVEL"); b.width = r; b.segments = seg; b.limit_method = "NONE"; o = bake(o); paint(o, col); o.data.materials.append(m); o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=.7); return o
def cyl(a, b, r, col, m, n=20, r2=None):
    a, b = np.array(a, float), np.array(b, float); d = (b - a) / np.linalg.norm(b - a); u = np.cross(d, [.1, .2, 1.]); u /= np.linalg.norm(u); w = np.cross(d, u); r2 = r if r2 is None else r2; v = []
    for c, q in ((a, r), (b, r2)): v += [c + (u * math.cos(2 * math.pi * i / n) + w * math.sin(2 * math.pi * i / n)) * q for i in range(n)]
    o = obj("cil", v, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n))[::-1], tuple(range(n, 2 * n))], col, m); o.data.set_sharp_from_angle(angle=.7); return o
def join(name, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); objs[0].name = name; return objs[0]

def camper():
    """Busje van 5,6 m met hefdak. Voorkant naar -y. Losse delen: Koets, Wiel, Koepel, Loop, Raket, Bumper, Pantser1-3."""
    reset(); paintm = mat("lak", .28, .1); glass = mat("glas", .06, .3); rub = mat("rubber", .9); chrome = mat("chroom", .22, .9); dark = mat("kunststof", .7); lamp = mat("koplamp", .1, 0, (1., .93, .78), (1, 1, .95)); red = mat("achterlicht", .2, 0, (.9, .03, .02), (.6, .02, .02)); amber = mat("knipper", .2, 0, (.5, .2, .01), (.8, .3, .02)); wood = mat("doek", .9)
    # doorsneden van de carrosserie: y, halve breedte onder, halve breedte dak, onderkant, taille, dakhoogte
    S = [(-2.80, .70, .60, .50, .84, .92), (-2.74, .86, .74, .42, .95, 1.06), (-2.55, .945, .82, .38, 1.05, 1.17), (-2.2, .97, .83, .38, 1.10, 1.32), (-1.78, .985, .80, .38, 1.13, 1.78), (-1.45, .99, .80, .38, 1.14, 2.02), (-1.0, .995, .81, .38, 1.15, 2.10), (0., 1., .82, .38, 1.15, 2.13), (1.2, 1., .82, .38, 1.15, 2.13), (2.2, .995, .81, .38, 1.15, 2.10), (2.62, .985, .79, .40, 1.14, 2.02), (2.76, .95, .74, .46, 1.12, 1.88), (2.80, .88, .66, .54, 1.08, 1.74)]
    ys = np.array([s[0] for s in S]); Y = np.unique(np.r_[np.linspace(-2.8, 2.8, 113), ys]); v, f = [], []; prof = 30
    def sec(y):
        a, r, lo, be, top = (np.interp(y, ys, [s[i] for s in S]) for i in range(1, 6)); o = []; pts = [(0, lo), (a * .86, lo), (a * .97, lo + .07), (a, lo + .22), (a, be - .06), (a * .985, be), (a * .965, be + .04), (r + (a - r) * .35, be + (top - be) * .62), (r, top - .16), (r * .90, top - .055), (r * .66, top - .012), (0, top + .01)]
        d = np.r_[0, np.cumsum([math.dist(p, q) for p, q in zip(pts, pts[1:])])]; t = np.linspace(0, d[-1], prof); return [(np.interp(x, d, [p[0] for p in pts]), np.interp(x, d, [p[1] for p in pts])) for x in t]
    SEC = [sec(y) for y in Y]
    for y, s in zip(Y, SEC):
        v += [(x, y, z) for x, z in s] + [(-x, y, z) for x, z in s[::-1][1:-1]]
    n = 2 * prof - 2
    for i in range(len(Y) - 1):
        for j in range(n): f.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
    f += [tuple(range(n))[::-1], tuple(range((len(Y) - 1) * n, len(Y) * n))]
    o = obj("Koets", v, f)
    sm = o.modifiers.new("s", "SMOOTH"); sm.iterations = 5; sm.factor = .5; o = bake(o)
    cut = [cyl((s * .60, y, .36), (s * 1.3, y, .36), .435, None, None, 36) for s in (1, -1) for y in (-1.82, 1.62)]
    for c in cut: b = o.modifiers.new("b", "BOOLEAN"); b.object = c; b.operation = "DIFFERENCE"; b.solver = "EXACT"
    o = bake(o); o.name = "Koets"
    for c in cut: bpy.data.objects.remove(c)
    cream = (.62, .56, .44); me = o.data; me.materials.clear(); me.materials.append(mat("koets", .3))
    # UV = (hoogte boven de taille, hoogte van de raamzone); shaders/camper.gdshader tekent daar lak en ramen mee.
    uv = me.uv_layers.new(name="UV")
    for l in me.loops:
        q = me.vertices[l.vertex_index].co; be = np.interp(q.y, ys, [s[4] for s in S]); uv.data[l.index].uv = (q.z - be, 1 - (np.interp(q.y, ys, [s[5] for s in S]) - be))
    paint(o, (.5, .5, .5))
    me.shade_smooth(); me.set_sharp_from_angle(angle=.6); body = [o]
    A = body.append
    W = (.60, .56, .44)
    A(rbox((0, .35, 2.27), (1.44, 3.1, .20), .09, cream, paintm)); A(rbox((0, .35, 2.18), (1.5, 3.16, .07), .02, (.05, .05, .05), dark))
    A(rbox((0, 1.55, 2.39), (.62, .62, .10), .04, (.75, .74, .7), dark)); A(rbox((0, .66, 2.385), (1.1, .9, .04), .012, (.012, .018, .045), glass)); A(cyl((0, -.42, 2.34), (0, -.42, 2.40), .56, (.06, .06, .06), dark, 32))
    for s in (1, -1):
        for y in (-.9, .3, 1.5): A(cyl((s * .72, y, 2.12), (s * .72, y, 2.44), .015, None, chrome, 8))
        A(cyl((s * .72, -1.05, 2.44), (s * .72, 1.75, 2.44), .02, None, chrome, 8))
        A(cyl((s * .60, -2.83, .80), (s * .60, -2.68, .80), .135, None, chrome, 28)); A(cyl((s * .60, -2.845, .80), (s * .60, -2.80, .80), .112, None, lamp, 28)); A(rbox((s * .83, -2.72, .80), (.10, .06, .13), .02, None, amber))
        A(rbox((s * .84, 2.79, .98), (.13, .05, .36), .02, None, red)); A(rbox((s * 1.10, -1.70, 1.30), (.17, .10, .24), .04, (.04, .04, .04), dark)); A(rbox((s * 1.01, -1.72, 1.22), (.12, .05, .04), .01, (.04, .04, .04), dark))
        for y in (-.75, 1.0) if s > 0 else (-.75,): A(rbox((s * 1.0, y - .12, 1.02), (.035, .17, .035), .012, None, chrome))
        A(rbox((s * .55, -2.02, 1.23), (.62, .02, .02), .006, (.02, .02, .02), dark))
    for i in range(4): A(rbox((0, -2.80 - (.012 if i in (1, 2) else 0), .68 + i * .07), (.82, .05, .028), .01, None, chrome if i in (0, 3) else dark))
    A(rbox((0, -2.82, .48), (1.72, .16, .16), .05, (.55, .55, .55), chrome)); A(rbox((0, 2.83, .50), (1.74, .14, .16), .05, None, chrome)); A(rbox((0, 2.835, .80), (.52, .02, .12), .008, (.75, .75, .72), dark)); A(rbox((0, -2.90, .49), (.52, .02, .11), .008, (.75, .75, .72), dark))
    A(cyl((.45, 2.6, .36), (.45, 2.95, .34), .035, None, chrome, 12)); A(rbox((0, 0, .42), (1.7, 3.0, .16), .05, (.02, .02, .02), dark))
    # surfplank en luifel
    A(rbox((-.44, .95, 2.56), (.42, 1.7, .06), .03, (.62, .20, .06), paintm)); A(cyl((1.02, -.9, 2.02), (1.02, 1.8, 2.02), .055, (.45, .38, .26), wood, 12))
    # interieur: stoelen en dashboard
    A(rbox((0, -1.75, 1.13), (1.6, .5, .16), .05, (.03, .03, .03), dark))
    Koets = join("Koets", body)
    # --- wiel
    parts = []; v, f = [], []; prof2 = [(.20, -.10), (.30, -.115), (.355, -.10), (.372, -.055), (.372, .055), (.355, .10), (.30, .115), (.20, .10)]; N = 32
    for i in range(N):
        t = 2 * math.pi * i / N
        for r, x in prof2: v.append((x, r * math.cos(t), r * math.sin(t)))
    for i in range(N):
        for j in range(7): f.append((i * 8 + j, i * 8 + j + 1, (i + 1) % N * 8 + j + 1, (i + 1) % N * 8 + j))
    parts.append(obj("band", v, f, (.018, .018, .019), rub)); parts.append(cyl((-.09, 0, 0), (.085, 0, 0), .225, (.55, .5, .4), paintm, 28)); parts.append(cyl((.08, 0, 0), (.115, 0, 0), .12, None, chrome, 24, .09)); parts += [cyl((.08, .165 * math.cos(a), .165 * math.sin(a)), (.095, .165 * math.cos(a), .165 * math.sin(a)), .02, (.02, .02, .02), dark, 8) for a in np.arange(0, 6.2, math.pi / 4)]; join("Wiel", parts)
    # --- dakkanon: koepel draait, loop kantelt. Oorsprong op het draaipunt.
    gun = mat("wapenstaal", .38, .75); join("Koepel", [cyl((0, 0, 0), (0, 0, .10), .34, (.10, .10, .11), gun, 28), cyl((0, 0, .10), (0, 0, .22), .24, (.07, .075, .07), gun, 24, .20), rbox((.17, 0, .36), (.06, .34, .34), .02, (.09, .10, .085), gun), rbox((-.17, 0, .36), (.06, .34, .34), .02, (.09, .10, .085), gun), rbox((.36, .06, .34), (.22, .40, .26), .03, (.10, .115, .07), gun)])
    join("Loop", [rbox((0, .12, 0), (.22, .70, .20), .04, (.06, .06, .065), gun)] + [cyl((x, -.2, z), (x, -1.15, z), .032, (.05, .05, .055), gun, 12) for x, z in ((.055, .04), (-.055, .04), (0, -.05))] + [cyl((0, -.62, 0), (0, -.68, 0), .11, (.08, .08, .08), gun, 16), cyl((0, -1.08, 0), (0, -1.13, 0), .10, (.08, .08, .08), gun, 16)])
    join("Raketten", [rbox((0, .0, 0), (.46, .9, .44), .04, (.115, .12, .07), gun)] + [cyl((x, -.44, z), (x, -.50, z), .078, (.015, .015, .015), dark, 16) for x in (-.11, .11) for z in (-.1, .1)] + [cyl((x, -.38, z), (x, -.52, z), .05, (.55, .08, .03), paintm, 12, .005) for x in (-.11, .11) for z in (-.1, .1)])
    # --- ramkoevanger en pantserplaten
    st = mat("staal", .45, .8); join("Bumper", [cyl((-.95, -3.02, .5), (.95, -3.02, .5), .06, (.12, .12, .125), st, 12), cyl((-.8, -3.08, .95), (.8, -3.08, .95), .05, (.12, .12, .125), st, 12)] + [cyl((x, -3.02, .5), (x * .85, -3.08, .95), .045, (.12, .12, .125), st, 10) for x in (-.9, -.35, .35, .9)] + [cyl((x, -2.75, .5), (x, -3.02, .5), .05, (.12, .12, .125), st, 10) for x in (-.6, .6)] + [cyl((x, -3.02, .52), (x * 1.04, -3.42, .50), .07, (.30, .27, .22), st, 8, .008) for x in (-.85, -.5, -.17, .17, .5, .85)])
    def plate(y, w, z, h, s): return [rbox((s * 1.055, y, z), (.035, w, h), .012, (.13, .13, .125), st)] + [cyl((s * 1.07, y + a * (w / 2 - .06), z + b * (h / 2 - .06)), (s * 1.095, y + a * (w / 2 - .06), z + b * (h / 2 - .06)), .022, (.2, .2, .2), st, 8) for a in (-1, 1) for b in (-1, 1)]
    join("Pantser1", sum((plate(y, 1.05, .78, .52, s) for s in (1, -1) for y in (-.72, .45)), [])); join("Pantser2", sum((plate(y, .72, 1.58, .22, s) for s in (1, -1) for y in (-1.25, 0., 1.1, 2.05)), []) + sum((plate(2.3, .55, .82, .5, s) for s in (1, -1)), []))
    join("Pantser3", [rbox((0, -1.98, 1.36), (1.35, .04, .07), .012, (.13, .13, .125), st), rbox((0, -1.80, 1.58), (1.3, .04, .06), .012, (.13, .13, .125), st)] + [cyl((x, -2.1, 1.2), (x * .95, -1.62, 1.82), .025, (.13, .13, .125), st, 8) for x in (-.6, -.3, 0, .3, .6)] + [spk for s in (1, -1) for y in np.arange(-1.2, 1.3, .35) for spk in [cyl((s * 1.07, y, .62), (s * 1.30, y, .60), .05, (.28, .26, .22), st, 6, .006)]])
    print("camper", {o.name: len(o.data.polygons) for o in bpy.context.scene.objects}); save("camper")

for n in (sys.argv[1:] or ["tibicena", "hagedis", "trol", "draak", "camper"]): globals()[n]()
