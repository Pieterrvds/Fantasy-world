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
    if x.ndim == 1 and not n.startswith("loop_"):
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
# --- tweede ronde: varianten, omgeving, voorwerpen en doorlopende geluiden
def bp(x, lo, hi, o=2): return filt(x, lo, hi, o)
def ring(d, fs, k): return sum(np.sin(2 * np.pi * f * t(d) + i) * np.exp(-t(d) * k * (1 + i * .35)) / (1 + i * .5) for i, f in enumerate(fs))
def loop(n, d, spec, mod=None, peak=.7, q=.4):
    """Naadloos: ruis met een eigen klankkleur, gemaakt in het frequentiegebied."""
    N = int(d * R); f = np.fft.rfftfreq(N, 1 / R); x = np.fft.irfft(np.fft.rfft(rng.standard_normal(N)) * spec(np.maximum(f, 1.)), N); x /= x.std()
    if mod is not None: x = x * mod(np.arange(N) / N)
    save(n, x, peak, q)
def bump(c, w): return lambda f: np.exp(-(np.log2(f / c) / w) ** 2)
def cyc(k, ph=0.): return lambda u: np.sin(2 * np.pi * (k * u + ph))
def call(notes, vib=0., harm=(1.,), a=.01):
    """Roep van een dier: lijst van (begin, duur, f0, f1, sterkte)."""
    o = np.zeros(int((max(n[0] + n[1] for n in notes) + .05) * R))
    for s0, d, f0, f1, g in notes:
        x = t(d); f = f0 + (f1 - f0) * x / d; f = f * (1 + vib * np.sin(2 * np.pi * 28 * x)); p = 2 * np.pi * np.cumsum(f) / R
        y = sum(h * np.sin(p * (i + 1)) for i, h in enumerate(harm)) * np.minimum(1, x / a) * np.minimum(1, (d - x) / (d * .4)) * g; i = int(s0 * R); o[i:i + len(y)] += y
    return o
def growl2(f0, f1, d, rough, form, hiss=.2, wob=5.):
    x = t(d); f = f0 + (f1 - f0) * x / d + f0 * .07 * np.sin(2 * np.pi * wob * x) + f0 * .05 * filt(noise(d), None, 30) * 6
    p = 2 * np.pi * np.cumsum(f) / R; s = sum(np.sin(p * k + k) / k ** .8 for k in range(1, 14)); s = drive(s * (1 + rough * np.sin(p * .5 + 1.5 * np.sin(p * .25))) + hiss * noise(d) * 2, 1.2)
    y = sum(sosfilt(butter(2, [c * .8 / (R / 2), c * 1.25 / (R / 2)], "bandpass", output="sos"), s) * g for c, g in form); return y * np.minimum(1, x / .05) * np.minimum(1, (d - x) / (d * .4)) ** 1.2

