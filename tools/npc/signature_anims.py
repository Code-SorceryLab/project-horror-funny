"""Signature clips per NPC, keyed on the game skeleton (Unity/Godot Humanoid bone names) with two-bone arm IK.
Imported by anim_people_full.py (--extra) after anim_people.py, so the clips go into the same FBX as the 7 shared clips.
Armature space: +X = the character's left, -Y = ahead, +Z = up. Hand targets are offsets from the character's own bones,
so a gesture fits each body (the hat brim, the glasses, the chin, the lapels)."""
import bpy, math
from mathutils import Vector, Matrix, Quaternion

FPS = 30


def R(axis, deg): return Matrix.Rotation(math.radians(deg), 3, axis)


class Poser:
    def __init__(self, arm):
        self.arm = arm; self.P = arm.pose.bones
        for pb in self.P: pb.rotation_mode = 'QUATERNION'
        self.rest = {b.name: b.head_local.copy() for b in arm.data.bones}
        self.clear = self._clearance(arm)

    def _clearance(self, arm):
        """Sideways wrist offset from each shoulder that keeps a hanging hand outside the hips (measured on the rest mesh)."""
        out = {'Left': 0.10, 'Right': 0.10}
        mesh = next((o for o in bpy.data.objects if o.type == 'MESH' and o.name.endswith('LOD0')
                     and any(m.type == 'ARMATURE' and m.object == arm for m in o.modifiers)), None)
        if mesh is None: return out
        body = {'Hips', 'Spine', 'Chest', 'UpperChest', 'LeftUpperLeg', 'RightUpperLeg'}
        gi = {g.index for g in mesh.vertex_groups if g.name in body}
        M = arm.matrix_world.inverted() @ mesh.matrix_world
        cx = (self.rest['LeftUpperLeg'].x + self.rest['RightUpperLeg'].x) / 2
        cos = [M @ v.co for v in mesh.data.vertices if any(g.group in gi and g.weight > 0.5 for g in v.groups)]
        for side, sg in (('Left', 1), ('Right', -1)):
            sh = self.rest[side + 'UpperArm']
            half = max((sg * (c.x - cx) for c in cos if sh.z - 0.72 < c.z < sh.z - 0.38), default=0.0)
            out[side] = max(0.10, half + 0.045 - sg * (sh.x - cx))
        return out

    def update(self): bpy.context.view_layer.update()

    def reset(self):
        for pb in self.P: pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
        self.update()

    def head(self, b):            # posed joint position, armature space
        return self.P[b].head.copy()

    def delta(self, b):           # armature-space rotation of bone b relative to its rest
        pb = self.P[b]
        return pb.matrix.to_3x3() @ pb.bone.matrix_local.to_3x3().inverted()

    def turn(self, b, Rw):        # rotate bone b by armature-space Rw about its head, on top of its parent's pose
        pb = self.P[b]; Pp = self.delta(pb.parent.name) if pb.parent else Matrix.Identity(3)
        M3 = pb.bone.matrix_local.to_3x3()
        pb.rotation_quaternion = (M3.inverted() @ Pp.inverted() @ Rw @ Pp @ M3).to_quaternion()
        self.update()

    def aim(self, b, child, direction):   # rotate bone b so the joint `child` lies along `direction` from b's head
        pb = self.P[b]; Pp = self.delta(pb.parent.name) if pb.parent else Matrix.Identity(3)
        cur = Pp @ (self.rest[child] - self.rest[b])
        self.turn(b, cur.rotation_difference(direction).to_matrix())

    def aim_dir(self, b, direction):      # rotate a bone with no child joint (hand, foot) to point along `direction`
        pb = self.P[b]; Pp = self.delta(pb.parent.name) if pb.parent else Matrix.Identity(3)
        cur = Pp @ (pb.bone.tail_local - pb.bone.head_local)
        self.turn(b, cur.rotation_difference(direction).to_matrix())

    def touch(self, side, tip, hand_dir, pole):   # put the fingertips on `tip`, the hand pointing along `hand_dir`
        d = Vector(hand_dir).normalized(); L = max(self.P[side + 'Hand'].bone.length, 0.08)
        miss = self.reach(side, tip - d * L, pole); self.aim_dir(side + 'Hand', d)
        return miss

    def leg(self, side, ankle, pole=Vector((0, -1, 0))):   # two-bone leg IK: ankle on `ankle`, knee toward `pole`
        return self.reach(side, ankle, pole, ('UpperLeg', 'LowerLeg', 'Foot'))

    def reach(self, side, target, pole, chain=('UpperArm', 'LowerArm', 'Hand')):  # two-bone IK: end joint on `target`, middle joint toward `pole`
        U, L, H = side + chain[0], side + chain[1], side + chain[2]
        l1 = (self.rest[L] - self.rest[U]).length; l2 = (self.rest[H] - self.rest[L]).length
        S = self.head(U); d = target - S; dist = min(d.length, 0.98 * (l1 + l2)); u = d.normalized()
        a = math.acos(max(-1.0, min(1.0, (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist))))
        v = (pole - pole.dot(u) * u).normalized()
        E = S + l1 * (math.cos(a) * u + math.sin(a) * v); T = S + dist * u
        self.aim(U, L, E - S); self.aim(L, H, T - E)
        return (T - target).length       # how far the wrist stays from the target (0 when it reaches)

    def key(self, f):
        for pb in self.P:
            pb.keyframe_insert('rotation_quaternion', frame=f)
            if pb.name == 'Hips': pb.keyframe_insert('location', frame=f)


