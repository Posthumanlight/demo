"""Assassin: daggers in both hands, a grip in every clip, and a left-right stab attack.

From the repo root:
blender --background --factory-startup --python raw_assets/f0_empire/units/t4_assassin_build.py --
    raw_assets/f0_empire/units/t4_assassin.glb raw_assets/f0_empire/units/t4_assassin_daggers.blend
    raw_assets/f0_empire/units/t4_assassin_daggers.glb

Rebuilds everything from the untouched Meshy export: tweak the numbers below and re-run. Hand edits to the
.blend are lost on the next run.
The model faces -Y in Blender (+Z in glTF / Godot); Z is up.
"""
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix, Quaternion
from bpy_extras import anim_utils

argv = sys.argv[sys.argv.index("--") + 1:]
RAW, OUT_BLEND = argv[0], argv[1]
OUT_GLB = argv[2] if len(argv) > 2 else None

P = "mixamorig:"
SIDES = ("Left", "Right")
FINGERS = ("Index", "Middle", "Ring", "Pinky")

# ---------------------------------------------------------------- dagger shape (metres, dagger space:
# origin = grip centre, +Y = toward the tip, +X = edge to edge, +Z = flat of the blade)
GRIP_HALF = 0.055
GRIP_R = 0.014
GUARD = (0.11, 0.018, 0.022)      # width (X), height (Y), depth (Z)
BLADE_LEN = 0.40
BLADE_W = 0.052
BLADE_T = 0.012
POMMEL = 0.024
TIP_Y = GRIP_HALF + GUARD[1] + BLADE_LEN   # the blade's tip, in dagger space

# Two materials, so each dagger is two surfaces (Godot ignores glTF vertex colours under a material).
STEEL = ((0.78, 0.80, 0.84, 1.0), 0.6, 0.35)      # base colour, metallic, roughness: blade, guard, pommel
LEATHER = ((0.16, 0.09, 0.05, 1.0), 0.0, 0.8)     # the wrapped grip
STEEL_SLOT, LEATHER_SLOT = 0, 1

# ---------------------------------------------------------------- grip pose
# Curl (degrees) per finger joint 1..3, and the thumb's.
FINGER_CURL = (62.0, 85.0, 55.0)
THUMB_CURL = (20.0, 30.0, 25.0)
# Grip centre, from the knuckle row: along the fingers, toward the palm (metres).
GRIP_ALONG = 0.004
GRIP_PALM = 0.016


def log(*a):
    print("ASSASSIN", *a)


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=RAW)
    for ob in list(bpy.data.objects):
        if ob.name.startswith("Icosphere"):   # importer's bone display shape, not part of the model
            bpy.data.objects.remove(ob)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    body = next(o for o in bpy.data.objects if o.type == "MESH")
    return arm, body


def rest_head(arm, name):
    return arm.matrix_world @ arm.data.bones[P + name].head_local


def rest_tail(arm, name):
    return arm.matrix_world @ arm.data.bones[P + name].tail_local


def hand_frame(arm, side):
    """Rest-pose frame of a hand: fingers direction f, across (pinky -> index) a, palm normal n, knuckle centre m."""
    knuckles = [rest_head(arm, f"{side}Hand{f}1") for f in FINGERS]
    m = sum(knuckles, Vector()) / 4
    f = (rest_tail(arm, f"{side}HandMiddle3") - rest_head(arm, f"{side}HandMiddle1")).normalized()
    a = (rest_head(arm, f"{side}HandIndex1") - rest_head(arm, f"{side}HandPinky1"))
    a = (a - a.dot(f) * f).normalized()
    thumb = rest_head(arm, f"{side}HandThumb1") - m
    n = f.cross(a).normalized()
    if n.dot(thumb) < 0:
        n = -n
    return f, a, n, m


# ---------------------------------------------------------------- daggers

