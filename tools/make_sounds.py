"""Berekent alle muziek en geluiden (geen opnames). Nodig: numpy, scipy, soundfile.
Uitvoeren vanuit de projectmap: python3 tools/make_sounds.py"""
import numpy as np, soundfile as sf, os, sys
from scipy.signal import butter, sosfilt, fftconvolve
R = 44100; rng = np.random.default_rng(7); os.makedirs("sounds", exist_ok=True)
def t(d): return np.arange(int(d * R)) / R
def noise(d): return rng.standard_normal(int(d * R))
def filt(x, lo=None, hi=None, o=2):
    if lo: x = sosfilt(butter(o, lo / (R / 2), "highpass", output="sos"), x)
    if hi: x = sosfilt(butter(o, min(hi, R * .49) / (R / 2), "lowpass", output="sos"), x)
    return x
def env(d, a=.003, r=None, k=5.): x = t(d); return np.minimum(1, x / a) * np.exp(-x * k / (r or d))
def sweep(f, d): return np.sin(2 * np.pi * np.cumsum(np.broadcast_to(f, int(d * R))) / R)
def drive(x, g): return np.tanh(x * g)
def reverb(x, d=1.6, wet=.3, bright=4500):
    h = filt(noise(d), 180, bright) * np.exp(-t(d) * 5.5 / d); h /= np.sqrt((h ** 2).sum()); y = np.zeros(len(x) + len(h) - 1); y[:len(x)] = x; return y + wet * fftconvolve(x, h)
def save(n, x, peak=.85, q=.45):
    x = np.asarray(x); x = x / np.abs(x).max() * peak
    if x.ndim == 1:
        k = int(.01 * R); x[-k:] *= np.linspace(1, 0, k)
    sf.write(f"sounds/{n}.ogg", x, R, format="OGG", subtype="VORBIS", compression_level=1 - q)
def write_long(p, x, c):  # in stukken: libsndfile loopt vast op een lange opname ineens
    with sf.SoundFile(p, "w", R, x.shape[1], format="OGG", subtype="VORBIS", compression_level=c) as f:
        for i in range(0, len(x), 8192): f.write(x[i:i + 8192])
def mix(*a):
    n = max(len(x) for x in a); o = np.zeros(n)
    for x in a: o[:len(x)] += x
    return o
def late(x, d): return np.r_[np.zeros(int(d * R)), x]