def make_clip(poser, name, keys, loop=True):
    """keys: list of (frame, pose_fn); pose_fn(p) poses the rest skeleton. A loop's last key repeats the first."""
    arm = poser.arm
    act = bpy.data.actions.new(name); act.use_fake_user = True
    arm.animation_data_create(); arm.animation_data.action = act
    if act.slots and hasattr(arm.animation_data, 'action_slot'): pass
    miss = 0.0
    snaps = []
    for f, fn in keys:
        poser.reset(); miss = max(miss, fn(poser) or 0.0); poser.key(f)
        snaps.append({pb.name: pb.rotation_quaternion.copy() for pb in poser.P})
    # a loop needs its last pose equal to its first: add a closing key only when the author did not end on the first pose
    if loop and len(keys) > 1 and max(snaps[-1][n].rotation_difference(snaps[0][n]).angle for n in snaps[0]) > 1e-3:
        f = keys[-1][0] + keys[1][0] - keys[0][0]
        poser.reset(); keys[0][1](poser); poser.key(f); keys = list(keys) + [(f, keys[0][1])]
    seq = keys
    if hasattr(arm.animation_data, 'action_slot') and act.slots: arm.animation_data.action_slot = act.slots[0]
    return dict(name=name, frames=int(seq[-1][0]), loop=loop, max_wrist_miss_m=round(miss, 3))


# ---------- pose helpers in body terms ----------
def bones(p):
    hd, ch, sp = p.head('Head'), p.head('Chest'), p.head('Spine')
    return hd, ch, sp

def rest_arms(p):  # arms relaxed at the sides (a softer version of the A-pose)
    for side, s in (('Left', 1), ('Right', -1)):
        sh = p.head(side + 'UpperArm')
        p.reach(side, sh + Vector((s * p.clear[side], -0.02, -0.50)), Vector((s * 0.2, 0.4, 0)))

def spine(p, pitch=0.0, roll=0.0, yaw=0.0, head_pitch=0.0, head_roll=0.0, head_yaw=0.0):
    if pitch or roll or yaw: p.turn('Chest', R('X', pitch) @ R('Y', roll) @ R('Z', yaw))
    if head_pitch or head_roll or head_yaw: p.turn('Head', R('X', head_pitch) @ R('Y', head_roll) @ R('Z', head_yaw))

POLE_DOWN = {'Left': Vector((0.3, 0.3, -1)), 'Right': Vector((-0.3, 0.3, -1))}


