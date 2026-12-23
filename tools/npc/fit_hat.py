"""Find the smallest fit of a hat on a head: scale (x/y and z) about the hat's top, then move it so the front band sits at the
hairline, with no head or hair vertex above the band line outside the hat's convex hull (it would poke through).
Usage: python3 -I fit_hat.py VERTS.npz OUT.json [front_band_z] [back_band_z]   (npz: head, hat world vertices, metres)"""
import sys, json
import numpy as np
from scipy.spatial import Delaunay

d = np.load(sys.argv[1]); head, hat = d['head'], d['hat']
FRONT_Z = float(sys.argv[3]) if len(sys.argv) > 3 else 1.70
BACK_Z = float(sys.argv[4]) if len(sys.argv) > 4 else 1.655
top = np.array([0.0, hat[hat[:, 2] > hat[:, 2].max() - 0.01][:, 1].mean(), hat[:, 2].max()])   # pivot: the crown's top
brim_root = hat[(hat[:, 1] < np.percentile(hat[:, 1], 8))][:, 2].min()                         # the band at the front, under the brim
yf, yb = head[:, 1].min(), head[:, 1].max()
def band(y): return FRONT_Z + (BACK_Z - FRONT_Z) * (y - yf) / (yb - yf)                        # the band line slopes down to the back
cover = head[head[:, 2] > band(head[:, 1]) + 0.004]                                            # what the hat must cover

def place(sxy, sz, dy):
    h = (hat - top) * np.array([sxy, sxy, sz]) + top
    dz = FRONT_Z - ((brim_root - top[2]) * sz + top[2])
    return h + np.array([0, dy, dz])

best = None
for sxy in np.arange(0.70, 1.001, 0.01):
    for sz in np.arange(0.70, 1.001, 0.02):
        for dy in np.arange(-0.02, 0.0201, 0.005):
            h = place(sxy, sz, dy)
            out = (Delaunay(h).find_simplex(cover) < 0).mean()
            if out <= 0.0:
                key = (round(sxy, 2), round(sz, 2))
                if best is None or key < best[0]: best = (key, dict(sxy=round(float(sxy), 3), sz=round(float(sz), 3), dy=round(float(dy), 3)))
        if best and best[0][0] < round(sxy, 2): break
    if best: break
assert best, 'no fit covers the head: widen the search'
p = best[1]; h = place(p['sxy'], p['sz'], p['dy'])
p.update(pivot=[round(float(v), 4) for v in top], dz=round(float(FRONT_Z - ((brim_root - top[2]) * p['sz'] + top[2])), 4),
         front_band_z=FRONT_Z, back_band_z=BACK_Z, covered_verts=int(len(cover)),
         hat_bbox=[[round(float(v), 3) for v in h.min(0)], [round(float(v), 3) for v in h.max(0)]],
         head_bbox=[[round(float(v), 3) for v in head.min(0)], [round(float(v), 3) for v in head.max(0)]])
json.dump(p, open(sys.argv[2], 'w'), indent=1)
print(json.dumps(p))