def build_dagger_mesh(name):
    bm = bmesh.new()

    def paint(faces, slot):
        for face in faces:
            face.material_index = slot

    # Grip: hexagonal prism along Y.
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=GRIP_R, radius2=GRIP_R,
                              depth=GRIP_HALF * 2, matrix=Matrix.Rotation(math.radians(-90), 4, "X"))
    paint({f for v in r["verts"] for f in v.link_faces}, LEATHER_SLOT)

    # Guard: a box above the grip.
    gy = GRIP_HALF + GUARD[1] / 2
    r = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, gy, 0)) @ Matrix.Diagonal((*GUARD, 1)))
    paint({f for v in r["verts"] for f in v.link_faces}, STEEL_SLOT)

    # Pommel: a small diamond below the grip.
    py = -GRIP_HALF - POMMEL * 0.45
    r = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=POMMEL / 2,
                                   matrix=Matrix.Translation((0, py, 0)))
    paint({f for v in r["verts"] for f in v.link_faces}, STEEL_SLOT)

    # Blade: diamond cross-section, straight edges, tapering in its last third to the tip.
    y0 = GRIP_HALF + GUARD[1]
    def ring(y, w, t):
        return [bm.verts.new((w / 2, y, 0)), bm.verts.new((0, y, t / 2)),
                bm.verts.new((-w / 2, y, 0)), bm.verts.new((0, y, -t / 2))]
    rings = [ring(y0, BLADE_W, BLADE_T), ring(y0 + BLADE_LEN * 0.68, BLADE_W * 0.86, BLADE_T * 0.9)]
    tip = bm.verts.new((0, y0 + BLADE_LEN, 0))
    blade_faces = [bm.faces.new(list(reversed(rings[0])))]
    for i in range(4):
        j = (i + 1) % 4
        blade_faces.append(bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i])))
        blade_faces.append(bm.faces.new((rings[1][i], rings[1][j], tip)))
    paint(blade_faces, STEEL_SLOT)

    bm.normal_update()
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = False
    return me


def dagger_material(name, spec):
    colour, metallic, roughness = spec
    mat = bpy.data.materials.new(name)
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = colour
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_daggers(arm):
    mats = [dagger_material("DaggerSteel", STEEL), dagger_material("DaggerGrip", LEATHER)]
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()
    daggers = {}
    for side in SIDES:
        f, a, n, m = hand_frame(arm, side)
        centre = m + f * GRIP_ALONG + n * GRIP_PALM
        y = a                       # blade out of the index / thumb side
        x = f                       # edges along the fingers
        z = x.cross(y).normalized()
        x = y.cross(z).normalized()
        basis = Matrix((x, y, z)).transposed()
        world = Matrix.Translation(centre) @ basis.to_4x4()

        me = build_dagger_mesh(f"Dagger{side}")
        for mat in mats:
            me.materials.append(mat)
        ob = bpy.data.objects.new(f"Dagger{side}", me)
        bpy.context.scene.collection.objects.link(ob)
        ob.parent = arm
        ob.parent_type = "BONE"
        ob.parent_bone = P + f"{side}Hand"
        bpy.context.view_layer.update()
        ob.matrix_world = world
        daggers[side] = ob
        log("dagger", side, "centre", tuple(round(v, 3) for v in centre), "blade dir", tuple(round(v, 3) for v in y))
    arm.data.pose_position = "POSE"
    bpy.context.view_layer.update()
    return daggers


# ---------------------------------------------------------------- grip pose

def flex_axis(arm, bone_name, toward):
    """The bone-local axis (+-X / +-Z) whose positive rotation swings the bone's tail toward `toward` (world)."""
    b = arm.data.bones[bone_name]
    rest = (arm.matrix_world.to_3x3() @ b.matrix_local.to_3x3())
    y = rest.col[1].normalized()
    best, best_score = None, -2.0
    for local in (Vector((1, 0, 0)), Vector((-1, 0, 0)), Vector((0, 0, 1)), Vector((0, 0, -1))):
        w = (rest @ local).normalized()
        score = w.cross(y).normalized().dot(toward)
        if score > best_score:
            best, best_score = local, score
    return best, best_score


def grip_rotations(arm):
    """Pose-space quaternions (relative to rest) that close each hand around its dagger's grip."""
    rots = {}
    for side in SIDES:
        f, a, n, m = hand_frame(arm, side)
        for finger in FINGERS:
            for j in range(3):
                name = P + f"{side}Hand{finger}{j + 1}"
                axis, score = flex_axis(arm, name, n)
                rots[name] = Quaternion(axis, math.radians(FINGER_CURL[j]))
        # The thumb closes over the fingers: toward the palm and toward the pinky side.
        for j in range(3):
            name = P + f"{side}HandThumb{j + 1}"
            axis, score = flex_axis(arm, name, (n * 0.3 - a).normalized())
            rots[name] = Quaternion(axis, math.radians(THUMB_CURL[j]))
    return rots