# ---------- signature clips ----------
def cris(p):
    out = []
    def pen(dx, dz, look=14):
        def fn(p):
            spine(p, pitch=4, head_pitch=look)
            hd, ch, sp = bones(p)
            p.reach('Left', ch + Vector((0.06, -0.30, -0.10)), POLE_DOWN['Left'])            # the draft
            return p.reach('Right', ch + Vector((-0.06 + dx, -0.30, -0.04 + dz)), POLE_DOWN['Right'])   # the red pen
        return fn
    out.append(make_clip(p, 'red_pen_note', [(0, pen(0, 0)), (12, pen(0.03, 0.01)), (22, pen(-0.02, 0)), (32, pen(0.03, -0.01)),
                                                (42, pen(-0.03, 0.01)), (60, pen(0.04, -0.02)), (75, pen(0, 0)), (90, pen(0, 0, 4))]))
    def wag(w):
        def fn(p):
            spine(p, pitch=5, head_roll=-6 * (1 if w >= 0 else 0.6))
            hd, ch, sp = bones(p)
            rest_arms(p)
            m = p.touch('Right', p.head('RightUpperArm') + Vector((0.06, -0.36, 0.06)), (0.15, -0.25, 0.95), Vector((-0.5, 0.2, -1)))
            p.turn('RightHand', R('Y', 22 * w))
            return m
        return fn
    out.append(make_clip(p, 'careful_son', [(0, wag(0)), (12, wag(1)), (22, wag(-1)), (32, wag(1)), (42, wag(-1)), (55, wag(0)), (75, wag(0))]))
    # ---- possessed (horror): slumped idle, a dragging shamble cycle, a lunge ----
    ank = {sd: p.rest[sd + 'Foot'].copy() for sd in ('Left', 'Right')}
    def limp_arms(p, sway=0.0):
        for side, sg in (('Left', 1), ('Right', -1)):
            sh = p.head(side + 'UpperArm')
            p.reach(side, sh + Vector((sg * max(0.04, p.clear[side] - 0.04) + sway * 0.03, -0.14, -0.52)), Vector((sg * 0.2, 0.5, -0.2)))
    def slump(t):
        def fn(p):
            spine(p, pitch=16, roll=3 * t, head_pitch=22, head_roll=28 + 6 * t)
            limp_arms(p, t)
        return fn
    out.append(make_clip(p, 'possessed_idle', [(0, slump(0)), (40, slump(1)), (80, slump(-0.5)), (120, slump(0))]))
    STRIDE, CYCLE = 0.34, 48       # metres per step, frames per two steps (the cutscene moves Cris forward at about 0.43 m/s)
    def shamble(ph):               # ph 0..1 over the cycle; left steps in the first half, the right foot drags in the second
        def fn(p):
            import math as m
            bob = 0.025 * abs(m.sin(2 * m.pi * ph))
            hb = p.P['Hips']; hb.location = hb.bone.matrix_local.to_3x3().inverted() @ Vector((0, 0, -bob)); p.update()   # the body dips, feet stay down
            spine(p, pitch=18, roll=7 * m.sin(2 * m.pi * ph), head_pitch=20, head_roll=24 + 8 * m.sin(2 * m.pi * ph))
            for side, off in (('Left', 0.0), ('Right', 0.5)):
                q = (ph + off) % 1.0                      # 0..0.5 swing, 0.5..1 stance (planted, slides back)
                if q < 0.5:
                    y = -STRIDE / 2 + STRIDE * (q / 0.5); lift = (0.05 if side == 'Left' else 0.012) * m.sin(m.pi * q / 0.5)
                    y = -y
                else:
                    y = -STRIDE / 2 + STRIDE * ((q - 0.5) / 0.5); lift = 0.0
                a = ank[side] + Vector((0, y, lift))
                p.leg(side, a)
                if side == 'Right': p.turn('RightFoot', R('X', -18))       # the dragged foot, toe down
            limp_arms(p, m.sin(2 * m.pi * ph))
        return fn
    def shamble_reach(ph):   # the RE1 zombie read: hunched, one arm out at chest height, a wide sway, the other arm limp
        def fn(p):
            shamble(ph)(p)
            sw = math.sin(2 * math.pi * ph)
            spine(p, pitch=20, roll=10 * sw, yaw=-6 * sw, head_pitch=22 + 4 * math.sin(4 * math.pi * ph), head_roll=26 + 10 * sw)
            sh = p.head('RightUpperArm')
            return p.reach('Right', sh + Vector((-0.06, -0.44 - 0.03 * sw, -0.10 + 0.03 * math.sin(2 * math.pi * (ph - 0.1)))),
                           Vector((-0.5, 0.2, -1)))
        return fn
    out.append(make_clip(p, 'possessed_shamble', [(f, shamble_reach(f / CYCLE)) for f in range(CYCLE)]))
    def lunge(t):
        def fn(p):
            if t == 0: return slump(0)(p)
            spine(p, pitch=-4, head_pitch=-6)
            for side, sg in (('Left', 1), ('Right', -1)):
                p.reach(side, p.head(side + 'UpperArm') + Vector((sg * 0.02, -0.52, 0.02)), Vector((sg * 0.3, 0.2, -1)))
        return fn
    out.append(make_clip(p, 'lurch', [(0, lunge(0)), (5, lunge(1)), (30, lunge(1))], loop=False))
    return out


def ken(p):
    out = []
    def laugh(b):
        def fn(p):
            spine(p, pitch=-7 - 4 * b, head_pitch=-14 - 6 * b)
            hd, ch, sp = bones(p)
            p.reach('Left', sp + Vector((0.10, -0.17, 0.0 + 0.02 * b)), POLE_DOWN['Left'])
            return p.reach('Right', sp + Vector((-0.10, -0.17, 0.0 + 0.02 * b)), POLE_DOWN['Right'])
        return fn
    out.append(make_clip(p, 'big_laugh', [(0, laugh(0)), (8, laugh(1)), (16, laugh(0)), (24, laugh(1)), (32, laugh(0)), (40, laugh(1)), (55, laugh(0.3)), (75, laugh(0))]))
    def thumbs(up):
        def fn(p):
            spine(p, head_pitch=6 * up)
            rest_arms(p)
            if up: return p.reach('Right', p.head('RightUpperArm') + Vector((-0.10, -0.40, 0.02)), Vector((-0.6, 0.3, -1)))
        return fn
    out.append(make_clip(p, 'thumbs_up', [(0, thumbs(0)), (15, thumbs(1)), (60, thumbs(1)), (78, thumbs(0))], loop=False))
    return out