def variants():
    U = rng.uniform
    for v in (2, 3, 4):
        lo = U(170, 230); save(f"rifle{v}", reverb(drive(mix(noise(.05) * env(.05, .0005) * U(1.7, 2.3), filt(noise(.28), 180, U(2900, 4300)) * env(.28, .001), sweep(lo * np.exp(-t(.18) * 14) + 48, .18) * env(.18, .001)), U(1.6, 2.1)), U(.6, .95), U(.2, .32)), .6)
        save(f"cannon{v}", drive(mix(filt(noise(.04), 500) * env(.04, .0004) * U(1.4, 1.9), filt(noise(.17), 110, U(1800, 2600)) * env(.17, .001), sweep(U(118, 145) * np.exp(-t(.16) * 12) + 41, .16) * env(.16, .001) * 1.4), U(2., 2.5)), .55)
    for v in (2, 3):
        d = U(2.4, 3.2); save(f"boom{v}", reverb(drive(filt(noise(d), None, U(700, 1200)) * np.exp(-t(d) * U(2.6, 3.6)) * 3 + sweep(U(62, 84) * np.exp(-t(d) * 3) + 25, d) * np.exp(-t(d) * 2.5) * 1.6 + filt(noise(d), 1500) * np.exp(-t(d) * 24), 1.7), 2., .35, 2500))
        save(f"hit{v}", mix(filt(noise(.12), 180, U(1200, 2100)) * env(.12, .001), sweep(U(200, 290) * np.exp(-t(.1) * 18) + 75, .1) * env(.1)))
        save(f"bite{v}", mix(filt(noise(.24), 280, U(2100, 3200)) * env(.24, .004), late(filt(noise(.12), 900, 5200) * env(.12, .001), U(.04, .09)), sweep(U(95, 130) - 200 * t(.25), .25) * env(.25)))
        save(f"crunch{v}", reverb(drive(mix(filt(noise(.35), 80, 1100) * env(.35, .001) * 2, *[late(filt(noise(.05), 700, 4500) * env(.05, .001), .02 + U(.02, .05) * i) for i in range(7)], sweep(U(80, 105) * np.exp(-t(.3) * 7) + 35, .3) * env(.3) * 1.6), 1.7), .5, .2))
        save(f"metal{v}", mix(ring(.6, np.array([312, 547, 821, 1290, 1733]) * U(.8, 1.25), 9), filt(noise(.08), 400, 5000) * env(.08, .0005) * 1.6))
        save(f"crash{v}", reverb(mix(ring(1., np.array([187, 331, 529, 911, 1433]) * U(.8, 1.2), 6), filt(noise(.6), 150, 4200) * env(.6, .001) * 2, *[late(ring(.3, [U(1100, 2900), U(2300, 3600)], 16) * .4, .08 + U(.05, .11) * i) for i in range(6)]), .8, .2))
        save(f"thud{v}", mix(sweep(U(68, 92) * np.exp(-t(.4) * 6) + 32, .4) * env(.4, .002), filt(noise(.3), 60, U(400, 700)) * env(.3, .002)))
        k = U(.86, 1.16)
        save(f"roar_tibicena{v}", reverb(growl2(120 * k, 80 * k, U(.7, 1.3), .8, [(420 * k, 1.), (980 * k, .8), (2100, .4)], .25, U(7, 12)), 1.2, .3)); save(f"die_tibicena{v}", reverb(growl2(330 * k, 120, U(.5, .9), .4, [(600 * k, 1.), (1500, .8)], .2, 7), 1., .3))
        save(f"roar_hagedis{v}", reverb(mix(filt(noise(.9), 1400, U(4200, 6200)) * np.sin(np.pi * t(.9) / .9) * .8, growl2(75 * k, 58, .9, .9, [(300 * k, 1.), (750, .7)], .5, U(9, 16))), .9, .25)); save(f"die_hagedis{v}", reverb(growl2(190 * k, 60, .8, .7, [(420, 1.), (1300 * k, .9)], .7, 8), .9, .3))
        save(f"roar_trol{v}", reverb(growl2(62 * k, 44, U(1.4, 2.2), 1., [(180 * k, 1.4), (430, 1.), (900, .4)], .25, 3), 1.8, .4))
        save(f"roar_draak{v}", reverb(mix(growl2(95 * k, 50, U(2.2, 3.1), 1., [(210, 1.2), (560 * k, 1.), (1250, .7), (2600, .3)], .35, 5), growl2(48, 36, 2.4, 1., [(110, 1.6), (260, 1.)], .1, 3)), 3., .5))