def channelbag(action):
    slot = action.slots[0]
    return anim_utils.action_get_channelbag_for_slot(action, slot)


def apply_grip_to_all_actions(arm, rots):
    for action in bpy.data.actions:
        cb = channelbag(action)
        start, end = action.frame_range
        for name, q in rots.items():
            path = f'pose.bones["{name}"].rotation_quaternion'
            for fc in [fc for fc in cb.fcurves if fc.data_path == path]:
                cb.fcurves.remove(fc)
            for i in range(4):
                fc = cb.fcurves.new(path, index=i, group_name=name)
                fc.keyframe_points.add(2)
                for k, frame in enumerate((start, end)):
                    kp = fc.keyframe_points[k]
                    kp.co = (frame, q[i])
                    kp.interpolation = "LINEAR"
                fc.update()
        log("grip applied to", action.name)


# ---------------------------------------------------------------- attack: right thrust, then left stab

ATTACK_NAME = "Attack_Dual_Stab"
BASE_ACTION = "Idle_5"
BASE_FRAME = 0
# What both blades drive at: an enemy's chest in front of the model (-Y).
TARGET = Vector((0.0, -0.78, 1.08))
REACH = 0.97                       # share of the arm's full length at a full stab

# Key poses. twist: degrees about Z (+ squares the chest up, - blades it more); lean: degrees forward.
# Hands: "base" (as in the idle), "stab" (full reach at TARGET), or a wrist point; aim: blade direction.
FWD = Vector((0, -1, 0.15))
KEYS = [
    # frame, twist, lean, left hand, left aim, right hand, right aim
    (0, None, None, None, None, None, None),                                  # the idle frame itself
    (6, -10, -4, (0.14, -0.36, 1.06), FWD, (-0.22, 0.06, 1.0), FWD),          # coil: rear hand chambered at the ribs
    (10, 42, 12, (0.13, -0.16, 1.1), Vector((0, -1, 0.35)), "stab", None),    # right thrust, left to guard
    (12, 44, 13, (0.13, -0.16, 1.1), Vector((0, -1, 0.35)), "stab", None),
    (15, 0, 4, (0.17, -0.22, 1.02), FWD, (-0.12, -0.14, 1.1), Vector((0, -1, 0.35))),  # recoil, left chambers
    (18, -22, 14, "stab", None, (-0.12, -0.1, 1.1), Vector((0, -1, 0.35))),   # left stab: the impact
    (21, -24, 15, "stab", None, (-0.12, -0.1, 1.1), Vector((0, -1, 0.35))),
    (32, None, None, None, None, None, None),                                 # back to the idle frame
]
IMPACT_FRAME = 18
SPINE_SHARE = (("Spine", 0.25), ("Spine1", 0.3), ("Spine2", 0.45))
NECK_COUNTER = -0.45               # neck turns back by this share of the twist, so the head stays on the target


def update():
    bpy.context.view_layer.update()


def rotate_about_head(pb, rot):
    """Rotate a pose bone (armature space) about its head by a world rotation matrix."""
    head = pb.head.copy()
    pb.matrix = Matrix.Translation(head) @ rot.to_4x4() @ Matrix.Translation(-head) @ pb.matrix
    update()


def point_bone(pb, direction):
    rotate_about_head(pb, pb.y_axis.normalized().rotation_difference(direction.normalized()).to_matrix())


def solve_arm(arm, side, wrist):
    """Two-bone IK: upper arm and forearm reach `wrist`, elbow down and out."""
    upper = arm.pose.bones[P + f"{side}Arm"]
    fore = arm.pose.bones[P + f"{side}ForeArm"]
    s = upper.head.copy()
    l1, l2 = upper.length, fore.length
    to = wrist - s
    d = min(to.length, (l1 + l2) * 0.995)
    u = to.normalized()
    a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    h = math.sqrt(max(l1 * l1 - a * a, 0.0))
    out = 1 if side == "Left" else -1
    pole = Vector((0.55 * out, 0.35, -1.0))
    v = (pole - pole.dot(u) * u).normalized()
    elbow = s + u * a + v * h
    point_bone(upper, elbow - s)
    point_bone(fore, (s + u * d) - fore.head)