def annie(p):
    out = []
    def wave(w):
        def fn(p):
            spine(p, roll=-3 * w, head_roll=8)
            rest_arms(p)
            return p.reach('Right', p.head('RightUpperArm') + Vector((-0.22 + 0.09 * w, -0.10, 0.42)), Vector((-1, 0.3, -0.4)))
        return fn
    out.append(make_clip(p, 'festive_wave', [(0, wave(0)), (12, wave(1)), (24, wave(-1)), (36, wave(1)), (48, wave(-1)), (60, wave(0))]))
    def glasses(at):
        def fn(p):
            spine(p, head_pitch=4 * at)
            rest_arms(p)
            if at: return p.touch('Right', p.head('Head') + Vector((-0.01, -0.13, 0.09)), (0.55, -0.3, 0.78), Vector((-0.7, 0.2, -1)))
        return fn
    out.append(make_clip(p, 'adjust_glasses', [(0, glasses(0)), (22, glasses(1)), (45, glasses(1)), (66, glasses(0))], loop=False))
    return out


def ali(p):
    out = []
    def push(at):
        def fn(p):
            spine(p, head_pitch=-4 * at)
            rest_arms(p)
            if at: return p.touch('Right', p.head('Head') + Vector((0.0, -0.13, 0.085)), (0.55, -0.3, 0.78), Vector((-0.7, 0.2, -1)))
        return fn
    out.append(make_clip(p, 'push_glasses', [(0, push(0)), (18, push(1)), (32, push(1)), (50, push(0))], loop=False))
    def think(t):
        def fn(p):
            spine(p, pitch=3, head_pitch=6, head_roll=-6 - 4 * t)
            hd, ch, sp = bones(p)
            p.reach('Left', sp + Vector((-0.04, -0.20, 0.06)), POLE_DOWN['Left'])
            return p.touch('Right', p.head('Head') + Vector((0.0, -0.11, -0.02)), (0.3, -0.2, 0.93), Vector((-0.4, 0.3, -1)))
        return fn
    out.append(make_clip(p, 'think_chin', [(0, think(0)), (45, think(1)), (90, think(0))]))
    return out


def usman(p):
    out = []
    def tip(t):
        def fn(p):
            spine(p, head_pitch=14 * t)
            rest_arms(p)
            if t >= 0: return p.touch('Right', p.head('Head') + Vector((-0.02, -0.16, 0.15)), (0.45, -0.45, 0.77), Vector((-0.8, 0.2, -1)))
        return fn
    out.append(make_clip(p, 'tip_hat', [(0, tip(-1)), (20, tip(0)), (32, tip(1)), (44, tip(0)), (64, tip(-1))], loop=False))
    def crossed(s):
        def fn(p):
            spine(p, roll=2 * s, head_roll=-3 * s)
            hd, ch, sp = bones(p)
            p.reach('Left', ch + Vector((-0.13, -0.17, -0.10)), Vector((0.6, 0.2, -1)))
            return p.reach('Right', ch + Vector((0.13, -0.20, -0.06)), Vector((-0.6, 0.2, -1)))
        return fn
    out.append(make_clip(p, 'arms_crossed', [(0, crossed(0)), (60, crossed(1)), (120, crossed(0))]))
    return out


def mariana(p):
    out = []
    def present(t):
        def fn(p):
            spine(p, yaw=-6 * t, head_yaw=-18 * t)
            rest_arms(p)
            if t: return p.reach('Right', p.head('RightUpperArm') + Vector((-0.40, -0.30, -0.06)), Vector((-0.3, 0.4, -1)))
        return fn
    out.append(make_clip(p, 'present', [(0, present(0)), (20, present(1)), (65, present(1)), (85, present(0))], loop=False))
    def blazer(t):
        def fn(p):
            spine(p, head_pitch=3 * t)
            hd, ch, sp = bones(p)
            if t:
                p.reach('Left', ch + Vector((0.08, -0.13, 0.04 - 0.03 * (t - 1))), POLE_DOWN['Left'])
                return p.reach('Right', ch + Vector((-0.08, -0.13, 0.04 - 0.03 * (t - 1))), POLE_DOWN['Right'])
            rest_arms(p)
        return fn
    out.append(make_clip(p, 'adjust_blazer', [(0, blazer(0)), (20, blazer(1)), (35, blazer(2)), (50, blazer(1)), (68, blazer(0))], loop=False))
    return out