def extra():
    U = rng.uniform
    for v in range(1, 5):
        n = "" if v == 1 else str(v)
        # voetstappen op asfalt en op zand
        save("step_road" + n, mix(bp(noise(.05), 300, 2600) * env(.05, .001), late(bp(noise(.07), 700, 5000) * env(.07, .004) * .35, U(.02, .05)), sweep(U(90, 130), .06) * env(.06, .001) * .5), .5)
        save("step_sand" + n, mix(bp(noise(.16), 500, 4200) * np.sin(np.pi * t(.16) / .16) ** 1.4, late(bp(noise(.1), 1500, 7000) * env(.1, .01) * .4, U(.03, .07))), .45)
        # inslagen: aarde, steen, blik
        save("dirt" + n, mix(bp(noise(.18), 150, 1500) * env(.18, .001), late(bp(noise(.25), 1200, 6000) * env(.25, .004) * .3, .03)), .55)
    for v in range(1, 4):
        n = "" if v == 1 else str(v); k = U(.85, 1.2)
        save("ricochet" + n, reverb(mix(bp(noise(.05), 800, 7000) * env(.05, .0005), late(sweep(np.linspace(U(2600, 3900), U(900, 1500), int(.45 * R)), .45) * env(.45, .004) * .45, .01)), .8, .3), .5)
        save("wood" + n, mix(ring(.3, [210 * k, 390 * k, 640 * k, 1010 * k], 26) * 1.3, bp(noise(.22), 250, 3200) * env(.22, .001), *[late(ring(.12, [U(400, 1500), U(700, 2100)], 45) * .5, U(.03, .3)) for i in range(6)]))
        save("plastic" + n, mix(ring(.16, [170 * k, 420 * k, 690 * k], 34), bp(noise(.06), 300, 2400) * env(.06, .001) * .7, late(ring(.12, [190 * k, 460 * k], 40) * .5, U(.12, .2))), .6)
        save("barrel" + n, reverb(mix(ring(.9, [92 * k, 187 * k, 301 * k, 466 * k, 733 * k], 6), bp(noise(.1), 200, 3000) * env(.1, .001)), .6, .2))
        save("rustle" + n, bp(noise(.45), 1500, 8500) * np.abs(filt(noise(.45), None, 28) * 9) * np.sin(np.pi * t(.45) / .45) ** .7, .5)
        save("splat" + n, mix(bp(noise(.3), 120, 1600) * env(.3, .002) * 1.4, late(bp(noise(.2), 700, 3500) * env(.2, .008) * .6, .05), sweep(np.linspace(260, 70, int(.12 * R)), .12) * env(.12)))
        save("shell" + n, mix(ring(.14, [3900 * k, 5600 * k, 7300 * k], 30), late(ring(.1, [4100 * k, 6000 * k], 36) * .6, U(.07, .12)), late(ring(.08, [4300 * k], 40) * .35, U(.16, .2))), .4)
        save("stomp" + n, reverb(mix(sweep(U(58, 74) * np.exp(-t(.5) * 5) + 26, .5) * env(.5, .002) * 1.5, bp(noise(.4), 50, 700) * env(.4, .002)), .6, .2))
        save("paw" + n, mix(bp(noise(.07), 150, 1200) * env(.07, .002), sweep(U(80, 120), .06) * env(.06) * .7), .5)
        save("flap" + n, bp(noise(.5), 60, U(500, 800)) * np.sin(np.pi * np.minimum(1, t(.5) / .42)) ** 2, .8)
        save("whizz" + n, sweep(np.linspace(U(1800, 2300), U(700, 1000), int(.22 * R)), .22) * np.sin(np.pi * t(.22) / .22) ** 2 * .3 + bp(noise(.22), 900, 5000) * np.sin(np.pi * t(.22) / .22) ** 2, .4)
        save("gravel" + n, sum(np.r_[np.zeros(z), y, np.zeros(max(0, int(.6 * R) - z - len(y)))][:int(.6 * R)] for z, y in ((int(U(0, .4) * R), bp(noise(.05), 900, 6000) * env(.05, .001) * U(.3, 1)) for i in range(22))), .5)
    d = 1.2; save("turbo", reverb(mix(bp(noise(d), 250, 5200) * np.minimum(1, t(d) / .06) * np.exp(-t(d) * 2.2) * 1.4, sweep(np.linspace(130, 620, int(d * R)), d) * np.exp(-t(d) * 3) * .5), .8, .25))
    d = .9; save("start", mix(*[late(bp(noise(.07), 120, 1500) * env(.07, .003) * .8, .1 * i) for i in range(4)], late(drive(sum(np.sin(2 * np.pi * 31 * k * t(d) + k) / k for k in range(1, 9)) + noise(d) * .3, 1.) * np.minimum(1, t(d) / .05) * np.exp(-t(d) * 3.4), .4)))
    save("gear", mix(ring(.08, [240, 610, 1400], 50), bp(noise(.06), 200, 2000) * env(.06, .002)), .4)
    save("beep", mix(sweep(1180., .09) * np.minimum(1, (.09 - t(.09)) / .01), late(sweep(1180., .09) * np.minimum(1, (.09 - t(.09)) / .01), .15)) * .6, .4)
    h = lambda f, d: filt((np.sign(np.sin(2 * np.pi * f * t(d))) * .5 + np.sin(2 * np.pi * f * t(d) * 1.003)) * np.minimum(1, t(d) / .01) * np.minimum(1, (d - t(d)) / .03), 200, 3000)
    save("horn2", reverb(mix(*[late(h(f, l), s) for f, s, l in ((262, 0, .1), (262, .13, .1), (262, .26, .1), (349, .39, .26), (440, .72, .24), (262, 1.02, .1), (262, 1.15, .1), (262, 1.28, .1), (349, 1.41, .26), (440, 1.74, .45))]), .5, .12))
    save("horn3", reverb(mix(h(311, .32), h(392, .32), late(mix(h(311, .7), h(392, .7)), .42)), .5, .12))
    save("jump", mix(bp(noise(.14), 300, 1800) * np.sin(np.pi * t(.14) / .14) ** 2, sweep(np.linspace(120, 210, int(.1 * R)), .1) * env(.1) * .3), .4); save("land", mix(bp(noise(.12), 100, 1500) * env(.12, .002), sweep(np.linspace(100, 50, int(.12 * R)), .12) * env(.12)), .55)
    save("combo", reverb(mix(*[late(sweep(f, .4) * env(.4, .002) * .6, .05 * i) for i, f in enumerate((880, 1109, 1319))]), .8, .3), .5)
    save("crit", mix(ring(.3, [1760, 2640, 3960], 12), bp(noise(.05), 900, 6000) * env(.05, .001)), .5)
    save("loot", reverb(mix(*[late(ring(.3, [f, f * 2.01], 12), .05 * i) for i, f in enumerate((1568, 2093, 2637))]), .7, .25), .5)
    # omgeving: losse geluiden
    save("gull", reverb(call([(0, .34, 1500, 2100, 1), (.42, .26, 2050, 1500, 1), (.76, .24, 1950, 1350, .9), (1.06, .22, 1800, 1250, .7)], .03, (1, .6, .4, .2)), 1.6, .4), .5); save("gull2", reverb(call([(0, .5, 1300, 2000, 1), (.6, .45, 1950, 1150, .8)], .02, (1, .5, .35)), 1.6, .4), .5)
    save("owl", reverb(call([(0, .3, 390, 370, .7), (.5, .16, 385, 380, .6), (.75, .7, 400, 350, 1)], .01, (1, .15), .05), 2.4, .5), .5); save("bird", reverb(call([(.12 * i, .09, U(2600, 4200), U(2800, 4900), U(.5, 1)) for i in range(9)], .02), 1.4, .35), .4); save("bird2", reverb(call([(0, .16, 3100, 2500, 1), (.24, .16, 3100, 2500, 1), (.48, .5, 3600, 4100, .8)], .05), 1.4, .35), .4)
    save("goat", reverb(growl2(330, 280, .8, .25, [(700, 1.), (1500, .8), (2700, .4)], .1, 11), .9, .3), .5); save("goat_bell", reverb(mix(*[late(ring(.7, [870 * k, 1410 * k, 2230 * k], 7) * U(.4, 1), z) for k, z in ((1, 0), (1, .33), (1.12, .5), (1, .92), (1.12, 1.3))]), 1.2, .3), .45)
    save("dog", reverb(mix(*[late(growl2(260, 150, .17, .5, [(620, 1.), (1300, .8)], .2, 5), z) for z in (0, .3, .85)]), 1.3, .35), .5); save("rooster", reverb(growl2(520, 640, 1.3, .3, [(1100, 1.), (2200, .8)], .1, 6), 1.5, .4), .4)
    save("bell", reverb(sum(np.r_[late(ring(4., [196, 392, 470, 588, 784, 1047], .8), z), np.zeros(int((2.2 - z) * R) + 9)][:int(6. * R)] for z in (0, 2.)), 2.6, .4), .6)
    d = 4.5; save("thunder", reverb(drive(filt(noise(d), None, 260) * 5 * np.minimum(1, t(d) / .08) * np.exp(-t(d) * .9) * (1 + .7 * filt(noise(d), None, 5) * 14) + filt(noise(d), 300, 2500) * np.exp(-t(d) * 9) * 1.2, 1.2), 3., .5, 1500)); save("ship", reverb(sum(np.sin(2 * np.pi * f * t(2.6)) / (i + 1) for i, f in enumerate((87, 110, 174, 261))) * np.minimum(1, t(2.6) / .3) * np.minimum(1, (2.6 - t(2.6)) / .5), 3.2, .5), .5)
    save("whoosh", bp(noise(.7), 200, 2600) * np.sin(np.pi * t(.7) / .7) ** 2, .5); save("magic", reverb(mix(*[late(sweep(f, 1.4) * env(1.4, .2) * .4, .13 * i) for i, f in enumerate((440, 554, 659, 831, 988, 1319))]), 2.6, .6), .5)
    # doorlopend, zonder naad
    loop("loop_wind", 6., lambda f: bump(330, 1.5)(f), lambda u: 1 + .35 * cyc(2)(u) + .2 * cyc(5, .3)(u)); loop("loop_sea", 9., lambda f: bump(420, 2.1)(f), lambda u: .25 + (.5 + .5 * cyc(2)(u)) ** 2.2 + .35 * (.5 + .5 * cyc(3, .4)(u)) ** 3)
    loop("loop_tyre", 3., lambda f: bump(260, 1.3)(f) + .25 * bump(1400, 1.)(f)); loop("loop_gravel", 4., lambda f: bump(2300, 1.4)(f) + .4 * bump(300, 1.)(f), lambda u: .5 + np.abs(np.interp(u * 1500 % 1500, np.arange(1501), np.r_[(q := rng.uniform(0, 1.6, 1500)), q[0]])) ** 2)
    N = 3 * R; u = np.arange(N) / R; w = sum(a * np.sin(2 * np.pi * f * u + 1.6 * np.sin(2 * np.pi * 7 * u) + i) for i, (f, a) in enumerate(((880, 1.), (1320, .5), (1764, .45), (2650, .2)))); nn = np.fft.irfft(np.fft.rfft(noise(3.)) * bump(1500, .8)(np.maximum(np.fft.rfftfreq(N, 1 / R), 1)), N); save("loop_skid", w * .35 + nn / nn.std() * .6, .6)
    loop("loop_fire", 3., lambda f: bump(300, 1.6)(f) + .15 * bump(2400, 1.)(f), lambda u: 1 + .3 * cyc(11)(u) + .25 * cyc(17, .2)(u) + .2 * cyc(29, .6)(u)); loop("loop_fall", 5., lambda f: bump(900, 2.2)(f), lambda u: 1 + .06 * cyc(3)(u))
    N = 6 * R; u = np.arange(N) / R; c = np.zeros(N)
    for f, r_, ph, a in ((4200, 5, 0, 1.), (4650, 6, .4, .7), (3800, 4, .7, .6)): c += a * np.sin(2 * np.pi * f * u) * (np.maximum(0, np.sin(2 * np.pi * r_ * u + ph * 6)) ** 3) * (.5 + .5 * np.sin(2 * np.pi * 22 * r_ / r_ * u) ** 2) * (.6 + .4 * np.sin(2 * np.pi * u / 6 + ph * 6))
    save("loop_night", c, .4)
    N = int(1. * R); x = np.zeros(N)
    for z, g in ((0, 1.), (.28, .7)): y = sweep(62 * np.exp(-t(.22) * 6) + 34, .22) * env(.22, .004) * g; i = int(z * R); x[i:i + len(y)] += y
    save("loop_heart", x, .8)