def effects():
    save("rifle", reverb(drive(mix(noise(.05) * env(.05, .0005) * 2, filt(noise(.25), 200, 3500) * env(.25, .001), sweep(190 * np.exp(-t(.18) * 14) + 50, .18) * env(.18, .001)), 1.8), .7, .25), .6)
    save("cannon", drive(mix(filt(noise(.04), 500) * env(.04, .0004) * 1.6, filt(noise(.16), 120, 2200) * env(.16, .001), sweep(130 * np.exp(-t(.16) * 12) + 42, .16) * env(.16, .001) * 1.4), 2.2), .55)
    d = 1.6; save("rocket", reverb(filt(noise(d), 150, 2600) * np.minimum(1, t(d) / .03) * np.exp(-t(d) * 2.4) + .6 * filt(noise(d), 40, 220) * np.exp(-t(d) * 3), 1., .3))
    d = 2.6; save("boom", reverb(drive(filt(noise(d), None, 900) * np.exp(-t(d) * 3.2) * 3 + sweep(70 * np.exp(-t(d) * 3) + 26, d) * np.exp(-t(d) * 2.6) * 1.6 + filt(noise(d), 1500) * np.exp(-t(d) * 26), 1.7), 2., .35, 2500))
    save("hit", mix(filt(noise(.12), 200, 1600) * env(.12, .001), sweep(240 * np.exp(-t(.1) * 18) + 80, .1) * env(.1)))
    save("bite", mix(filt(noise(.22), 300, 2600) * env(.22, .004), late(filt(noise(.12), 900, 5200) * env(.12, .001), .06), sweep(110 - 200 * t(.25), .25) * env(.25)))
    save("crunch", reverb(drive(mix(filt(noise(.35), 80, 1100) * env(.35, .001) * 2, *[late(filt(noise(.05), 700, 4500) * env(.05, .001), .02 + .035 * i) for i in range(6)], sweep(90 * np.exp(-t(.3) * 7) + 35, .3) * env(.3) * 1.6), 1.7), .5, .2))
    def metal(d, fs, k): return sum(np.sin(2 * np.pi * f * t(d) + i) * np.exp(-t(d) * (k + i * 1.8)) / (1 + i * .5) for i, f in enumerate(fs))
    save("metal", mix(metal(.6, [312, 547, 821, 1290, 1733, 2411], 9), filt(noise(.08), 400, 5000) * env(.08, .0005) * 1.6))
    save("crash", reverb(mix(metal(1., [187, 331, 529, 911, 1433], 6), filt(noise(.6), 150, 4200) * env(.6, .001) * 2, *[late(metal(.3, [1200 + 400 * i, 2300 + 210 * i], 16) * .4, .1 + .09 * i) for i in range(5)]), .8, .2))
    save("scrape", filt(noise(.35), 1800, 6500) * env(.35, .02, k=4) * (1 + .6 * np.sin(2 * np.pi * 61 * t(.35))))
    save("thud", mix(sweep(80 * np.exp(-t(.4) * 6) + 32, .4) * env(.4, .002), filt(noise(.3), 60, 500) * env(.3, .002)))
    save("splash", reverb(filt(noise(1.3), 350, 5200) * np.minimum(1, t(1.3) / .02) * np.exp(-t(1.3) * 3.4), .8, .3))
    save("door", mix(filt(noise(.12), 90, 900) * env(.12, .001) * 2, late(metal(.15, [420, 890, 1500], 24) * .5, .02), late(sweep(75., .2) * env(.2), .01)))
    save("swap", mix(sweep(520., .1) * env(.1), late(sweep(780., .16) * env(.16), .07)))
    save("deny", mix(sweep(196., .16) * env(.16), late(sweep(147., .24) * env(.24), .12)))
    pl = lambda f, d=1.2: pluck(f, d)
    save("upgrade", reverb(mix(*[late(pl(f), .07 * i) for i, f in enumerate((293.7, 440, 587.3, 740))], metal(.4, [1560, 2490], 14) * .3), 1.2, .35))
    save("click", mix(filt(noise(.02), 1500) * env(.02, .0005), sweep(900., .04) * env(.04)))
    d = .9; h = lambda f: np.sign(np.sin(2 * np.pi * f * t(d))) * .5 + np.sin(2 * np.pi * f * t(d)); save("horn", reverb(filt((h(349) + h(440)) * np.minimum(1, t(d) / .02) * np.minimum(1, (d - t(d)) / .06), 200, 2800), .5, .12))
    d = 1.5; save("steam", filt(noise(d), 2200, 9000) * np.minimum(1, t(d) / .03) * np.exp(-t(d) * 2.6))
    save("stamp", reverb(mix(sweep(95 * np.exp(-t(.3) * 5) + 40, .3) * env(.3) * 1.4, *[late(pl(f, 2.) * .8, .05 + .1 * i) for i, f in enumerate((293.7, 349.2, 440, 587.3))]), 2., .4))
    save("win_event", reverb(mix(*[late(brass(f, .9) * .7, d) for f, d in ((293.7, 0), (349.2, .14), (440, .28), (587.3, .42))], *[late(drum(), x) for x in (0, .28, .42)]), 1.8, .35))
    save("win", reverb(mix(*[late(brass(f, l), d) for f, d, l in ((293.7, 0, .5), (293.7, .3, .4), (293.7, .5, .4), (349.2, .7, .9), (440, 1.4, .9), (587.3, 2.1, 2.6), (440, 2.1, 2.6), (370, 2.1, 2.6), (146.8, 2.1, 2.6))], *[late(drum() * 1.4, x) for x in (0, .3, .5, .7, 1.4, 2.1)]), 2.6, .4))
    save("lose", reverb(mix(*[late(brass(f, 1.6), d) for f, d in ((220, 0), (207.6, .7), (174.6, 1.4), (146.8, 2.1), (73.4, 2.1))], late(drum() * 2, 0), late(drum() * 2, 2.1)), 2.6, .45))
    save("down", mix(sweep(220 * np.exp(-t(.7) * 1.8), .7) * env(.7), filt(noise(.3), 80, 700) * env(.3)))
    save("heal", reverb(mix(*[late(sweep(f, 1.) * env(1., .05) * .5, .08 * i) for i, f in enumerate((587, 740, 880, 1175, 1480))]), 1.6, .5))
    save("gem", reverb(mix(*[late(sweep(f, .8) * env(.8, .001) * .6, .06 * i) for i, f in enumerate((1175, 1760, 2349))]), 1.2, .4))
    d = 1.8; save("pump", mix(metal(.2, [380, 720, 1330], 20), late(filt(noise(d), 120, 900) * (.7 + .3 * np.sin(2 * np.pi * 9 * t(d))) * np.minimum(1, t(d) / .15) * np.exp(-t(d) * .9) * .8, .15)))
    save("ding", reverb(metal(1.2, [1318, 2640, 3960], 4), 1., .3)); save("throw", filt(noise(.5), 200, 1500) * np.sin(np.pi * t(.5) / .5) ** 2)
    def growl(f0, f1, d, rough, form, hiss=.2, wob=5.):
        x = t(d); f = f0 + (f1 - f0) * x / d + f0 * .07 * np.sin(2 * np.pi * wob * x) + f0 * .05 * filt(noise(d), None, 30) * 6
        p = 2 * np.pi * np.cumsum(f) / R; s = sum(np.sin(p * k + k) / k ** .8 for k in range(1, 14)); s = s * (1 + rough * np.sin(p * .5 + 1.5 * np.sin(p * .25))); s = drive(s + hiss * noise(d) * 2, 1.2)
        y = sum(sosfilt(butter(2, [c * .8 / (R / 2), c * 1.25 / (R / 2)], "bandpass", output="sos"), s) * g for c, g in form); return y * np.minimum(1, x / .05) * np.minimum(1, (d - x) / (d * .4)) ** 1.2
    save("roar_tibicena", reverb(growl(120, 85, 1.1, .8, [(420, 1.), (980, .8), (2100, .4)], .25, 9), 1.2, .3)); save("die_tibicena", reverb(growl(330, 120, .7, .4, [(600, 1.), (1500, .8)], .2, 7), 1., .3))
    save("roar_hagedis", reverb(mix(filt(noise(.9), 1400, 5200) * np.sin(np.pi * t(.9) / .9) * .8, growl(75, 60, .9, .9, [(300, 1.), (750, .7)], .5, 13)), .9, .25)); save("die_hagedis", reverb(growl(190, 60, .8, .7, [(420, 1.), (1300, .9)], .7, 8), .9, .3))
    save("roar_trol", reverb(growl(62, 44, 1.9, 1., [(180, 1.4), (430, 1.), (900, .4)], .25, 3), 1.8, .4)); save("die_trol", reverb(mix(growl(70, 30, 1.8, 1., [(170, 1.4), (400, 1.)], .3, 4), late(filt(noise(1.), 60, 1400) * env(1.) * .8, .7)), 1.8, .4))
    save("roar_draak", reverb(mix(growl(95, 52, 2.8, 1., [(210, 1.2), (560, 1.), (1250, .7), (2600, .3)], .35, 5), growl(48, 36, 2.8, 1., [(110, 1.6), (260, 1.)], .1, 3)), 3., .5)); save("die_draak", reverb(growl(160, 34, 3.2, 1., [(200, 1.2), (520, 1.), (1300, .6)], .4, 4), 3., .5))
    # motor: precies herhaalbaar
    n = 40; f = 1 / (.02 * 2); d = n / 25.; x = t(d); s = np.zeros(len(x))
    for k, a in ((1, 1.), (2, 1.3), (3, .6), (4, 1.), (6, .7), (8, .45), (12, .25)): s += a * np.sin(2 * np.pi * 25 * k * x + k * 1.7)
    nn = np.fft.irfft(np.fft.rfft(noise(d)) * np.exp(-((np.fft.rfftfreq(len(x), 1 / R) - 260) / 420) ** 2), len(x)); nn /= nn.std(); s = drive(s * .55 + nn * .35 * (1 + .7 * np.sin(2 * np.pi * 50 * x)), 1.1); s /= np.abs(s).max(); sf.write("sounds/engine.ogg", s * .8, R, format="OGG", subtype="VORBIS", compression_level=.5)