def wilson(p):   # senior, navy suit: a formal stance and a look at the time
    out = []
    def behind(s):
        def fn(p):
            spine(p, pitch=-2, head_yaw=6 * s)
            hips = p.head('Hips')
            p.reach('Left', hips + Vector((0.05, 0.17, 0.04)), Vector((1, 0.8, -0.2)))
            return p.reach('Right', hips + Vector((-0.05, 0.17, 0.05)), Vector((-1, 0.8, -0.2)))
        return fn
    out.append(make_clip(p, 'hands_behind_back', [(0, behind(0)), (60, behind(1)), (120, behind(0)), (180, behind(-1)), (240, behind(0))]))
    def watch(t):
        def fn(p):
            spine(p, head_pitch=18 * min(t, 1), head_yaw=8 * min(t, 1))
            rest_arms(p)
            if t:
                sh = p.head('LeftUpperArm')   # wrist in front of the chest, elbow out and down
                miss = p.reach('Left', sh + Vector((-0.13, -0.24, -0.20 + 0.02 * (t - 1))), Vector((1, 0.1, -0.5)))
                p.aim_dir('LeftHand', Vector((-1, -0.25, 0.1)))
                return miss
        return fn
    out.append(make_clip(p, 'check_watch', [(0, watch(0)), (18, watch(1)), (40, watch(2)), (58, watch(1)), (76, watch(0))], loop=False))
    return out


def jp(p):   # long hair, easy smile: tucks his hair back, an open shrug
    out = []
    def tuck(t):
        def fn(p):
            spine(p, head_roll=5 * min(t, 1), head_pitch=-3 * min(t, 1))
            rest_arms(p)
            if t:
                hd = p.head('Head')
                spot = Vector((-0.11, -0.06, 0.15)) if t == 1 else Vector((-0.11, 0.03, 0.12))   # temple, then behind the ear
                return p.touch('Right', hd + spot, (-0.15, 0.35, 0.92), Vector((-1, 0.2, -0.7)))
        return fn
    out.append(make_clip(p, 'hair_tuck', [(0, tuck(0)), (16, tuck(1)), (30, tuck(2)), (42, tuck(2)), (60, tuck(0))], loop=False))
    def shrug(t):
        def fn(p):
            spine(p, pitch=-3 * t, head_roll=7 * t, head_pitch=-4 * t)
            if not t:
                rest_arms(p); return
            for side, s in (('Left', 1), ('Right', -1)):
                p.reach(side, p.head(side + 'UpperArm') + Vector((s * 0.15, -0.27, -0.36)), Vector((s * 0.5, 0.9, -0.4)))
                p.aim_dir(side + 'Hand', Vector((s * 0.8, -0.5, 0.15)))
        return fn
    out.append(make_clip(p, 'shrug', [(0, shrug(0)), (14, shrug(1)), (34, shrug(1)), (50, shrug(0))], loop=False))
    return out


# ---------- survival horror set (local demo only): player locomotion and damage, enemy grab ----------
def _hips(p, dz=0.0, dy=0.0, dx=0.0):   # move the pelvis in armature space (Z up, -Y ahead); feet stay where leg IK puts them
    hb = p.P['Hips']; hb.location = hb.bone.matrix_local.to_3x3().inverted() @ Vector((dx, dy, dz)); p.update()


def _cycle(p, ph, stride, lift, swing_arms, drag=None):
    """One frame of an in-place gait at phase ph (0..1, two steps). The stance foot slides back, the swing foot moves ahead."""
    ank = {sd: p.rest[sd + 'Foot'] for sd in ('Left', 'Right')}
    for side, off in (('Left', 0.0), ('Right', 0.5)):
        q = (ph + off) % 1.0
        if q < 0.5:   # swing: from behind to ahead, lifted; the toes still down at the start, up just before the heel lands
            u = q / 0.5
            y = stride / 2 - stride * u
            up = (lift * (0.25 if side == drag else 1.0)) * math.sin(math.pi * u)
            pitch = -20 * (1 - u) ** 3 + 12 * u ** 3
        else:         # stance: planted, slides from ahead to behind; heel strike flattens, then the heel rises for toe-off
            u = (q - 0.5) / 0.5
            y = -stride / 2 + stride * u
            rise = max(0.0, (u - 0.7) / 0.3) if stride > 0 else 0.0
            up = 0.03 * rise
            pitch = 12 * (1 - min(u / 0.15, 1.0)) - 20 * rise
        p.leg(side, ank[side] + Vector((0, y, up)))
        if stride > 0 and side != drag: p.turn(side + 'Foot', R('X', pitch))
    for side, sg, off in (('Left', 1, 0.5), ('Right', -1, 0.0)):   # each arm swings with the opposite leg, a little behind it
        a = math.sin(2 * math.pi * (ph + off - 0.05))
        sh = p.head(side + 'UpperArm')
        bx, by, bz = swing_arms
        fwd = max(0.0, a)   # the elbow bends more as the arm swings forward
        p.reach(side, sh + Vector((sg * max(bx, p.clear[side]), by * a - 0.03 * fwd, bz + 0.07 * fwd)), Vector((sg * 0.2, 0.5, -0.4)))


