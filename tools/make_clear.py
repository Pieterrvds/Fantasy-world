"""Kaart met de afstand tot de rand van de weg of een vrij plein (0 tot 25,5 m), voor gras en struiken.
godot --headless --path . -s tools/dump_roads.gd -- wegen.json && python3 tools/make_clear.py wegen.json"""
import gzip, json, sys, numpy as np
N, C, H = 1793, 4., 3584.
d = json.load(open(sys.argv[1])); m = np.full((N, N), 25.5, np.float32)
def stamp(ax, az, bx, bz, r0, r1):
    R = max(r0, r1) + 26; x0, x1 = min(ax, bx) - R, max(ax, bx) + R; z0, z1 = min(az, bz) - R, max(az, bz) + R
    i0, i1 = [int(np.clip(round((v + H) / C), 0, N - 1)) for v in (x0, x1)]; j0, j1 = [int(np.clip(round((v + H) / C), 0, N - 1)) for v in (z0, z1)]
    X, Z = np.meshgrid(np.arange(i0, i1 + 1) * C - H, np.arange(j0, j1 + 1) * C - H); dx, dz = bx - ax, bz - az; L = dx * dx + dz * dz
    t = np.clip(((X - ax) * dx + (Z - az) * dz) / L, 0, 1) if L > 0 else 0.
    q = np.hypot(X - ax - dx * t, Z - az - dz * t) - (r0 + (r1 - r0) * t); s = m[j0:j1 + 1, i0:i1 + 1]; np.minimum(s, q, out=s)
p = d["pts"]
for a, b in zip(p, p[1:]):
    if a[3] == b[3]: stamp(a[0], a[1], b[0], b[1], a[2] / 2, b[2] / 2)
for x, z, r in d["keep"]: stamp(x, z, x, z, r, r)
# -12,7 m tot 12,8 m in stappen van 0,1: negatief is op de weg, zo blijft de rand scherp tussen de meetpunten.
open("data/clear.bin", "wb").write(gzip.compress(np.clip((m + 12.7) * 10, 0, 255).astype(np.uint8).tobytes(), 9, mtime=0))