def pluck(f, d, bright=.5, damp=.996):
    n = max(2, int(R / f)); b = rng.uniform(-1, 1, n); b = np.convolve(np.r_[b, b], np.ones(3) / 3 if bright < .6 else [1.], "same")[:n]; N = int(d * R); out = np.empty(N); m = 0
    while m < N:
        k = min(n, N - m); out[m:m + k] = b[:k]; m += k; b = damp * (.5 * b + .5 * np.roll(b, 1))
    return out * np.minimum(1, (d - t(d)[:N]) / .05)
def brass(f, d):
    x = t(d); v = 1 + .004 * np.sin(2 * np.pi * 5.2 * x) * np.minimum(1, x / .4); p = 2 * np.pi * f * np.cumsum(v) / R; a = np.minimum(1, x / .06) * np.minimum(1, (d - x) / min(.25, d * .4))
    return sum(np.sin(p * k) / k ** (1.1 + 1.1 * (1 - a)) for k in range(1, 15)) * a * .5
def strings(f, d, a=.5, seed=0):
    x = t(d); o = np.zeros(len(x))
    for i, c in enumerate((-.006, -.002, .003, .007)):
        p = 2 * np.pi * f * (1 + c) * x + 9.1 * i + seed + .25 * np.sin(2 * np.pi * (4.7 + .3 * i) * x)
        o += sum(np.sin(p * k) / k ** 1.25 for k in range(1, 12))
    return filt(o, None, 3200) * np.minimum(1, x / a) * np.minimum(1, (d - x) / min(.8, d * .45)) * .14