def _run_arms(p, ph):
    """Running arms: elbows bent about 90 degrees and pointing back, hands pumping from chest height in front to behind
    the hip, close to the body (outside the hips only when they pass them)."""
    for side, sg, off in (('Left', 1, 0.5), ('Right', -1, 0.0)):
        a = math.sin(2 * math.pi * (ph + off - 0.06))
        fwd, back = max(0.0, a), max(0.0, -a)
        sh = p.head(side + 'UpperArm')
        x = sg * (0.06 + (max(p.clear[side], 0.10) - 0.06) * back)
        y = -0.27 * fwd + 0.19 * back                     # -Y is ahead
        z = -0.30 + 0.13 * fwd - 0.05 * back
        p.reach(side, sh + Vector((x, y, z)), Vector((sg * 0.25, 1.0, -0.35)))
        p.aim_dir(side + 'Hand', Vector((sg * -0.15, -0.6, 0.55)).normalized())   # loose fists, knuckles ahead


def survivor(p):
    out = []
    def gait(stride, lift, bob, pitch, arms, drag=None, hurt=False, running=False):
        def at(ph):
            def fn(p):
                sw = math.sin(2 * math.pi * ph)
                # the pelvis drops at double support, shifts over the stance foot and twists with the swinging leg
                _hips(p, dz=-bob * (0.5 + 0.5 * math.cos(4 * math.pi * ph)), dx=-0.016 * sw)
                p.turn('Hips', R('Z', -5 * sw))
                # the chest twists the other way, the head stays on the walking line
                spine(p, pitch=pitch + (6 if hurt else 0), roll=(4 if hurt else 1.5) * sw,
                      yaw=8 * sw, head_pitch=(8 if hurt else 0), head_yaw=-2.5 * sw)
                _cycle(p, ph, stride, lift, arms, drag)
                if running:
                    _run_arms(p, ph)
                if hurt:   # left hand holds the right side
                    hd, ch, sp = bones(p)
                    return p.reach('Left', sp + Vector((-0.14, -0.17, 0.03)), POLE_DOWN['Left'])   # on the hoodie, not in it
            return fn
        return at
    walk = gait(0.50, 0.07, 0.02, 3, (0.05, 0.16, -0.52))
    run = gait(0.80, 0.19, 0.06, 15, (0.09, 0.22, -0.32), running=True)
    back = gait(0.34, 0.05, 0.015, -2, (0.05, 0.08, -0.52))
    limp = gait(0.36, 0.06, 0.03, 8, (0.05, 0.10, -0.52), drag='Right', hurt=True)
    out.append(make_clip(p, 'walk', [(f, walk(f / 34)) for f in range(34)]))
    out.append(make_clip(p, 'run', [(f, run(f / 22)) for f in range(22)]))
    out.append(make_clip(p, 'walk_back', [(f, back(1 - f / 38)) for f in range(38)]))
    out.append(make_clip(p, 'walk_hurt', [(f, limp(f / 46)) for f in range(46)]))
    def step_in_place(ph):
        def fn(p):
            _hips(p, dz=-0.01 * (0.5 + 0.5 * math.cos(4 * math.pi * ph)))
            _cycle(p, ph, 0.0, 0.05, (0.06, 0.03, -0.52))
        return fn
    out.append(make_clip(p, 'turn_in_place', [(f, step_in_place(f / 30)) for f in range(30)]))
    def flinch(t):
        def fn(p):
            spine(p, pitch=-14 * t, head_pitch=-16 * t, roll=-5 * t)
            if not t: rest_arms(p); return
            hd, ch, sp = bones(p)
            p.reach('Left', ch + Vector((0.12, -0.24, 0.04 * t)), POLE_DOWN['Left'])
            p.reach('Right', ch + Vector((-0.12, -0.24, 0.04 * t)), POLE_DOWN['Right'])
        return fn
    out.append(make_clip(p, 'hurt', [(0, flinch(0)), (5, flinch(1)), (12, flinch(0.8)), (26, flinch(0))], loop=False))
    def struggle(t, push=False):
        def fn(p):
            spine(p, pitch=-6, yaw=14 * t, head_pitch=-10, head_yaw=-20 * t)
            hd, ch, sp = bones(p)
            reach = -0.46 if push else -0.30
            p.reach('Left', ch + Vector((0.12, reach, 0.10)), POLE_DOWN['Left'])
            p.reach('Right', ch + Vector((-0.12, reach, 0.10)), POLE_DOWN['Right'])
        return fn
    out.append(make_clip(p, 'grabbed', [(0, flinch(0)), (5, struggle(0)), (12, struggle(1)), (20, struggle(-1)), (28, struggle(1)),
                                        (34, struggle(0)), (40, struggle(0, push=True)), (52, flinch(0))], loop=False))
    def fall(t):
        def fn(p):
            ank = {sd: p.rest[sd + 'Foot'] for sd in ('Left', 'Right')}
            _hips(p, dz=-0.78 * t, dy=-0.10 * t)
            spine(p, pitch=70 * t * t, head_pitch=20 * t, roll=6 * t)
            for side in ('Left', 'Right'):
                p.leg(side, ank[side] + Vector((0, 0.05 * t, 0)), Vector((0, -1, 0.2)))
            for side, sg in (('Left', 1), ('Right', -1)):
                sh = p.head(side + 'UpperArm')
                p.reach(side, sh + Vector((sg * 0.10, -0.25 - 0.20 * t, -0.50 + 0.05 * t)), Vector((sg * 0.3, 0.4, -1)))
        return fn
    out.append(make_clip(p, 'death', [(0, fall(0)), (10, fall(0.35)), (20, fall(0.7)), (32, fall(1.0)), (60, fall(1.0))], loop=False))
    def crouch(t, reach=False):
        def fn(p):
            ank = {sd: p.rest[sd + 'Foot'] for sd in ('Left', 'Right')}
            _hips(p, dz=-0.48 * t, dy=0.08 * t)
            spine(p, pitch=50 * t, head_pitch=10 * t)
            for side in ('Left', 'Right'):
                p.leg(side, ank[side], Vector((0, -1, 0.3)))
            rest_arms(p)
            if reach:
                return p.reach('Right', ank['Right'] + Vector((-0.04, -0.30, 0.22)), Vector((-0.4, 0.3, -1)))
        return fn
    out.append(make_clip(p, 'pickup', [(0, crouch(0)), (14, crouch(1)), (20, crouch(1, True)), (30, crouch(1, True)), (44, crouch(0))], loop=False))
    return out