def aim_blade(arm, side, direction):
    hand = arm.pose.bones[P + f"{side}Hand"]
    dagger = bpy.data.objects["Dagger" + side]
    blade = dagger.matrix_world.to_3x3().col[1].normalized()
    rotate_about_head(hand, blade.rotation_difference(direction.normalized()).to_matrix())


def capture_pose(arm):
    return {pb.name: (pb.location.copy(), pb.rotation_quaternion.copy(), pb.scale.copy()) for pb in arm.pose.bones}


def restore_pose(arm, pose):
    for pb in arm.pose.bones:
        loc, rot, scale = pose[pb.name]
        pb.location, pb.rotation_quaternion, pb.scale = loc, rot, scale
    update()


def pose_key(arm, twist, lean, hands):
    if twist is None:
        return
    for name, share in SPINE_SHARE:
        rot = (Matrix.Rotation(math.radians(twist * share), 3, "Z")
               @ Matrix.Rotation(math.radians(lean * share), 3, "X"))
        rotate_about_head(arm.pose.bones[P + name], rot)
    rotate_about_head(arm.pose.bones[P + "Neck"], Matrix.Rotation(math.radians(twist * NECK_COUNTER), 3, "Z"))
    for side, (where, aim) in hands.items():
        if where is None or where == "base":
            continue
        if where == "stab":
            shoulder = arm.pose.bones[P + f"{side}Arm"].head
            reach = (arm.pose.bones[P + f"{side}Arm"].length + arm.pose.bones[P + f"{side}ForeArm"].length) * REACH
            line = (TARGET - shoulder).normalized()
            solve_arm(arm, side, shoulder + line * reach)
            aim = line
        else:
            solve_arm(arm, side, Vector(where))
        aim_blade(arm, side, aim)


def build_attack(arm):
    ad = arm.animation_data
    for track in ad.nla_tracks:
        track.mute = True
    base = bpy.data.actions[BASE_ACTION]
    ad.action = base
    ad.action_slot = base.slots[0]
    bpy.context.scene.frame_set(BASE_FRAME)
    update()
    idle = capture_pose(arm)

    action = bpy.data.actions.new(ATTACK_NAME)
    ad.action = action
    previous = {}
    for frame, twist, lean, lw, la, rw, ra in KEYS:
        restore_pose(arm, idle)
        pose_key(arm, twist, lean, {"Left": (lw, la), "Right": (rw, ra)})
        for pb in arm.pose.bones:
            q = pb.rotation_quaternion.copy()
            if pb.name in previous and q.dot(previous[pb.name]) < 0:
                q.negate()          # keep quaternion keys on one hemisphere: no spins between keys
                pb.rotation_quaternion = q
            previous[pb.name] = q
            for path in ("location", "rotation_quaternion", "scale"):
                pb.keyframe_insert(path, frame=frame, group=pb.name)
        if twist is not None:
            for side in SIDES:
                d = bpy.data.objects["Dagger" + side].matrix_world
                tip = d @ Vector((0.0, TIP_Y, 0.0))
                # reach = how far the tip gets in front of the origin (-Y). The visual's strikes are measured by
                # godot_files/tools/measure_unit_contact.gd
                log(f"f{frame} {side} grip", tuple(round(c, 3) for c in d.translation),
                    "blade", tuple(round(c, 2) for c in d.to_3x3().col[1].normalized()),
                    "reach", round(-tip.y, 3))
    ad.action = None
    track = ad.nla_tracks.new()
    track.name = ATTACK_NAME
    track.strips.new(ATTACK_NAME, 1, action)
    log("attack", ATTACK_NAME, "frames", tuple(action.frame_range), "impact share",
        round(IMPACT_FRAME / action.frame_range[1], 3))
    restore_pose(arm, idle)


def export(path):
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for track in arm.animation_data.nla_tracks:
        track.mute = False
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animation_mode="ACTIONS",
                              export_image_format="AUTO", export_yup=True)
    log("exported", path)


# ---------------------------------------------------------------- main

def main():
    arm, body = load()
    for pb in arm.pose.bones:
        assert pb.rotation_mode == "QUATERNION", pb.name
    add_daggers(arm)
    apply_grip_to_all_actions(arm, grip_rotations(arm))
    build_attack(arm)
    if OUT_GLB:
        export(OUT_GLB)
    import os
    os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    log("saved", OUT_BLEND)


main()
