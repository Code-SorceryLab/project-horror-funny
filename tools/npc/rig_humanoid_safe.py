"""Run the asset pipeline's rig_humanoid.py with one guard on the bind: keep the better of heat and voxel-proxy weights.
Why: on Annie-Lee the proxy transfer left every vertex unweighted while plain heat missed only 1.8 %, and rig_humanoid
kept the proxy; the later nearest-fill then spread 16 skirt vertices' hip weights over the whole body and rig_check passed.
Usage: Blender -b --factory-startup --python-exit-code 1 --python rig_humanoid_safe.py -- --scripts <pipeline scripts dir> <rig_humanoid args>"""
import sys, os, runpy

argv = sys.argv[sys.argv.index('--') + 1:]
SCRIPTS = argv[argv.index('--scripts') + 1]
sys.path.insert(0, SCRIPTS)
import rig_common as C


def bind(o, rig, H):
    st = C.bind_heat(o, rig); st['method'] = 'heat'; heat = dict(st)
    if st['empty_bones'] or st['unweighted_verts'] > 0.002 * len(o.data.vertices):
        saved = {v.index: [(o.vertex_groups[g.group].name, g.weight) for g in v.groups] for v in o.data.vertices}
        names = [g.name for g in o.vertex_groups]
        st = C.bind_proxy(o, rig, voxel=round(0.006 * H, 4)); st['method'] = 'voxel proxy + weight transfer'
        if st['unweighted_verts'] > heat['unweighted_verts'] or len(st['empty_bones']) > len(heat['empty_bones']):
            for g in list(o.vertex_groups): o.vertex_groups.remove(g)
            for n in names: o.vertex_groups.new(name=n)
            for i, ws in saved.items():
                for n, w in ws: o.vertex_groups[n].add([i], w, 'REPLACE')
            filled = C.fill_unweighted(o)
            proxy = dict(st)
            st = C.weight_stats(o, rig); st['method'] = 'heat + nearest fill (proxy was worse)'
            st['filled_verts'] = filled; st['proxy_rejected'] = {k: proxy[k] for k in ('unweighted_verts', 'empty_bones')}
    st['heat_first_try'] = heat
    return st


C.bind = bind
script = os.path.join(SCRIPTS, 'rig_humanoid.py')
i = sys.argv.index('--scripts'); del sys.argv[i:i + 2]
runpy.run_path(script, run_name='__main__')