def enemy_extra(p):   # the possessed lab head grabs and bites, then gets shoved off
    out = []
    def bite(b):
        def fn(p):
            spine(p, pitch=12 + 10 * b, head_pitch=10 + 26 * b, head_roll=10)
            for side, sg in (('Left', 1), ('Right', -1)):
                p.reach(side, p.head(side + 'UpperArm') + Vector((sg * 0.06, -0.46, 0.0)), Vector((sg * 0.4, 0.2, -1)))
        return fn
    out.append(make_clip(p, 'grab', [(0, bite(0)), (6, bite(0)), (12, bite(1)), (18, bite(0.2)), (24, bite(1)), (30, bite(0.2)),
                                     (36, bite(1)), (44, bite(0))], loop=False))
    def stagger(t):
        def fn(p):
            spine(p, pitch=-16 * t + 12 * (1 - t), head_pitch=-20 * t + 20 * (1 - t), roll=8 * t)
            for side, sg in (('Left', 1), ('Right', -1)):
                sh = p.head(side + 'UpperArm')
                p.reach(side, sh + Vector((sg * (0.10 + 0.15 * t), -0.20, -0.35 + 0.20 * t)), Vector((sg * 0.5, 0.3, -0.6)))
        return fn
    out.append(make_clip(p, 'shoved', [(0, stagger(0.3)), (5, stagger(1)), (16, stagger(0.8)), (30, stagger(0))], loop=False))
    return out


SIGNATURES = {'Cris': cris, 'Ken': ken, 'Annie': annie, 'Ali': ali, 'Usman': usman, 'Mariana': mariana, 'Wilson': wilson, 'JP': jp,
              'MarianaDemo': lambda p: mariana(p) + survivor(p), 'CrisDemo': lambda p: cris(p) + enemy_extra(p)}
LOOPING = ['red_pen_note', 'careful_son', 'big_laugh', 'festive_wave', 'think_chin', 'arms_crossed', 'possessed_idle', 'possessed_shamble',
           'hands_behind_back', 'walk', 'run', 'walk_back', 'walk_hurt', 'turn_in_place']