def drum(f=62, d=.7, hard=1.): return drive(mix(sweep(f * (1 + 1.6 * np.exp(-t(d) * 28)), d) * env(d, .002, k=5), filt(noise(.09), 150, 1800) * env(.09, .001) * .6 * hard), 1.4)
def shaker(d=.07): return filt(noise(d), 5000, 12000) * np.sin(np.pi * t(d) / d) ** 2

def music():
    bpm = 104; b = 60 / bpm; bars = 32; L = int(round(bars * 4 * b * R)); tail = R * 4
    N = {n: i for i, n in enumerate(["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"])}
    hz = lambda s: 440 * 2 ** ((N[s[:-1]] + 12 * (int(s[-1]) + 1) - 69) / 12)
    # d-klein met een frygische kleur: Spaans en onheilspellend
    ch = [("D2", ["D4", "F4", "A4", "D5"]), ("Bb1", ["D4", "F4", "Bb4", "D5"]), ("G2", ["D4", "G4", "Bb4", "D5"]), ("A1", ["C#4", "E4", "A4", "E5"]), ("D2", ["D4", "F4", "A4", "D5"]), ("C2", ["C4", "E4", "G4", "C5"]), ("Bb1", ["Bb3", "D4", "F4", "Bb4"]), ("A1", ["A3", "C#4", "E4", "A4"])]
    lay = {}
    def track(n): lay.setdefault(n, np.zeros((L + tail, 2))); return lay[n]
    def put(n, x, beat, g=1., pan=0.):
        o = track(n); i = int(round(beat * b * R)); o[i:i + len(x), 0] += x * g * np.sqrt(.5 - pan * .5) * 1.4; o[i:i + len(x), 1] += x * g * np.sqrt(.5 + pan * .5) * 1.4
    pc = {}
    def pk(f, d, br=.4):
        k = (round(f, 2), d, br)
        if k not in pc: pc[k] = pluck(f, d, br, .9965)
        return pc[k]
    mel = [("A4", 0, 1.5), ("Bb4", 1.5, .5), ("A4", 2, 1), ("F4", 3, 1), ("D5", 4, 2), ("C5", 6, 1), ("Bb4", 7, 1), ("Bb4", 8, 1.5), ("A4", 9.5, .5), ("G4", 10, 2), ("A4", 12, 3), ("C#5", 15, 1), ("D5", 16, 1.5), ("E5", 17.5, .5), ("F5", 18, 2), ("E5", 20, 1), ("C5", 21, 1), ("G4", 22, 2), ("Bb4", 24, 1), ("C5", 25, 1), ("D5", 26, 2), ("C#5", 28, 1.5), ("E5", 29.5, .5), ("A4", 30, 2)]
    dr = [drum(62, .7), drum(78, .5, 1.4), drum(48, 1.1)]; sh = [shaker(.06 + .01 * i) for i in range(3)]
    for bar in range(bars):
        ro, no = ch[bar % 8]; B = bar * 4; half = bar // 8
        # --- rust: timple, bas, strijkers, melodie
        pat = [0, 2, 1, 3, 2, 1, 3, 2]
        for i, p in enumerate(pat): put("calm", pk(hz(no[p]), 1.5), B + i * .5, .20 + .06 * (i % 4 == 0) + rng.uniform(-.02, .02), .35 * (-1) ** i)
        if half in (1, 3):
            for i in (1.75, 3.75): put("calm", pk(hz(no[3]) * 2, .8), B + i, .10, .5)
        put("calm", pk(hz(ro) * 2, 2.6, .3), B, .46); put("calm", pk(hz(ro) * 2, 1.4, .3), B + 2.5, .30)
        for i, n in enumerate(no[:3]): put("calm", strings(hz(n) / (2 if half < 2 else 1), 4 * b + .7, .9, i), B, .17, (-.5, 0, .5)[i])
        if half: 
            for i in range(8): put("calm", sh[i % 3], B + i * .5 + .25, .055 + .03 * (i % 2), .3)
            put("calm", dr[0], B, .22); put("calm", dr[1], B + 2.5, .11, .2)
        # --- gevaar: trommels, jagend strijkersmotief, koper
        for i, (x, k, g) in enumerate([(0, 2, 1.), (.75, 0, .55), (1.5, 0, .7), (2, 1, .8), (2.75, 0, .5), (3, 1, .6), (3.5, 0, .75)] + ([(3.25, 1, .5), (3.75, 1, .6)] if bar % 2 else [])): put("dang", dr[k], B + x, g * .62, (-.25, .25)[i % 2])
        f = hz(ro) * 2
        for i in range(16):
            m = (1, 1, 2, 1, 1.0595 if bar % 4 != 3 else 1.122, 1, 2, 1.189)[i % 8]; x = strings(f * 2 * m, .19, .012, i); put("dang", x, B + i * .25, .62 + .22 * (i % 4 == 0), -.2 if i % 2 else .2)
        for i, n in enumerate((ro, ro)): put("dang", brass(hz(n) * (i + 1), 1.5 * b), B, .34, (-.3, .3)[i])
        if bar % 2 == 1: put("dang", brass(hz(no[2]), .7 * b), B + 2, .26, .3); put("dang", brass(hz(no[1]), 1.1 * b), B + 3, .26, -.3)
        if bar % 8 == 7:
            for i in range(8): put("dang", dr[1], B + 2 + i * .25, .3 + .07 * i, (-.4, .4)[i % 2])
        for i in range(16): put("dang", sh[i % 3], B + i * .25, .07 + .05 * (i % 4 == 2), .35)
    for half in (1, 2, 3):
        for n, s, d in mel:
            f = hz(n)
            if half == 1: put("calm", pk(f, 2.2, .7), half * 32 + s, .34, -.15)
            elif half == 2: put("calm", strings(f, d * b + .35, .12, 3), half * 32 + s, .40, .1)
            else: put("calm", pk(f, 2.2, .7), half * 32 + s, .30, -.15); put("calm", strings(f * 2, d * b + .35, .15, 5), half * 32 + s, .16, .2)
            if half in (1, 3): put("dang", brass(f / (2 if half == 1 else 1), d * b * .95), half * 32 + s, .30, 0)
    for n, wet, name in (("calm", .30, "music_calm"), ("dang", .22, "music_danger")):
        x = lay[n]; y = np.stack([reverb(x[:, c], 2.6, wet, 5200)[:L + tail + R] for c in (0, 1)], 1); y = np.pad(y, ((0, max(0, 2 * L - len(y))), (0, 0)))
        o = y[:L].copy(); r = y[L:2 * L]; o[:len(r)] += r  # de nagalm loopt door in het begin, zo hoor je geen naad
        o = np.tanh(o / (np.abs(o).max() * .62)); write_long(f"sounds/{name}.ogg", o / np.abs(o).max() * .82, .62)
if len(sys.argv) < 2 or sys.argv[1] == "fx": effects()
if len(sys.argv) < 2 or sys.argv[1] == "music": music()
