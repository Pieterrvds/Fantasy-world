"""Maakt Pieter: kort bruin haar, stoppels, veldjas met zakken, hemd, bruine broek en leren schoenen.
Uitvoeren: python3 tools/make_pieter.py <map van mpfb2> <map data van MakeHuman> <werkmap voor texturen> (zie people_kit.py)"""
import people_kit

A = "macrodetails/"; C = "expression/units/caucasian/"
people_kit.start("Pieter", [(A + "caucasian-male-young", 1), (A + "universal-male-young-averagemuscle-averageweight", .8), (A + "universal-male-young-maxmuscle-averageweight", .2),
                            (A + "proportions/male-young-averagemuscle-averageweight-idealproportions", .45), ("eyes/l-eye-scale-incr", .15), ("eyes/r-eye-scale-incr", .15),
                            (C + "mouth-corner-puller", .30), (C + "mouth-elevation", .08)], 1.82)
from people_kit import *

HAIR = np.array([.185, .125, .085])

# --- kleren: donkere veldjas, licht hemd met streepje, bruine broek
cl = "clothes/male_casualsuit05/male_casualsuit05"; Z = 1024
a = load(cl + "_diffuse.png", Z); ao = load(cl + "_ao.png", Z, "L")[..., None] if os.path.exists(M + cl + "_ao.png") else 1
yy, xx = np.mgrid[0:Z, 0:Z] / Z; l = lum(a)
jeans = (xx < .59) & (yy > .56)
box = lambda x0, x1, y0, y1: (xx > x0) & (xx < x1) & (yy > y0) & (yy < y1)
shirt = box(0, .165, .11, .22) | box(0, .21, .172, .22) | box(.58, .68, 0, .305) | box(.83, .97, .25, .555) | box(.60, .80, .55, .64)
jacket = ~jeans & ~shirt
full = l > .03
k = np.where(full, l / np.median(l[jacket & full]), 1); k = np.clip(k, .4, 1.5)[..., None]
cloth = np.array([.105, .140, .150]) * k
s_ = np.where(full, l, .1)[..., None]; warm = np.clip(s_ * 2.6, 0, 1); shirtc = np.array([.74, .69, .58]) * (1 - warm) + np.array([.42, .20, .12]) * warm
j = np.where(full, l, np.median(l[jeans & full]))[..., None]; tag = np.clip((a[..., 0] - a[..., 2] - .02) * 5, 0, 1)[..., None]
trousers = np.clip(j, 0, 1) ** 1.25 * np.array([.72, .58, .42]); trousers = trousers * (1 - tag) + a * .7 * tag
save(np.where(jeans[..., None], trousers, np.where(shirt[..., None], shirtc, cloth)) * (.35 + .65 * ao), "kleren.jpg")
fine = np.random.default_rng(1).normal(0, .02, (Z, Z, 1)) * [1, 1, 0]; save(load(cl + "_normal.png", Z) + fine, "kleren_n.jpg")
v, fa, uv, uf, we, gone = fitted(cl)
ank = H["foot_l"][2]
for i, p in enumerate(v):
    if p[2] < ank + .20:  # pijp valt los over de schoen
        c = H["foot_l" if p[0] > 0 else "foot_r"]; o = p[:2] - c[:2]; v[i, :2] += o / np.linalg.norm(o) * .012 * min(1, (ank + .20 - p[2]) / .10)
add("Kleren", v, fa, uv, uf, we, material("stof", "kleren.jpg", .9, normal="kleren_n.jpg"), subd=1)

# --- schoenen van bruin leer
sh = "clothes/shoes01/shoes01"
a = load(sh + "_diffuse.png", 512); yy, xx = np.mgrid[0:512, 0:512] / 512; sock = ((xx > .82) & (yy < .28))[..., None]
save(np.where(sock, lum(a)[..., None] * np.array([.30, .28, .25]), a * np.array([.50, .52, .50])), "schoen.jpg"); save(load(sh + "_normal.png", 512), "schoen_n.jpg")
v, fa, uv, uf, we, g2 = fitted(sh); k = [i for i, f in enumerate(fa) if v[f][:, 2].mean() < ank + .035]; add("Schoenen", v, [fa[i] for i in k], uv, [uf[i] for i in k], we, material("schoen", "schoen.jpg", .5, normal="schoen_n.jpg")); gone |= g2


# --- huid
def hairline(p):
    """0 = huid, 1 = haar. Ruim binnen de rand van het kapsel, want dat verzorgt zelf de overgang."""
    y = p[1] - eyeL[1]; line = eyez + .088 - .9 * max(0, abs(p[0]) - .045) if y < .05 else eyez + .060 - .95 * (y - .05)
    return min(1, max(0, (p[2] - max(line, eyez - .05)) / .014))


front = P[:13380]; cz = front[(np.abs(front[:, 0]) < .012) & (front[:, 2] < eyez - .056) & (front[:, 2] > eyez - .092)]; lipz = cz[cz[:, 1].argsort()[:12], 2].mean()