def student(p):   # the open-house visitor (player): an overhand pen stab, feet planted; the pen is a prop in the right hand
    out = []
    def stab(t):   # 0 rest, 1 wind-up (fist cocked by the ear, right shoulder back), 2 thrust (arm out ahead and down); legs stay at rest
        def fn(p):
            if t == 0: rest_arms(p); return
            if t == 1:
                spine(p, pitch=-3, yaw=-14, head_yaw=12)
                p.reach('Left', p.head('LeftUpperArm') + Vector((0.06, -0.26, -0.30)), POLE_DOWN['Left'])
                miss = p.reach('Right', p.head('RightUpperArm') + Vector((-0.05, 0.07, 0.11)), Vector((-1, 0.6, -0.4)))
                p.aim_dir('RightHand', Vector((0.1, -1, 0.25)))   # the pen points ahead, ready to drive forward
                return miss
            if t == 1.5:   # in-between: the fist passes ahead of the face, so the arc runs forward, not up over the head
                spine(p, pitch=3, yaw=2, head_yaw=-2)
                p.reach('Left', p.head('LeftUpperArm') + Vector((0.10, -0.08, -0.40)), POLE_DOWN['Left'])
                miss = p.reach('Right', p.head('RightUpperArm') + Vector((0.02, -0.26, 0.10)), Vector((-1, 0.2, -0.5)))
                p.aim_dir('RightHand', Vector((0.05, -1, -0.15)))
                return miss
            spine(p, pitch=9, yaw=16, head_yaw=-14)
            p.reach('Left', p.head('LeftUpperArm') + Vector((0.13, 0.08, -0.44)), Vector((0.3, 0.4, -1)))
            miss = p.reach('Right', p.head('RightUpperArm') + Vector((0.07, -0.50, -0.12)), Vector((-0.4, 0.3, -1)))
            p.aim_dir('RightHand', Vector((0.05, -1, -0.45)))
            return miss
        return fn
    # 0.7 s at 30 fps: wind-up 0.2 s (6 f), thrust 0.15 s (to f 10.5), recover 0.35 s (to f 21)
    out.append(make_clip(p, 'stab', [(0, stab(0)), (6, stab(1)), (9, stab(1.5)), (11, stab(2)), (21, stab(0))], loop=False))
    return out


SIGNATURES.update({'Student': student, 'StudentDemo': lambda p: student(p) + survivor(p)})


# The lips, from the Head joint at rest (x, forward -y, up z): measured on each rig's head profile. The rigs share one
# skeleton but not one face (Annie's head joint sits above her eyes), so a single offset put some cups at the eye.
MOUTH = {'Ken': (0, -0.112, -0.054), 'Annie': (0, -0.138, -0.180), 'Usman': (0, -0.129, -0.062), 'Mariana': (0, -0.133, -0.040),
         'Ali': (0, -0.163, -0.071), 'JP': (0, -0.142, -0.039), 'Cris': (0, -0.125, -0.012)}


def coffee(p, who):   # a coffee break: the cup held at the chest, lifted to the lips, a sip with the head tipped back, lowered (4 s loop)
    lips_rest = Vector(MOUTH[who])
    def pose(lift, sip=0.0, sway=0.0):
        def fn(p):
            spine(p, pitch=2 - 5 * sip, roll=1.5 * sway, head_pitch=3 - 12 * sip, head_roll=2 * sway)
            hd, ch, sp = bones(p)
            sh = p.head('LeftUpperArm')                       # the free hand hangs relaxed
            p.reach('Left', sh + Vector((p.clear['Left'], -0.03, -0.50)), Vector((0.2, 0.4, 0)))
            # the game keeps the cup upright and tips it toward the face at the top (cup_keeper.gd); its centre is
            # 7.5 cm along the hand from the wrist. At the sip the centre sits 8.5 cm in front of and 2.5 cm under the
            # lips, the fist round its outer side (not across the eyes), so the tipped rim meets the mouth; the hand grips it from the side, the elbow out and forward.
            lips = hd + p.delta('Neck') @ lips_rest              # the neck's turn, not the head's: a low mouth (Annie's) is skinned to the neck
            sip_dir = Vector((0.2, -0.75, 0.6)).normalized()   # fingers forward round the cup: the long fist stays off the face
            rest_dir = Vector((-0.05, -0.55, 0.35)).normalized()
            hand = rest_dir.lerp(sip_dir, lift).normalized()
            low = ch + Vector((-0.10, -0.29, -0.07))
            cup_at_lips = lips + Vector((0.0, -0.085, -0.025))
            tgt = low.lerp(cup_at_lips - 0.075 * sip_dir - Vector((0.035, 0, 0)), lift)   # the cup is 3.5 cm inward of the fist
            m = p.reach('Right', tgt, Vector((-0.6, 0.3, -1)).lerp(Vector((-0.6, -0.5, -1.0)), lift))
            p.aim_dir('RightHand', hand)
            return m
        return fn
    return [make_clip(p, 'drink_coffee', [(0, pose(0)), (20, pose(0, 0, 0.6)), (38, pose(0.85)), (48, pose(1, 1)),
                                          (74, pose(1, 1, -0.4)), (90, pose(0.4)), (104, pose(0, 0, 0.3)), (120, pose(0))])]


for _k in ['Cris', 'Ken', 'Annie', 'Ali', 'Usman', 'Mariana', 'JP']:
    SIGNATURES[_k + 'Coffee'] = (lambda f, k: (lambda p: f(p) + coffee(p, k)))(SIGNATURES[_k], _k)
LOOPING.append('drink_coffee')


def run(arm, name):
    p = Poser(arm)
    made = SIGNATURES[name](p)
    for m in made: m['loop'] = m['name'] in LOOPING
    p.reset(); arm.animation_data.action = None
    return made