def music2():
    """Twee extra stukken: een rustig nachtstuk en een zwaarder stuk voor eindbazen."""
    N = {n: i for i, n in enumerate(["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"])}; hz = lambda s: 440 * 2 ** ((N[s[:-1]] + 12 * (int(s[-1]) + 1) - 69) / 12)
    pc = {}
    def pk(f, d, br=.4):
        k = (round(f, 2), d, br)
        if k not in pc: pc[k] = pluck(f, d, br, .997)
        return pc[k]
    def song(name, bpm, bars, fill, wet, q=.55):
        b = 60 / bpm; L = int(round(bars * 4 * b * R)); tail = R * 5; o = np.zeros((L + tail, 2))
        def put(x, beat, g=1., pan=0.): i = int(round(beat * b * R)); x = x[:L + tail - i]; o[i:i + len(x), 0] += x * g * np.sqrt(.5 - pan * .5) * 1.4; o[i:i + len(x), 1] += x * g * np.sqrt(.5 + pan * .5) * 1.4
        fill(put, b, bars); y = np.stack([reverb(o[:, c], 3., wet, 5000)[:L + tail + R] for c in (0, 1)], 1); y = np.pad(y, ((0, max(0, 2 * L - len(y))), (0, 0))); z = y[:L].copy(); r = y[L:2 * L]; z[:len(r)] += r
        z = np.tanh(z / (np.abs(z).max() * .62)); write_long(f"sounds/{name}.ogg", z / np.abs(z).max() * .82, q)
    def choir(f, d):
        x = t(d); p = 2 * np.pi * f * (x + .0006 * np.sin(2 * np.pi * 4.8 * x)); s = sum(np.sin(p * k + k) / k for k in range(1, 16)) + .5 * sum(np.sin(p * 1.004 * k) / k for k in range(1, 16))
        return (bp(s, 480, 820) + .6 * bp(s, 950, 1300)) * np.minimum(1, x / 1.1) * np.minimum(1, (d - x) / 1.2) * .35
    def night(put, b, bars):
        ch = [("A1", ["E4", "A4", "C5", "E5"]), ("F1", ["F4", "A4", "C5", "F5"]), ("D2", ["D4", "A4", "D5", "F5"]), ("E1", ["E4", "Ab4", "B4", "E5"]), ("A1", ["E4", "A4", "C5", "E5"]), ("G1", ["D4", "G4", "B4", "D5"]), ("F1", ["C4", "F4", "A4", "C5"]), ("E1", ["B3", "E4", "Ab4", "D5"])]
        mel = [("E5", 0, 3), ("F5", 3, 1), ("E5", 4, 2), ("C5", 6, 2), ("D5", 8, 3), ("F5", 11, 1), ("E5", 12, 4), ("A5", 16, 3), ("G5", 19, 1), ("G5", 20, 2), ("D5", 22, 2), ("F5", 24, 2), ("E5", 26, 2), ("D5", 28, 1), ("B4", 29, 1), ("E5", 30, 2)]
        for bar in range(bars):
            ro, no = ch[bar % 8]; B = bar * 4; half = bar // 8
            for i, p in enumerate((0, 1, 2, 3, 2, 1) if half != 1 else (3, 1, 2, 0, 2, 1)): put(pk(hz(no[p]) * (2 if half == 2 and i % 3 == 0 else 1), 2.6), B + i * 4 / 6, .22 + .05 * (i == 0), .4 * (-1) ** i)
            put(pk(hz(ro) * 2, 3.4, .3), B, .5)
            for i, n in enumerate(no[:3]): put(strings(hz(n) / 2, 4 * b + 1., 1.2, i), B, .15, (-.5, 0, .5)[i])
            if half >= 1:
                for i, n in enumerate(no[1:3]): put(choir(hz(n) / 2, 4 * b + 1.), B, .30, (-.3, .3)[i])
            if half: put(drum(46, 1.4, .3), B, .26); put(drum(58, .8, .3), B + 2.5, .10, .2)
            if bar % 4 == 3: put(ring(2.5, [2093, 2637, 3136], 2.4), B + 2, .05, -.4)
        for half in range(1, bars // 8):
            for n, s, d in mel:
                if half == 1: put(strings(hz(n) / 1, d * b + .5, .25, 3), half * 32 + s, .30, .1)
                else: put(pk(hz(n), 2.8, .7), half * 32 + s, .34, -.15); put(strings(hz(n) / 2, d * b + .5, .25, 4), half * 32 + s, .2, .2)
    def boss(put, b, bars):
        ch = [("D2", ["D4", "F4", "A4"]), ("Eb2", ["Eb4", "G4", "Bb4"]), ("D2", ["D4", "F4", "A4"]), ("C2", ["C4", "Eb4", "G4"]), ("Bb1", ["Bb3", "D4", "F4"]), ("G1", ["Bb3", "D4", "G4"]), ("A1", ["A3", "C#4", "E4"]), ("A1", ["Bb3", "C#4", "G4"])]; dr = [drum(56, .8, 1.3), drum(80, .5, 1.6), drum(42, 1.3)]; sh = [shaker(.05 + .01 * i) for i in range(3)]
        for bar in range(bars):
            ro, no = ch[bar % 8]; B = bar * 4; half = bar // 8
            for i, (x, k, g) in enumerate([(0, 2, 1.1), (.5, 0, .6), (1, 1, .8), (1.5, 0, .7), (1.75, 0, .5), (2, 2, .9), (2.5, 0, .6), (3, 1, .9), (3.25, 1, .5), (3.5, 0, .7), (3.75, 1, .6)]): put(dr[k], B + x, g * .6, (-.3, .3)[i % 2])
            f = hz(ro) * 2
            for i in range(16): put(strings(f * (2 if i % 4 == 3 else 1) * (1.0595 if i in (6, 14) else 1), .17, .01, i), B + i * .25, .75 + .3 * (i % 4 == 0), -.25 if i % 2 else .25)
            for i in range(16): put(sh[i % 3], B + i * .25, .08 + .06 * (i % 4 == 2), .3)
            for x, l in ((0, 1.4), (1.5, .4), (2, 1.8)): put(brass(hz(ro), l * b), B + x, .36, -.25); put(brass(hz(ro) * 2, l * b), B + x, .24, .25)
            if half:
                for i, n in enumerate(no): put(choir(hz(n), 4 * b + .5), B, .5, (-.5, 0, .5)[i])
            if bar % 4 == 3:
                for i in range(8): put(dr[1], B + 2 + i * .25, .35 + .07 * i, (-.4, .4)[i % 2])
        for half in range(1, bars // 8):
            for n, s, d in (("D5", 0, 3), ("A4", 3, 1), ("Bb4", 4, 2), ("G4", 6, 2), ("F5", 8, 3), ("D5", 11, 1), ("Eb5", 12, 2), ("C5", 14, 2), ("D5", 16, 2), ("F5", 18, 2), ("G5", 20, 3), ("F5", 23, 1), ("E5", 24, 3), ("C#5", 27, 1), ("A4", 28, 4)): put(brass(hz(n) / 2, d * b * .95), half * 32 + s, .42, .1); put(strings(hz(n), d * b + .2, .05, 2), half * 32 + s, .4, -.2)
    if len(sys.argv) < 3 or sys.argv[2] == "night": song("music_night", 80, 24, night, .38)
    if len(sys.argv) < 3 or sys.argv[2] == "boss": song("music_boss", 132, 24, boss, .24)

if len(sys.argv) < 2 or sys.argv[1] == "fx": effects()
if len(sys.argv) < 2 or sys.argv[1] == "music": music()
if len(sys.argv) < 2 or sys.argv[1] == "variants": variants()
if len(sys.argv) < 2 or sys.argv[1] == "extra": extra()
if len(sys.argv) < 2 or sys.argv[1] == "music2": music2()