def beard(p):
    if p[2] < neck + .02 or p[1] > eyeL[1] + .085: return 0
    x = abs(p[0]); z = p[2] - lipz
    if p[1] > eyeL[1] + .035: top = .012 + (p[1] - eyeL[1] - .035) * 1.1          # langs de kaak omhoog naar het oor
    else: top = .021 if x < .030 else .021 - (x - .030) * .8
    w = min(1, max(0, (top - z) / .010)) * min(1, max(0, (p[2] - neck - .02) / .03))
    lips = math.exp(-((x / .026) ** 4 + (z / .009) ** 4))
    return w * (1 - lips)


skin("young_lightskinned_male_diffuse2.png", [.90, .79, .70], gone, hairline, HAIR, beard, sink=.008)
eyes("eyelashes01", "eyebrow009", (.16, .10, .06))

# --- haar: een kapsel met enkele lagen erboven, voor volume bovenop en vooraan
a = load("hair/short02/short02_diffuse.png", Z, "RGBA"); al = a[..., 3:]; k = lum(a)[..., None]; k = k / (k * al).sum() * al.sum()
from_edge = np.clip(al * 2 - .6, 0, 1); k = np.clip(k, .3, 2.2) ** 1.15 * from_edge + 1 - from_edge
save(np.concatenate([HAIR * k, al], -1), "haar.png")
g_ = np.random.default_rng(3)  # plukjes: fijne haartjes in groepjes, en hoger in het kapsel alleen nog de langste
noise = lambda h, w: np.asarray(Image.fromarray((g_.random((h, w)) * 255).astype("uint8")).resize((Z, Z), Image.BICUBIC), float) / 255
height = (noise(Z // 2, Z // 2) * .45 + noise(70, 70) * .55 + (lum(a) / np.median(lum(a)[a[..., 3] > .5]) - 1) * .15)[..., None]
tuft = np.clip((height - .47) * 9, 0, 1); save(np.concatenate([HAIR * k * 1.08, al * tuft], -1), "lok.png")
v, fa, uv, uf, we, _ = fitted("hair/short02/short02"); uv = np.array(uv, float)
# op de middennaad raakt de textuur de doorzichtige rand: schuif ze daar wat naar binnen
mid = {t for f, t_ in zip(fa, uf) for i, t in zip(f, t_) if abs(v[i][0]) < .009 and v[i][2] > eyez - .03}
isl = np.zeros(len(uv), int) - 1; link = [set() for _ in uv]
for t_ in uf:
    for t in t_: link[t].update(t_)
for n in range(len(uv)):
    todo = [n] if isl[n] < 0 else []
    while todo:
        t = todo.pop()
        if isl[t] < 0: isl[t] = n; todo += link[t]
ctr = {n: uv[isl == n].mean(0) for n in set(isl)}
for t in mid: d_ = ctr[isl[t]] - uv[t]; uv[t] += d_ / (np.linalg.norm(d_) + 1e-9) * .022
me = bpy.data.meshes.new("n"); me.from_pydata([tuple(p) for p in v], [], [tuple(f) for f in fa]); me.update(); nn = np.array([q.normal for q in me.vertices])
c0 = np.array([0, eyeL[1] + .08, eyez + .02]); nn *= np.sign((nn * (v - c0)).sum(1))[:, None]
b_ = (v - c0) / np.linalg.norm(v - c0, axis=1)[:, None]; nn = nn * .25 + b_ * .75; nn /= np.linalg.norm(nn, axis=1)[:, None]  # links en rechts lopen in elkaar over
hw = lambda n: [{"head": 1.}] * n
up = np.clip((v[:, 2] - eyez - .045) / .05, 0, 1); fr = np.clip(1 - (v[:, 1] - eyeL[1]) / .09, 0, 1)
v = v - nn * (.0040 * (1 - up))[:, None]  # korter opzij en achteraan
soft(add("Haar", v, fa, uv, uf, hw(len(v)), material("haar", "haar.png", .6, True)), .7)
for i, f in enumerate(fa):  # alles naar buiten gericht, zodat de overkant niet doorschijnt
    q = v[f]
    if np.cross(q[1] - q[0], q[2] - q[0]) @ (q.mean(0) - c0) < 0: fa[i] = f[::-1]; uf[i] = uf[i][::-1]
hm = material("pluk", "lok.png", .6, True); lv, lf, lu, luf, lc = [], [], [], [], []
for q in range(1, 7):
    b0 = len(lv); d_ = nn + np.array([.15, -.30, .45]) * (up * fr)[:, None]
    lv += list(v + d_ * (.0004 + (.0013 + .0009 * fr) * up)[:, None] * q); lf += [[i + b0 for i in f] for f in fa]; u0 = len(lu); lu += list(uv); luf += [[i + u0 for i in f] for f in uf]; lc += [[.76 + .05 * q] * 3] * len(v)
soft(add("Pony", lv, lf, lu, luf, hw(len(lv)), hm, np.clip(lc, 0, 1.1)), .7)

watch((.02, .02, .022), case=(.10, .10, .11), dial=(.03, .05, .05), size=1.3)
finish(apart=["Pony"])
