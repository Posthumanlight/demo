"""Katafractes: a lancer on his horse. Rigs the static rider, seats him in the saddle, puts the lance in his hand and
scripts his clips on top of the horse's own.

From the repo root:
blender --background --factory-startup --python raw_assets/f0_empire/units/t5_katafractes_build.py --
    raw_assets/f0_empire/units [<output folder>]

Rebuilds everything from the untouched exports in that folder: tweak the numbers below and re-run. Hand edits to the
.blend are lost on the next run.
    in:  t5_Katafractes_horse.glb       the horse with saddle and stirrups, its skeleton and clips
         t5_Katafractes_human.glb       the rider: one static mesh, no skeleton
         t5_Katafractes_weapon.glb      the lance
    out: t5_katafractes_mounted.blend / .glb   (the .glb is what goes into assets/)
One skeleton, one skinned mesh (two materials: horse, rider): the game reads one of each. The rider's bones start with
`rider_` and hang on the horse's back. The model faces -Y in Blender (+Z in glTF / Godot); Z is up, the ground is 0; his
right hand is at -X. Lengths are metres of the rider's 1.9 m body; the horse is scaled to him.
"""
import bpy, bmesh, sys, os, math
import numpy as np
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree
from bpy_extras import anim_utils

HORSE, HUMAN, WEAPON = ("t5_Katafractes_%s.glb" % n for n in ("horse", "human", "weapon"))
OUT_NAME = "t5_katafractes_mounted"
TEXTURE = 1024                     # pixels: what the game imports at most
FPS = 30                           # the horse's clips are keyed at 30


def log(*a):
    print("KATAFRACTES", *a)


def update():
    bpy.context.view_layer.update()


def smoothstep(x, a, b):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def import_glb(path):
    """Imports a .glb and returns its objects by type, without the importer's bone display shape."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    for ob in [o for o in new if o.name.startswith("Icosphere")]:
        new.remove(ob)
        bpy.data.objects.remove(ob)
    return {kind: next((o for o in new if o.type == kind), None) for kind in ("MESH", "ARMATURE")}


def only_colour(ob, name, size=None):
    """Leaves the mesh's material its colour texture alone (no normal map), at most `size` pixels wide."""
    mat = ob.data.materials[0]
    mat.name = name
    tree = mat.node_tree
    bsdf = tree.nodes["Principled BSDF"]
    colour = bsdf.inputs["Base Color"].links[0].from_node
    for link in list(bsdf.inputs["Normal"].links):
        tree.links.remove(link)
    for node in list(tree.nodes):
        if node.type == "NORMAL_MAP" or (node.type == "TEX_IMAGE" and node != colour):
            tree.nodes.remove(node)
    colour.image.name = name
    if size and colour.image.size[0] > size:
        colour.image.scale(size, size)
        colour.image.pack()


def points_of(me):
    out = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", out)
    return out.reshape(-1, 3)


def activate(ob):
    for other in bpy.context.view_layer.objects:
        other.select_set(other == ob)
    bpy.context.view_layer.objects.active = ob


# ---------------------------------------------------------------- horse
HORSE_SCALE = 1.30                 # to the rider's 1.9 m
HORSE_GROUND = -0.836              # where its hooves stand in the idle, in the export's units
SEAT = Vector((0.0, 0.14, 0.385))  # the saddle's lowest place, in the export's units
SADDLE_BONE = "spine2"             # the bone under the saddle: the rider rides on it
TREAD = Vector((0.262, 0.063, -0.165))   # the left stirrup's tread, in the export's units


def from_horse(p):
    return Vector((p[0], p[1], p[2] - HORSE_GROUND)) * HORSE_SCALE


def load_horse(folder):
    """The horse in our scale, and its clips: {name: [{bone: basis matrix} for every frame]}."""
    parts = import_glb(os.path.join(folder, HORSE))
    arm, body = parts["ARMATURE"], parts["MESH"]
    clips = {}
    for action in list(bpy.data.actions):
        arm.animation_data.action = action
        arm.animation_data.action_slot = action.slots[0]
        start, end = action.frame_range
        frames = []
        for f in range(int(round(end - start)) + 1):
            bpy.context.scene.frame_set(int(round(start)) + f)
            pose = {}
            for pb in arm.pose.bones:
                loc, rot, scale = pb.matrix_basis.decompose()
                pose[pb.name] = Matrix.LocRotScale(loc * HORSE_SCALE, rot, scale)
            frames.append(pose)
        clips[action.name] = frames
    arm.animation_data_clear()
    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
        pb.rotation_mode = "QUATERNION"
    fit = Matrix.Scale(HORSE_SCALE, 4) @ Matrix.Translation((0, 0, -HORSE_GROUND))
    world = arm.matrix_world.copy()
    body_world = body.matrix_world.copy()
    body.parent = None
    arm.matrix_world = Matrix.Identity(4)
    body.matrix_world = Matrix.Identity(4)
    arm.data.transform(fit @ world)
    body.data.transform(fit @ body_world)
    only_colour(body, "Horse", TEXTURE)
    update()
    log("horse", len(body.data.polygons), "faces, clips", {n: len(f) for n, f in clips.items()})
    return arm, body, clips


# ---------------------------------------------------------------- rider's rig
HEIGHT = 1.9
# Joints of the standing rider (left side; the right one mirrors it).
SPINE_JOINTS = {
    "rider_hips": (0.0, 0.03, 0.99), "rider_spine": (0.0, 0.03, 1.12), "rider_chest": (0.0, 0.04, 1.30),
    "rider_neck": (0.0, 0.05, 1.58), "rider_head": (0.0, 0.02, 1.66),
}
HEAD_TOP = (0.0, 0.02, 1.90)
SIDE_JOINTS = {
    "rider_shoulder": (0.05, 0.055, 1.49), "rider_upper_arm": (0.195, 0.055, 1.49),
    "rider_forearm": (0.305, 0.050, 1.235), "rider_hand": (0.378, -0.035, 0.985),
    "rider_thigh": (0.105, 0.03, 0.96), "rider_shin": (0.198, 0.030, 0.515), "rider_foot": (0.232, 0.045, 0.115),
}
TIPS = {"rider_hand": (0.375, -0.055, 0.85), "rider_foot": (0.275, -0.15, 0.03)}
CHAINS = (("rider_shoulder", "rider_upper_arm", "rider_forearm", "rider_hand"), ("rider_thigh", "rider_shin", "rider_foot"))
SIDE_PARENT = {"rider_shoulder": "rider_chest", "rider_thigh": "rider_hips"}
# Between his trunk and his hanging arms: |x| at these heights.
ARM_INSIDE = ((1.00, 1.10, 1.20, 1.27, 1.30, 1.36), (0.285, 0.240, 0.210, 0.220, 0.278, 0.265))
SMOOTH_PASSES = 2
ARMPIT_ROWS, ARMPIT_PASSES = 3, 6
# The skirt: lamellae down to SKIRT[0], leather strips below. It follows the thigh of its side, more and more from the
# first height down to the second.
SKIRT = (1.00, 0.80)
SKIRT_BOTTOM = 0.56
SKIRT_MIDDLE = 0.07                # metres from the middle within which both thighs share it
SKIRT_BACK = (0.05, 0.13)          # behind this it hangs from the hips instead: it lies on the saddle
LEG_RADIUS = 0.088                 # of the trousers under it


def mirrored(p, side):
    return Vector((p[0] if side == "L" else -p[0], p[1], p[2]))


def load_rider(folder):
    ob = import_glb(os.path.join(folder, HUMAN))["MESH"]
    me = ob.data
    me.transform(ob.matrix_world)
    ob.matrix_world = Matrix.Identity(4)
    z = points_of(me)[:, 2]
    me.transform(Matrix.Scale(HEIGHT / (z.max() - z.min()), 4) @ Matrix.Translation((0, 0, -z.min())))
    ob.name = "Rider"
    only_colour(ob, "Rider", TEXTURE)
    return ob


def rider_skeleton():
    data = bpy.data.armatures.new("RiderRig")
    arm = bpy.data.objects.new("RiderRig", data)
    bpy.context.scene.collection.objects.link(arm)
    activate(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    names = list(SPINE_JOINTS)
    for i, name in enumerate(names):
        eb = data.edit_bones.new(name)
        eb.head = SPINE_JOINTS[name]
        eb.tail = SPINE_JOINTS[names[i + 1]] if i + 1 < len(names) else HEAD_TOP
        eb.align_roll(Vector((0, -1, 0)))
        if i:
            eb.parent = data.edit_bones[names[i - 1]]
    for side in "LR":
        for chain in CHAINS:
            for i, name in enumerate(chain):
                eb = data.edit_bones.new(f"{name}.{side}")
                eb.head = mirrored(SIDE_JOINTS[name], side)
                eb.tail = mirrored(SIDE_JOINTS[chain[i + 1]] if i + 1 < len(chain) else TIPS[name], side)
                eb.align_roll(Vector((0, -1, 0)))
                eb.parent = data.edit_bones[f"{chain[i - 1]}.{side}" if i else SIDE_PARENT[name]]
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return arm


def welded(points):
    _, first, inverse = np.unique(np.round(points / 1e-5).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    return points[first], inverse.reshape(-1)


def heat_weights(arm, points, triangles, names):
    """Blender's bone heat on the welded body (the export's is split along its texture seams)."""
    me = bpy.data.meshes.new("Welded")
    me.from_pydata(points.tolist(), [], [t for t in triangles.tolist() if len(set(t)) == 3])
    ob = bpy.data.objects.new("Welded", me)
    bpy.context.scene.collection.objects.link(ob)
    activate(ob)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    weights = np.zeros((len(points), len(names)))
    column = {g.index: names.index(g.name) for g in ob.vertex_groups}
    for v in me.vertices:
        for g in v.groups:
            weights[v.index, column[g.group]] = g.weight
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    return weights


def segment_distance(points, a, b):
    a, b = np.array(a), np.array(b)
    t = np.clip((points - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(points - (a + t[:, None] * (b - a)), axis=1)


def skin_rider(arm, body):
    names = [b.name for b in arm.data.bones]
    col = {n: i for i, n in enumerate(names)}
    me = body.data
    me.calc_loop_triangles()
    raw = points_of(me)
    points, to_weld = welded(raw)
    triangles = to_weld[np.array([t.vertices[:] for t in me.loop_triangles])]
    weights = heat_weights(arm, points, triangles, names)
    empty = weights.sum(1) < 1e-6
    log("bone heat:", int(empty.sum()), "of", len(points), "points without weights")
    assert empty.mean() < 0.02, "bone heat failed on this mesh"

    x, y, z = points.T
    arm_columns = {s: [col[f"rider_{b}.{s}"] for b in ("upper_arm", "forearm", "hand")] for s in "LR"}
    on_arm = np.zeros(len(points), bool)
    for s in "LR":
        j = [mirrored(SIDE_JOINTS[n], s) for n in CHAINS[0][1:]] + [mirrored(TIPS["rider_hand"], s)]
        d = np.min([segment_distance(points, a, b) for a, b in zip(j, j[1:])], axis=0)
        side = x > 0 if s == "L" else x < 0
        on_arm |= side & (d < 0.115) & (np.abs(x) > np.interp(z, *ARM_INSIDE)) & (z < 1.46)
    # Neither the trunk pulls the arms nor the arms the trunk.
    everything_arm = arm_columns["L"] + arm_columns["R"]
    trunk = ~on_arm & (z < 1.36)
    weights[np.ix_(trunk, everything_arm)] = 0
    rest = [i for i in range(len(names)) if i not in everything_arm]
    lower = on_arm & (z < 1.36)
    weights[np.ix_(lower, rest)] = 0

    # The skirt.
    leg = np.min([segment_distance(points, mirrored(SIDE_JOINTS["rider_thigh"], s), mirrored(SIDE_JOINTS["rider_shin"], s))
                  for s in "LR"], axis=0)
    skirt = ~on_arm & (z < SKIRT[0]) & (z > SKIRT_BOTTOM) & (leg > LEG_RADIUS)
    for i in np.where(skirt)[0]:
        down = 1 - smoothstep(z[i], SKIRT[1], SKIRT[0])
        down *= 1 - smoothstep(y[i], *SKIRT_BACK) * (1 - smoothstep(abs(x[i]), 0.10, 0.20))
        left = smoothstep(x[i], -SKIRT_MIDDLE, SKIRT_MIDDLE)
        weights[i] = 0
        weights[i, col["rider_hips"]] = 1 - down
        weights[i, col["rider_thigh.L"]] = down * left
        weights[i, col["rider_thigh.R"]] = down * (1 - left)
    # A leg follows its own side only.
    for s, other in (("L", x < -0.01), ("R", x > 0.01)):
        legs = [col[f"rider_{b}.{s}"] for b in ("thigh", "shin", "foot")]
        weights[np.ix_(other & ~skirt, legs)] = 0
    # The helmet and the boots are rigid.
    for mask, bone in ((z > 1.665, "rider_head"), ((z < 0.10) & (x > 0), "rider_foot.L"), ((z < 0.10) & (x < 0), "rider_foot.R")):
        weights[mask] = 0
        weights[mask, col[bone]] = 1
    hand = on_arm & (z < 0.955)
    for s, side in (("L", x > 0), ("R", x < 0)):
        weights[hand & side] = 0
        weights[hand & side, col[f"rider_hand.{s}"]] = 1

    edges = np.unique(np.sort(np.concatenate([triangles[:, [0, 1]], triangles[:, [1, 2]], triangles[:, [2, 0]]]), axis=1), axis=0)
    across = edges[on_arm[edges[:, 0]] != on_arm[edges[:, 1]]]          # the armpits
    all_edges, edges = edges, edges[on_arm[edges[:, 0]] == on_arm[edges[:, 1]]]
    for i in np.where(weights.sum(1) < 1e-6)[0]:      # a point without weights takes those of the nearest one of its part
        near = np.linalg.norm(points - points[i], axis=1) + 9 * ((on_arm != on_arm[i]) | (weights.sum(1) < 1e-6))
        weights[i] = weights[np.argmin(near)]
    weights /= np.maximum(weights.sum(1, keepdims=True), 1e-9)
    for _ in range(SMOOTH_PASSES):
        total, count = weights.copy(), np.ones(len(points))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(total, edges[:, a], weights[edges[:, b]])
            np.add.at(count, edges[:, a], 1)
        weights = total / count[:, None]
    # At the armpits the skin of the arm goes over into the trunk's: shared over a few rows, or it tears when he reaches out.
    near = np.zeros(len(points), bool)
    near[across.ravel()] = True
    for _ in range(ARMPIT_ROWS - 1):
        near[all_edges[near[all_edges].any(1)].ravel()] = True
    for _ in range(ARMPIT_PASSES):
        total, count = weights.copy(), np.ones(len(points))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(total, all_edges[:, a], weights[all_edges[:, b]])
            np.add.at(count, all_edges[:, a], 1)
        weights[near] = (total / count[:, None])[near]
    order = np.argsort(-weights, axis=1)
    np.put_along_axis(weights, order[:, 4:], 0.0, axis=1)
    weights[weights < 0.02] = 0
    total = weights.sum(1, keepdims=True)
    assert (total > 0.5).all(), "a vertex without weights"
    weights /= total
    for i, name in enumerate(names):
        group = body.vertex_groups.new(name=name)
        for v in np.where(weights[to_weld, i] > 0)[0].tolist():
            group.add([v], float(weights[to_weld[v], i]), "REPLACE")
    log("rider", len(me.polygons), "faces,", len(points), "points; skirt", int(skirt.sum()), "arms", int(on_arm.sum()))


# ---------------------------------------------------------------- hands
# Right hand, seen from the front (x, z): the fingers' middle joint and the thumb's root, and how far they close (degrees).
FINGER_BEND = ((-0.394, 0.862), 42.0)
THUMB_BEND = ((-0.337, 0.935), 30.0)
GRIP = Vector((-0.352, -0.055, 0.884))   # the middle of the closed hand; the lance lies along Y there


def close_hand(body):
    """Bends the right hand's half-open fingers round the grip. Baked into the mesh: they never open. The left hand stays as
    the export has it, half open: it holds nothing, it rests on something (HAND_SPOTS)."""
    count = 0
    for v in body.data.vertices:
        x, z = v.co.x, v.co.z
        if x > -0.30 or not 0.78 < z < 0.96:          # below are his boots
            continue
        thumb = x > -0.352 and z > 0.862 and x > -0.37 + (z - 0.86) * 0.5
        (jx, jz), degrees = THUMB_BEND if thumb else FINGER_BEND
        if z > jz:
            continue
        a = math.radians(degrees) * smoothstep(jz - z, 0.0, 0.02) * (1 if thumb else -1)
        dx, dz = x - jx, z - jz
        v.co.x = jx + dx * math.cos(a) + dz * math.sin(a)
        v.co.z = jz - dx * math.sin(a) + dz * math.cos(a)
        count += 1
    log("hand closed:", count, "vertices")
    assert 20 < count < 70, "that isn't one hand"


# ---------------------------------------------------------------- lance
LANCE_LENGTH = 2.2
LANCE_WIDTH = 1.12                 # thickness, as a multiple of the export's: the length grows much more
GRIP_WIDTH = 0.95                  # the same for the handle, thin enough for his hand
GRIP_AT = 0.205 / 1.216            # the handle's middle, as a share of the length from the pommel
HANDLE = (0.105, 0.245)


def build_lance(folder):
    """Lance space: origin = the handle's middle, +Y = toward the tip."""
    ob = import_glb(os.path.join(folder, WEAPON))["MESH"]
    me = ob.data
    me.transform(ob.matrix_world)
    ob.matrix_world = Matrix.Identity(4)
    ob.name = me.name = "Lance"
    p = points_of(me)
    tip = Vector(p[np.argmax(p[:, 2])])
    low = p[p @ np.array((0.572, 0, 0.82)) < -0.32]
    pommel = Vector((low.min(0) + low.max(0)) / 2)
    axis = (tip - pommel).normalized()
    turn = axis.rotation_difference(Vector((0, 1, 0))).to_matrix().to_4x4()
    me.transform(turn @ Matrix.Translation(-tip))
    length = -min(v.co.y for v in me.vertices)
    for v in me.vertices:
        h = 1 + v.co.y / length
        thin = smoothstep(h, HANDLE[0] - 0.01, HANDLE[0]) * (1 - smoothstep(h, HANDLE[1], HANDLE[1] + 0.01))
        w = LANCE_WIDTH + (GRIP_WIDTH - LANCE_WIDTH) * thin
        v.co = Vector((v.co.x * w, (h - GRIP_AT) * LANCE_LENGTH, v.co.z * w))
    only_colour(ob, "Lance", 512)
    handle = [math.hypot(v.co.x, v.co.z) for v in me.vertices if HANDLE[0] < v.co.y / LANCE_LENGTH + GRIP_AT < HANDLE[1]]
    log("lance", len(me.polygons), "faces, length", LANCE_LENGTH, "handle", round(max(handle, default=0) * 200, 1), "cm thick")
    return ob


# ---------------------------------------------------------------- mounting
SIT_DEPTH = 0.13                   # hips joint above the saddle's lowest place
LEAN = 4.0                         # degrees the seated trunk leans forward
KNEE = Vector((0.75, -0.75, -0.2)) # which way the left knee points
TOE_OUT, TOE_UP = 14.0, 6.0        # degrees


def rotate_about(m, pivot, rot):
    return Matrix.Translation(pivot) @ rot.to_4x4() @ Matrix.Translation(-pivot) @ m


def between(a, b):
    return a.normalized().rotation_difference(b.normalized()).to_matrix()


def two_bones(start, end, l1, l2, pole):
    """The middle joint of a two-bone chain, and the end it can reach."""
    to = end - start
    d = min(to.length, (l1 + l2) * 0.995)
    u = to.normalized()
    along = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    out = math.sqrt(max(l1 * l1 - along * along, 0.0))
    return start + u * along + (pole - pole.dot(u) * u).normalized() * out, start + u * d


def set_pose(pb, m):
    pb.matrix = m
    update()


def seat(arm, body):
    """Poses the standing rider in the saddle and makes that his rest pose."""
    pose = arm.pose.bones
    hips = from_horse(SEAT) + Vector((0, 0, SIT_DEPTH))
    set_pose(pose["rider_hips"], Matrix.Translation(hips - pose["rider_hips"].head) @ pose["rider_hips"].matrix)
    for name, share in (("rider_hips", 0.25), ("rider_spine", 0.75)):
        set_pose(pose[name], rotate_about(pose[name].matrix, pose[name].head, Matrix.Rotation(math.radians(LEAN * share), 3, "X")))
    set_pose(pose["rider_head"], rotate_about(pose["rider_head"].matrix, pose["rider_head"].head, Matrix.Rotation(math.radians(-LEAN), 3, "X")))
    for side in "LR":
        s = 1 if side == "L" else -1
        thigh, shin, foot = (pose[f"rider_{b}.{side}"] for b in ("thigh", "shin", "foot"))
        # The ball of the foot on the tread.
        rest = arm.data.bones[foot.name].matrix_local
        turn = Matrix.Rotation(math.radians(TOE_OUT * s), 3, "Z") @ Matrix.Rotation(math.radians(-TOE_UP), 3, "X")
        flat = mirrored(SIDE_JOINTS["rider_foot"], side)
        ball = Vector((flat.x + 0.03 * s, flat.y - 0.12, 0.0))
        ankle = from_horse(mirrored(TREAD, side)) + turn @ (flat - ball)
        knee, ankle = two_bones(thigh.head.copy(), ankle, thigh.length, shin.length, Vector((KNEE.x * s, KNEE.y, KNEE.z)))
        set_pose(thigh, rotate_about(thigh.matrix, thigh.head.copy(), between(thigh.y_axis, knee - thigh.head)))
        set_pose(shin, rotate_about(shin.matrix, shin.head.copy(), between(shin.y_axis, ankle - shin.head)))
        set_pose(foot, Matrix.Translation(foot.head) @ (turn @ rest.to_3x3()).to_4x4())
        log("leg", side, "knee", tuple(round(c, 2) for c in knee), "ankle", tuple(round(c, 2) for c in ankle))
    body.modifiers.new("Armature", "ARMATURE").object = arm
    activate(body)
    bpy.ops.object.modifier_apply(modifier="Armature")
    activate(arm)
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.armature_apply()
    bpy.ops.object.mode_set(mode="OBJECT")


def mount(horse_arm, horse, rider_arm, rider, lance):
    """One skeleton, one skinned mesh, and the lance on the right hand's bone."""
    hand = rider_arm.data.bones["rider_hand.R"].matrix_local.copy()
    activate(rider_arm)
    horse_arm.select_set(True)
    bpy.context.view_layer.objects.active = horse_arm
    bpy.ops.object.join()
    bpy.ops.object.mode_set(mode="EDIT")
    bones = horse_arm.data.edit_bones
    bones["rider_hips"].parent = bones[SADDLE_BONE]
    bpy.ops.object.mode_set(mode="OBJECT")
    activate(rider)
    horse.select_set(True)
    bpy.context.view_layer.objects.active = horse
    bpy.ops.object.join()
    horse_arm.name, horse.name = "KatafractesRig", "Katafractes"
    horse.data.name = "Katafractes"
    for mod in list(horse.modifiers):
        horse.modifiers.remove(mod)
    horse.parent = horse_arm
    horse.modifiers.new("Armature", "ARMATURE").object = horse_arm

    grip = hand @ (HAND_REST.inverted() @ GRIP)
    turn = (hand.to_3x3() @ HAND_REST.to_3x3().inverted())
    lance.parent, lance.parent_type, lance.parent_bone = horse_arm, "BONE", "rider_hand.R"
    update()
    lance.matrix_world = Matrix.Translation(grip) @ (turn @ Matrix.Rotation(math.pi, 3, "Z")).to_4x4()
    update()
    for pb in horse_arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return horse_arm, horse


HAND_REST = None


def export(arm, path):
    for track in arm.animation_data.nla_tracks:
        track.mute = False
    bpy.ops.export_scene.gltf(filepath=path + ".glb", export_format="GLB", export_animation_mode="ACTIONS",
                              export_image_format="AUTO", export_yup=True)
    for track in arm.animation_data.nla_tracks:
        track.mute = track.name != "Idle_Mounted"
    bpy.context.preferences.filepaths.save_version = 0   # no .blend1 beside it
    bpy.ops.wm.save_as_mainfile(filepath=path + ".blend", compress=True)
    log("exported", path)


def build_model(folder):
    global HAND_REST
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    horse_arm, horse, clips = load_horse(folder)
    rider = load_rider(folder)
    rider_arm = rider_skeleton()
    close_hand(rider)
    skin_rider(rider_arm, rider)
    HAND_REST = rider_arm.data.bones["rider_hand.R"].matrix_local.copy()
    seat(rider_arm, rider)
    lance = build_lance(folder)
    arm, body = mount(horse_arm, horse, rider_arm, rider, lance)
    return arm, body, lance, clips


# ---------------------------------------------------------------- poses
# A pose is {bone: its basis matrix}; `Rig.place` turns it into {bone: matrix in the armature's space}. Everything below
# works on those placed matrices and turns them back at the end, so no clip needs Blender's own pose updates.

def slerp(a, b, t):
    """Between two 3x3 rotations."""
    return a.to_quaternion().slerp(b.to_quaternion(), t).to_matrix()


def tilt(degrees, axis="X"):
    """About X: + leans forward (-Y)."""
    return Matrix.Rotation(math.radians(degrees), 3, axis)


ONE = Matrix.Identity(3)


class Rig:
    def __init__(self, arm, body, lance):
        self.arm = arm
        self.parent, self.rest = {}, {}
        for b in arm.data.bones:                       # parents come first
            self.parent[b.name] = b.parent.name if b.parent else None
            self.rest[b.name] = b.matrix_local.copy()
        self.order = list(self.rest)
        self.local = {b: (self.rest[p].inverted() @ self.rest[b] if p else self.rest[b].copy()) for b, p in self.parent.items()}
        self.lance_rest = lance.matrix_world.copy()
        self.lance_points = np.c_[points_of(lance.data), np.ones(len(lance.data.vertices))]
        self.points = np.c_[points_of(body.data), np.ones(len(body.data.vertices))]
        self.weights = np.zeros((len(self.points), len(self.order)))
        column = {g.index: self.order.index(g.name) for g in body.vertex_groups if g.name in self.rest}
        for v in body.data.vertices:
            for g in v.groups:
                if g.group in column:
                    self.weights[v.index, column[g.group]] = g.weight
        self.weights /= self.weights.sum(1, keepdims=True)
        self.is_rider = self.weights[:, [i for i, b in enumerate(self.order) if b.startswith("rider_")]].sum(1) > 0.5
        self.inverse = {b: m.inverted() for b, m in self.rest.items()}
        body.data.calc_loop_triangles()
        self.triangles = np.array([t.vertices[:] for t in body.data.loop_triangles])

    def place(self, pose):
        m = {}
        for b in self.order:
            p = self.parent[b]
            m[b] = (m[p] @ self.local[b] if p else self.local[b]) @ pose.get(b, Matrix.Identity(4))
        return m

    def basis(self, m):
        return {b: ((m[self.parent[b]] @ self.local[b]) if self.parent[b] else self.local[b]).inverted() @ m[b] for b in self.order}

    def below(self, bone):
        found = [bone]
        for b in self.order:
            if self.parent[b] in found:
                found.append(b)
        return found

    def move(self, m, bone, by):
        """Moves a bone and everything on it by an armature-space matrix."""
        for b in self.below(bone):
            m[b] = by @ m[b]

    def turn(self, m, bone, rot):
        self.move(m, bone, rotate_about(Matrix.Identity(4), m[bone].translation.copy(), rot))

    def orient(self, m, bone, rot):
        """Gives a bone the rotation `rot` from its rest pose, whatever its parent does."""
        self.turn(m, bone, (rot @ self.rest[bone].to_3x3()) @ m[bone].to_3x3().inverted())

    def aim(self, m, bone, child, target):
        """Turns a bone so that its child's joint points at `target`."""
        at = m[bone].translation
        self.turn(m, bone, between(m[child].translation - at, target - at))

    def skin(self, m):
        out = np.zeros((len(self.points), 3))
        for i, b in enumerate(self.order):
            w = self.weights[:, i]
            on = w > 0
            if on.any():
                out[on] += w[on, None] * (self.points[on] @ np.array(m[b] @ self.inverse[b]).T)[:, :3]
        return out

    def skin_frame(self, m, vertex):
        """How the skin around a vertex moved from the rest pose: its bones' movements, weighted."""
        total = Matrix.Diagonal((0, 0, 0, 0))
        for i in np.where(self.weights[vertex] > 0)[0]:
            b = self.order[i]
            total += (m[b] @ self.inverse[b]) * float(self.weights[vertex, i])
        loc, rot, _ = total.decompose()
        return Matrix.Translation(loc) @ rot.to_matrix().to_4x4()

    def lance(self, m):
        """The lance's matrix for a placed pose."""
        return m["rider_hand.R"] @ self.inverse["rider_hand.R"] @ self.lance_rest

    def lance_skin(self, m):
        return (self.lance_points @ np.array(self.lance(m)).T)[:, :3]


# ---------------------------------------------------------------- horse body over its hooves
# (first joint, middle joint, cannon, hoof)
LEGS = [(f"{a}.{s}", f"{b}.{s}", f"{c}.{s}", f"{d}.{s}") for s in "LR" for a, b, c, d in (
    ("rearUpr", "rearLwr", "rearHorselink", "rearToe"), ("clavicle", "frontUpr", "frontHorselink", "frontToe"))]
FOLD = {"front": 38.0, "rear": -12.0}   # degrees the cannon tilts (+ = its top forward) in a hoof lifted by FOLD_LIFT
FOLD_LIFT = 0.20


def forward_lean(v):
    return math.degrees(math.atan2(-v.y, v.z))


def shift_body(rig, m, forward=0.0, down=0.0, pitch=0.0, neck=0.0, head=0.0, sway=0.0, hooves=None):
    """Moves the horse's body over its hooves (metres; degrees, pitch + = front down; neck and head + = down). `hooves`:
    {hoof: (forward, lift, toe down in degrees)} from where it stands; the others stay planted. Returns the most a leg
    misses its hoof."""
    planted = {b: m[b].copy() for leg in LEGS for b in leg[2:]}
    before = {b: m[b].translation.copy() for leg in LEGS for b in leg[:2]}
    pivot = (m["hips"].translation + m["chest"].translation) / 2
    rig.move(m, "root", Matrix.Translation((sway, -forward, -down)) @ rotate_about(Matrix.Identity(4), pivot, tilt(pitch)))
    for bone, share in (("neck_01", 0.55), ("neck1", 0.45)):
        rig.turn(m, bone, tilt(neck * share))
    rig.turn(m, "head", tilt(head))
    worst = 0.0
    for first, middle, low, hoof in LEGS:
        ahead, lift, toe = (hooves or {}).get(hoof, (0.0, 0.0, 0.0))
        stood = planted[hoof].translation
        foot = Matrix.Translation((0, -ahead, lift)) @ rotate_about(planted[hoof], stood, tilt(toe))
        at, start = foot.translation, m[first].translation.copy()
        l1, l2 = (m[middle].translation - start).length, (rig.rest[low].translation - rig.rest[middle].translation).length
        cannon = planted[low].translation - stood
        # The cannon goes with the whole leg, folds when the hoof is up, and gives way when the leg would be too short.
        wish = forward_lean(start - at) - forward_lean(before[first] - stood)
        wish += FOLD["front" if hoof.startswith("front") else "rear"] * lift / FOLD_LIFT

        def cost(a):
            d = (at + tilt(a) @ cannon - start).length
            return 400 * max(d - 0.995 * (l1 + l2), abs(l1 - l2) * 1.05 - d, 0.0) + abs(a - wish) / 40
        angle = min((wish + a for a in range(-60, 61, 4)), key=cost)
        angle = min((angle + a * 0.25 for a in range(-16, 17)), key=cost)
        knee = at + tilt(angle) @ cannon
        old, line = before[middle] - before[first], planted[low].translation - before[first]
        pole = tilt(forward_lean(start - knee) - forward_lean(-line)) @ (old - old.project(line))
        joint, reached = two_bones(start, knee, l1, l2, pole)
        if lift > 0.01:                                # a hoof in the air trails behind a leg that is stretched out
            foot = Matrix.Translation(reached - knee) @ foot
        else:
            worst = max(worst, (reached - knee).length)
        rig.aim(m, first, middle, joint)
        rig.aim(m, middle, low, reached)
        m[low] = Matrix.Translation(reached) @ (tilt(angle) @ planted[low].to_3x3()).to_4x4()
        m[hoof] = foot
    return worst


# ---------------------------------------------------------------- rider
FOLLOW = 0.35                      # how much of the horse's tilt his trunk takes over; his back absorbs the rest
REIN_HAND = Vector((0.10, -0.17, 1.93))
ELBOW_R, ELBOW_L = Vector((-0.55, 0.65, -1.0)), Vector((0.75, 0.45, -1.0))
TWIST_TO_FOREARM = 0.5             # share of the hand's turn that the forearm takes over, so that the wrist doesn't wring


class Ride:
    """What the rider does at one moment: lean and twist of his trunk (degrees; + = forward, + = right shoulder forward),
    look (degrees, + = head down), where the lance's grip is and where it points, and his left hand: `on` one of
    HAND_SPOTS, or free at `left`."""

    def __init__(self, grip, aim, lean=0.0, twist=0.0, look=0.0, left=REIN_HAND, elbow=ELBOW_R, on=None):
        self.hold = {on: 1.0}                          # {spot or None: its share, between two poses}
        self.grip, self.aim, self.lean, self.twist, self.look = Vector(grip), Vector(aim).normalized(), lean, twist, look
        self.left, self.elbow, self.roll = Vector(left), Vector(elbow), None

    def to(self, other, t):
        aim = self.aim.rotation_difference(other.aim)
        mix = Ride(self.grip.lerp(other.grip, t), Quaternion().slerp(aim, t) @ self.aim)
        for k in ("lean", "twist", "look", "roll"):
            a, b = getattr(self, k), getattr(other, k)
            setattr(mix, k, a + (b - a) * t)
        mix.hold = {k: self.hold.get(k, 0.0) * (1 - t) + other.hold.get(k, 0.0) * t for k in [*self.hold, *other.hold]}
        mix.left, mix.elbow = self.left.lerp(other.left, t), self.elbow.lerp(other.elbow, t)
        return mix


def reach(rig, m, side, hand, pole):
    """Upper arm and forearm bring the hand bone to the matrix `hand`. Returns (how far it misses, wrist bend, wrist twist)."""
    upper, fore, last = (f"rider_{b}.{side}" for b in ("upper_arm", "forearm", "hand"))
    start = m[upper].translation.copy()
    l1 = (m[fore].translation - start).length
    l2 = (m[last].translation - m[fore].translation).length
    elbow, end = two_bones(start, hand.translation, l1, l2, pole)
    rig.aim(m, upper, fore, elbow)
    rig.aim(m, fore, last, end)
    wrist = (m[last].to_3x3().inverted() @ hand.to_3x3()).to_quaternion()
    twist = 2 * math.atan2(wrist.y, wrist.w)
    twist = (twist + math.pi) % (2 * math.pi) - math.pi
    straight = wrist @ Quaternion((0, 1, 0), -twist)
    bend = 2 * math.acos(min(abs(straight.w), 1.0))
    axis = (end - elbow).normalized()
    rig.turn(m, fore, Matrix.Rotation(twist * TWIST_TO_FOREARM, 3, axis))
    m[last] = Matrix.Translation(end) @ hand.to_3x3().to_4x4()
    return (end - hand.translation).length, bend, twist


def lance_hand(rig, grip, aim, roll):
    """The right hand's matrix that holds the lance at `grip`, pointing along `aim`."""
    rest = rig.lance_rest.to_3x3()
    turned = Matrix.Rotation(roll, 3, aim) @ between(rest.col[1], aim) @ rest
    lance = Matrix.Translation(grip) @ turned.to_4x4()
    return lance @ rig.lance_rest.inverted() @ rig.rest["rider_hand.R"]


def saddle_frame(rig, m, follow):
    """How the rider's place moved from the rest pose: all of the saddle's movement, `follow` of its tilt."""
    saddle = m[SADDLE_BONE] @ rig.inverse[SADDLE_BONE]
    hips = rig.rest["rider_hips"].translation
    turn = slerp(ONE, saddle.to_3x3().normalized(), follow)
    return Matrix.Translation(saddle @ hips) @ turn.to_4x4() @ Matrix.Translation(-hips), turn


def trunk(rig, m, ride, turn):
    pelvis = m["rider_hips"].to_3x3() @ rig.rest["rider_hips"].to_3x3().inverted()
    goal = turn @ tilt(ride.twist, "Z") @ tilt(ride.lean)
    rig.orient(m, "rider_spine", slerp(pelvis, goal, 0.55))
    rig.orient(m, "rider_chest", goal)
    face = slerp(ONE, turn, 0.5) @ tilt(ride.look)
    rig.orient(m, "rider_neck", slerp(goal, face, 0.5))
    rig.orient(m, "rider_head", face)


def ride_on(rig, m, ride, follow=FOLLOW):
    """Puts the rider into the placed pose `m` of the horse. Returns how badly his right hand is strained."""
    frame, turn = saddle_frame(rig, m, follow)
    trunk(rig, m, ride, turn)
    left = Matrix.Translation(frame @ ride.left) @ (turn @ REIN_TURN @ rig.rest["rider_hand.L"].to_3x3()).to_4x4()
    total = ride.hold.get(None, 0.0)
    for spot, share in ride.hold.items():
        if spot is not None and share > 0.0:
            total += share
            left = left.lerp(rig.skin_frame(m, rig.resting[spot][0]) @ rig.resting[spot][1], share / total)
    rig.left_miss, rig.left_bend = reach(rig, m, "L", left, turn @ ELBOW_L)[:2]
    hand = lance_hand(rig, frame @ ride.grip, (turn @ ride.aim).normalized(), ride.roll)
    miss, bend, twist = reach(rig, m, "R", hand, turn @ ride.elbow)
    return miss, bend, twist


# Where the left hand can rest: a ray (from, towards) that finds the place on the horse, which way his fingers
# point, and how he leans to it. The horse's head is 0.3 m out of an upright rider's reach.
HAND_SPOTS = {
    # The palm on the side of the neck, close behind the head. (Flat on top of it, the wrist would bend by 90 degrees.)
    "neck": dict(ray=((2.0, -0.43, 1.85), (-1, 0, 0)), fingers=(-0.10, -0.85, -0.25), lean=7.5, twist=-9.0),
    "pommel": dict(ray=((0.07, -0.075, 3.0), (0, 0, -1)), fingers=(-0.55, -0.80, -0.10), lean=0.0, twist=0.0),
}
HAND_SPOT = "pommel"                # in the idle ("neck" works too); at a gallop and in the thrust it is always the pommel
PALM_SINK = 0.006                  # metres his palm sinks in, so that it lies on the surface


def rest_hand(rig, m, spot):
    """Lays the left palm on the horse in the placed pose `m`: (a vertex there, the hand's matrix as if that skin were in
    its rest pose), for Rig.skin_frame."""
    skin = rig.skin(m)
    faces = rig.triangles[~rig.is_rider[rig.triangles].any(1)]
    tree = BVHTree.FromPolygons(skin.tolist(), faces.tolist())
    at, normal, face, _ = tree.ray_cast(Vector(spot["ray"][0]), Vector(spot["ray"][1]))
    if normal.dot(Vector(spot["ray"][1])) > 0:
        normal = -normal
    vertex = min(faces[face], key=lambda v: (Vector(skin[v]) - at).length)

    rest = rig.rest["rider_hand.L"]
    ahead = rest.col[1].to_3d().normalized()           # along the fingers
    palm = Vector((-1, 0, 0))                          # out of the hanging left hand's palm
    palm = (palm - palm.dot(ahead) * ahead).normalized()
    to_palm = -normal
    to_ahead = Vector(spot["fingers"])
    to_ahead = (to_ahead - to_ahead.dot(to_palm) * to_palm).normalized()
    old = Matrix((ahead, palm, ahead.cross(palm))).transposed()
    new = Matrix((to_ahead, to_palm, to_ahead.cross(to_palm))).transposed()
    turn = (new @ old.transposed()).to_4x4()
    middle = rest.translation + ahead * 0.075
    hand = [Vector(p[:3]) for p in rig.points[rig.weights[:, rig.order.index("rider_hand.L")] > 0.6]]
    height = 0.20
    while height > -0.05:                              # down onto it until the first place touches
        place = Matrix.Translation(at + normal * height) @ turn @ Matrix.Translation(-middle)
        depth = 0.0
        for p in hand:
            q = place @ p
            near, out, _, distance = tree.find_nearest(q)
            if (q - near).dot(out) < 0 and distance < 0.05:
                depth = max(depth, distance)
        if depth > PALM_SINK:
            break
        height -= 0.004
    assert height < 0.15, "something is in the hand's way"
    log("left hand at", tuple(round(c, 2) for c in at), "palm", round(height, 3), "above")
    return vertex, rig.skin_frame(m, vertex).inverted() @ place @ rest


# The left hand when it is free: thumb up, knuckles forward.
REIN_TURN = Matrix.Rotation(math.radians(-75), 3, "X") @ Matrix.Rotation(math.radians(20), 3, "Z")


def choose_roll(rig, m, rides):
    """The turn of the lance about itself that strains his wrist least, over the given moments (one for the whole clip)."""
    def strain(roll):
        total = 0.0
        for r in rides:
            r.roll = roll
            copy = {b: v.copy() for b, v in m.items()}
            miss, bend, twist = ride_on(rig, copy, r)
            total += bend ** 2 + 0.3 * twist ** 2 + 20 * miss
        return total
    best = min((math.radians(a) for a in range(-180, 180, 10)), key=strain)
    for r in rides:
        r.roll = best
    return best


def keyed(keys, f):
    """Between keys [(frame, value, ...)]: the pair around f and how far along it is, eased."""
    for a, b in zip(keys, keys[1:]):
        if f <= b[0]:
            t = (f - a[0]) / (b[0] - a[0])
            ease = b[-1]
            return a, b, {"smooth": t * t * (3 - 2 * t), "strike": t * t, "land": 1 - (1 - t) ** 2, "even": t}[ease]
    return keys[-1], keys[-1], 0.0


# ---------------------------------------------------------------- clips
# The lance raised, his left hand on its spot.
CARRY = dict(grip=(-0.40, -0.10, 1.93), aim=(-0.06, -0.36, 0.93), on=HAND_SPOT, lean=HAND_SPOTS[HAND_SPOT]["lean"],
             twist=HAND_SPOTS[HAND_SPOT]["twist"])


def clip_idle(rig, clips):
    frames = clips["horse_Idle"]
    ride = Ride(**CARRY)
    rig.resting = {name: rest_hand(rig, rig.place(frames[0]), spot) for name, spot in HAND_SPOTS.items()}
    choose_roll(rig, rig.place(frames[0]), [ride])
    out, missed = [], 0.0
    for f, pose in enumerate(frames):
        m = rig.place(pose)
        breath = 0.5 - 0.5 * math.cos(2 * math.pi * f / (len(frames) - 1))
        now = Ride(ride.grip + Vector((0, 0, 0.006 * breath)), ride.aim, lean=ride.lean - 1.2 * breath, twist=ride.twist,
                   look=0.8 * breath, on=HAND_SPOT)
        now.roll = ride.roll
        ride_on(rig, m, now)
        missed = max(missed, rig.left_miss)
        out.append(m)
    log("idle: his left hand misses its spot by", round(missed, 3), "wrist bend", round(math.degrees(rig.left_bend)))
    assert missed < 0.01, "his left hand doesn't reach"
    return out, ride


RUN = Ride(grip=(-0.42, -0.06, 1.95), aim=(0.02, -0.90, 0.42), lean=9.0, look=2.0, on="pommel")
RUN_FOLLOW = 0.25


def clip_run(rig, clips):
    frames = clips["Running"]
    choose_roll(rig, rig.place(frames[0]), [RUN])
    out = [rig.place(pose) for pose in frames]
    low = min(rig.skin(m)[:, 2].min() for m in out)
    for m in out:                                      # the export's gallop runs above the ground
        rig.move(m, "root", Matrix.Translation((0, 0, -low)))
        ride_on(rig, m, RUN, RUN_FOLLOW)
        assert rig.left_miss < 0.01, "his left hand doesn't reach the pommel"
    log("run lowered by", round(low, 3))
    return out


HIT_FRAMES = 18
HIT = (
    (0, {}, None, "smooth"),
    (4, dict(forward=-0.15, down=0.085, pitch=3.5, neck=-34, head=-14, sway=0.03),
     dict(grip=(-0.44, 0.06, 1.99), aim=(-0.24, 0.04, 0.97), lean=-23, twist=-14, look=-16, left=(0.13, -0.10, 1.98)), "land"),
    (8, dict(forward=-0.07, down=0.055, pitch=1.5, neck=-10, head=4, sway=0.01),
     dict(grip=(-0.40, -0.08, 1.92), aim=(-0.05, -0.46, 0.88), lean=5, twist=-3, look=5), "smooth"),
    (HIT_FRAMES, {}, None, "smooth"),
)


def mix_body(a, b, t):
    return {k: a.get(k, 0.0) * (1 - t) + b.get(k, 0.0) * t for k in set(a) | set(b)}


def rides_for(rig, start, idle, keys):
    """[(frame, Ride, ease)] from [(frame, body, the rider or None = as in the idle, ease)], each with the lance's best roll."""
    rides = []
    for frame, body, what, ease in keys:
        ride = Ride(**what) if what else Ride(**CARRY)
        if what:
            m = rig.place(start)
            shift_body(rig, m, **body)
            choose_roll(rig, m, [ride])
            ride.roll = idle.roll + (ride.roll - idle.roll + math.pi) % (2 * math.pi) - math.pi
        else:
            ride.roll = idle.roll
        rides.append((frame, ride, ease))
    return rides


def clip_hit(rig, start, idle):
    rides, out, slack = rides_for(rig, start, idle, HIT), [], 0.0
    for f in range(HIT_FRAMES + 1):
        m = rig.place(start)
        a, b, t = keyed([(k[0], k[1], k[3]) for k in HIT], f)
        slack = max(slack, shift_body(rig, m, **mix_body(a[1], b[1], t)))
        a, b, t = keyed(rides, f)
        ride_on(rig, m, a[1].to(b[1], t))
        out.append(m)
    log("Hit_Mounted: hooves drag at most", round(slack, 3))
    assert slack < 0.01, "a leg is too short for the hit"
    return out


# ---------------------------------------------------------------- attack
# The board moves the figure toward its target and back (MeleeLunge); how far depends on the target's size and side. So
# there is a clip for each of these steps (board metres), whose hooves walk exactly that far, and the game plays the nearest.
STEPS = (0.04, 0.25, 0.45, 0.67, 1.05, 1.35)
BOARD_HEIGHT = 1.78                # the visual's `height`
GATHER = 11                        # frames until the board starts the step (the visual's lunge_in)
HOLD = 6                           # frames in close after the strike (until lunge_out)
STOMP, STRIDE_LIFT, BACK_LIFT = 0.22, 0.14, 0.09    # how high the hooves go: fore and hind on the way in, and on the way back
TOE_DOWN = 40.0                    # degrees, of a hoof in the air
DIAGONALS = (("frontToe.L", "rearToe.R"), ("frontToe.R", "rearToe.L"))
COIL = dict(grip=(-0.44, 0.20, 1.83), aim=(0.14, -0.98, 0.02), lean=-3, twist=-14, look=3, on="pommel")
THRUST = dict(grip=(-0.44, -0.10, 1.79), aim=(0.21, -0.96, -0.17), lean=15, twist=12, look=4, on="pommel")
THRUST_BODY = dict(forward=0.13, down=0.075, pitch=2.0, neck=14, head=-6)


class Footwork:
    """Where each hoof is while the board moves the horse `way` metres in and back: planted hooves stay where they are on the
    ground, the others swing to their next place."""

    def __init__(self, way):
        self.way = way
        self.strike = GATHER + 6 + round(2.5 * min(way, 1.6))
        self.out = self.strike + HOLD
        beats, length = (2, 7) if way < 0.25 else (4, 6) if way < 1.2 else (6, 5)
        self.end = self.out + beats * length
        surge = self.strike - GATHER
        push = GATHER + surge * (0.45 - 0.20 * smoothstep(way, 0.6, 1.6))    # the hind legs push until they are stretched
        self.swings = {                                # hoof: [(from frame, to frame, from place, to place, lift)]
            "frontToe.L": [(GATHER - 3, self.strike - 1, 0.0, way, STOMP)],
            "frontToe.R": [(GATHER - 2, self.strike, 0.0, way, STOMP)],
            "rearToe.L": [(push, self.strike + 2, 0.0, way, STRIDE_LIFT * min(0.4 + way, 1.0))],
            "rearToe.R": [(push + 1, self.strike + 3, 0.0, way, STRIDE_LIFT * min(0.4 + way, 1.0))],
        }
        for beat in range(beats):
            begin = self.out + beat * length
            for hoof in DIAGONALS[beat % 2]:
                # It lands where the body will be half-way through its next stand.
                to = 0.0 if beat + 2 >= beats else self.board(begin + 1.5 * length)
                self.swings[hoof].append((begin, begin + length, self.swings[hoof][-1][3], to, BACK_LIFT))

    def board(self, f):
        """What MeleeLunge does, in our metres."""
        return self.way * (smoothstep(f, GATHER, self.strike) if f < self.out else 1 - smoothstep(f, self.out, self.end))

    def hooves(self, f):
        out = {}
        for hoof, swings in self.swings.items():
            place, lift = 0.0, 0.0
            for begin, end, a, b, height in swings:
                if f >= end:
                    place = b
                elif f > begin:
                    t = (f - begin) / (end - begin)
                    place, lift = a + (b - a) * smoothstep(t, 0, 1), height * math.sin(math.pi * t) ** 0.8
            out[hoof] = (place - self.board(f), lift, TOE_DOWN * min(lift / STRIDE_LIFT, 1.0))
        return out


def clip_attack(rig, start, idle, step, name):
    scale = BOARD_HEIGHT / np.ptp(rig.points[:, 2])
    feet = Footwork(step / scale)
    far = min(feet.way, 1.5)
    gather = dict(forward=-0.12, down=0.065, pitch=-4.0, neck=6, head=10)
    leap = dict(forward=0.02, down=0.02 - 0.03 * far, pitch=-9.0 - 3.0 * far, neck=6, head=4)
    close = dict(THRUST_BODY, forward=0.14, down=0.085, neck=12, head=-4)
    back = dict(forward=0.0, down=0.06, pitch=1.0, neck=-6, head=10)
    body = ((0, {}, "even"), (GATHER, gather, "smooth"), ((GATHER + feet.strike) / 2, leap, "even"),
            (feet.strike, THRUST_BODY, "land"), (feet.out, close, "smooth"), ((feet.out + feet.end) / 2, back, "smooth"),
            (feet.end, {}, "smooth"))
    rides = rides_for(rig, start, idle, ((0, {}, None, "even"), (GATHER, gather, COIL, "smooth"),
                                         (feet.strike, THRUST_BODY, THRUST, "strike"), (feet.out, close, THRUST, "smooth"),
                                         (feet.end, {}, None, "smooth")))
    out, slack = [], (0.0, 0)
    for f in range(feet.end + 1):
        m = rig.place(start)
        a, b, t = keyed(body, f)
        slack = max(slack, (shift_body(rig, m, hooves=feet.hooves(f), **mix_body(a[1], b[1], t)), f))
        a, b, t = keyed(rides, f)
        ride_on(rig, m, a[1].to(b[1], t))
        out.append(m)
    log(name, "CLIP step", step, "in", round(GATHER / feet.end, 4), "strike", round(feet.strike / feet.end, 4),
        "out", round(feet.out / feet.end, 4), "frames", feet.end, "| a leg is short by", round(slack[0], 3), "at", slack[1])
    assert slack[0] < 0.01, "a leg is too short for its step"
    return out


def step_clips():
    """{clip name: step}: Attack_Lance for the shortest, then Attack_Lance_025 and so on (hundredths of a cell)."""
    return {"Attack_Lance" + (f"_{round(step * 100):03d}" if i else ""): step for i, step in enumerate(STEPS)}


# ---------------------------------------------------------------- death
# The export's death clip was made for a wolf: it starts in a crouch below the ground, hops, and ends above the ground. The
# horse goes into it from its idle, stays on the ground, and falls on its left side; the rider is thrown off over its back.
DEATH_FRAMES = 45                  # 1.5 s
DEATH_FROM = 2                     # the wolf's first frame used
DEATH_BLEND = 7                    # frames from the idle into it
DEATH_SHIFT = (Vector((-0.55, 0.28, 0.0)), 8, 24)   # over these frames: horse and rider end around the middle of their cells
THROWN, LANDED, RESTS = 12, 25, 32 # he loses the saddle, hits the ground, lies still
THROW_RIDE = dict(grip=(-0.44, -0.02, 2.02), aim=(-0.10, -0.62, 0.78), lean=-12, twist=-8, look=-8, left=(0.16, -0.16, 2.02))
LIE_AT, LIE_YAW = Vector((0.92, 0.28, 0.0)), 14.0   # his hips on the ground; his feet point forward and away from the horse
BOUNCE = 0.05
# On his back, in his own upright frame: where each limb's bones point.
LIE_LIMBS = {
    ("rider_thigh.L", "rider_shin.L"): (0.35, -0.10, -1.0), ("rider_shin.L", "rider_foot.L"): (0.20, 0.06, -1.0),
    ("rider_thigh.R", "rider_shin.R"): (-0.18, -0.52, -0.85), ("rider_shin.R", "rider_foot.R"): (-0.10, 0.42, -0.90),
    ("rider_upper_arm.L", "rider_forearm.L"): (0.62, 0.12, -0.60), ("rider_forearm.L", "rider_hand.L"): (0.55, -0.02, 0.30),
}
LIE_GRIP, LIE_AIM = Vector((-0.47, 0.0, -0.06)), Vector((0.0, 0.05, -1.0))   # the lance beside him, from his hips


def lying(rig):
    """The rider on the ground, placed (the horse's bones don't matter)."""
    m = rig.place({})
    hips = m["rider_hips"].translation.copy()
    body = tilt(LIE_YAW, "Z") @ tilt(-90)
    rig.move(m, "rider_hips", Matrix.Translation(LIE_AT) @ body.to_4x4() @ Matrix.Translation(-hips))
    for (bone, child), way in LIE_LIMBS.items():
        rig.aim(m, bone, child, m[bone].translation + body @ Vector(way))
    for side in "LR":                                  # toes up, whatever the shins did
        foot = f"rider_foot.{side}"
        rig.orient(m, foot, body @ tilt(-4 if side == "L" else 6, "Z") @ tilt(14))
    grip, aim = LIE_AT + body @ LIE_GRIP, (body @ LIE_AIM).normalized()
    best = None
    for degrees in range(-180, 180, 10):
        copy = {b: v.copy() for b, v in m.items()}
        miss, bend, twist = reach(rig, copy, "R", lance_hand(rig, grip, aim, math.radians(degrees)), body @ Vector((-1, 0.2, -0.3)))
        cost = bend ** 2 + 0.3 * twist ** 2 + 20 * miss
        if best is None or cost < best[0]:
            best = (cost, copy)
    m = best[1]
    low = rig.skin(m)[rig.is_rider][:, 2].min()
    rig.move(m, "rider_hips", Matrix.Translation((0, 0, -low)))
    log("  lying: lowered by", round(low, 3), "| lance's lowest", round(rig.lance_skin(m)[:, 2].min(), 3))
    return m


def clip_death(rig, clips, idle):
    start, fall = clips["horse_Idle"][0], clips["wolf_dead"]
    thrown = Ride(**THROW_RIDE)
    choose_roll(rig, rig.place(fall[THROWN + DEATH_FROM]), [thrown])
    thrown.roll = idle.roll + (thrown.roll - idle.roll + math.pi) % (2 * math.pi) - math.pi
    ground = lying(rig)
    lie = rig.basis(ground)
    lie_at, lie_turn = ground["rider_hips"].translation.copy(), ground["rider_hips"].to_quaternion()
    riders = [b for b in rig.order if b.startswith("rider_")]
    out, off = [], None
    for f in range(DEATH_FRAMES + 1):
        source = fall[min(f + DEATH_FROM, len(fall) - 1)]
        t = smoothstep(f, 0, DEATH_BLEND)
        pose = {b: start[b].lerp(source[b], t) for b in source}
        m = rig.place(pose)
        by, a, b = DEATH_SHIFT
        rig.move(m, "root", Matrix.Translation(by * smoothstep(f, a, b)))
        low = rig.skin(m)[~rig.is_rider][:, 2].min()
        rig.move(m, "root", Matrix.Translation((0, 0, -low)))
        ride_on(rig, m, idle.to(thrown, smoothstep(f, 0, THROWN - 2)), follow=0.6)
        if f > THROWN:
            hips = m["rider_hips"]
            if off is None:
                off = (out[-1]["rider_hips"].copy(), rig.basis(out[-1]))
            t = min((f - THROWN) / (LANDED - THROWN), 1.0)
            z0, z1 = off[0].translation.z, lie_at.z
            at = off[0].translation.lerp(lie_at, 1 - (1 - t) ** 1.4)
            at.z = z0 + (z1 - z0) * t ** 1.5 + 0.12 * t * (1 - t)
            if f > LANDED:
                u = min((f - LANDED) / (RESTS - LANDED), 1.0)
                at.z += BOUNCE * 4 * u * (1 - u)
            turn = off[0].to_quaternion().slerp(lie_turn, smoothstep(t, 0.0, 1.0))
            loose = smoothstep(t, 0.0, 0.95)
            m["rider_hips"] = Matrix.Translation(at) @ turn.to_matrix().to_4x4()
            for b in riders[1:]:
                m[b] = m[rig.parent[b]] @ rig.local[b] @ off[1][b].lerp(lie[b], loose)
            low = min(rig.skin(m)[rig.is_rider][:, 2].min(), rig.lance_skin(m)[:, 2].min())
            if low < 0:
                rig.move(m, "rider_hips", Matrix.Translation((0, 0, -low)))
        out.append(m)
    size = np.r_[rig.skin(out[-1]), rig.lance_skin(out[-1])]
    log("  ends within x", size[:, 0].min().round(2), size[:, 0].max().round(2), "y", size[:, 1].min().round(2), size[:, 1].max().round(2))
    return out


# ---------------------------------------------------------------- output

def write_clip(rig, name, frames):
    """Keys every bone on every frame."""
    arm = rig.arm
    action = bpy.data.actions.new(name)
    slot = action.slots.new("OBJECT", arm.name)
    bag = action.layers.new("Layer").strips.new(type="KEYFRAME").channelbag(slot, ensure=True)
    poses = [rig.basis(m) for m in frames]
    times = np.arange(len(frames), dtype=float)
    for b in rig.order:
        parts = [p[b].decompose() for p in poses]
        turns = [q.copy() for _, q, _ in parts]
        for p, q in zip(turns, turns[1:]):
            if p.dot(q) < 0:
                q.negate()                             # one hemisphere: no spins between keys
        tracks = [("location", [p[0] for p in parts], 3), ("rotation_quaternion", turns, 4)]
        if any((p[2] - Vector((1, 1, 1))).length > 1e-3 for p in parts):
            tracks.append(("scale", [p[2] for p in parts], 3))
        for channel, values, size in tracks:
            for i in range(size):
                fc = bag.fcurves.new(f'pose.bones["{b}"].{channel}', index=i, group_name=b)
                fc.keyframe_points.add(len(times))
                fc.keyframe_points.foreach_set("co", np.c_[times, [v[i] for v in values]].ravel())
                for kp in fc.keyframe_points:
                    kp.interpolation = "LINEAR"
                fc.update()
    ad = arm.animation_data_create()
    track = ad.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action).action_slot = slot
    track.mute = True
    action.use_fake_user = True


MAX_STRETCH, MAX_FLOAT = 0.15, 0.03   # metres: of the rider's skin, and above or below the ground


def stretch(rig, frames, triangles):
    """The most any edge of the rider grows over a clip (metres), the frame, and where it is in the rest pose."""
    edges = np.concatenate([triangles[:, [0, 1]], triangles[:, [1, 2]], triangles[:, [2, 0]]])
    rest = rig.points[:, :3]
    before = np.linalg.norm(rest[edges[:, 0]] - rest[edges[:, 1]], axis=1)
    best = (0.0, None, None)
    for f, m in enumerate(frames[::3]):
        p = rig.skin(m)
        grown = np.linalg.norm(p[edges[:, 0]] - p[edges[:, 1]], axis=1) - before
        i = int(np.argmax(grown))
        if grown[i] > best[0]:
            best = (round(float(grown[i]), 3), f * 3, rest[edges[i, 0]].round(2).tolist())
    return best


def build_clips(arm, body, lance, clips):
    rig = Rig(arm, body, lance)
    out = {}
    out["Idle_Mounted"], idle = clip_idle(rig, clips)
    out["Run_Mounted"] = clip_run(rig, clips)
    start = clips["horse_Idle"][0]
    for name, step in step_clips().items():
        out[name] = clip_attack(rig, start, idle, step, name)
    out["Hit_Mounted"] = clip_hit(rig, start, idle)
    out["Death_Mounted"] = clip_death(rig, clips, idle)
    lance.data.calc_loop_triangles()
    triangles = rig.triangles
    horse = triangles[~rig.is_rider[triangles].any(1)].tolist()
    man = triangles[rig.is_rider[triangles].all(1) & (rig.weights[:, rig.order.index("rider_hand.R")][triangles].max(1) < 0.5)].tolist()
    man_all = triangles[rig.is_rider[triangles].all(1)]
    lance_triangles = [t.vertices[:] for t in lance.data.loop_triangles]
    for name, frames in out.items():
        cuts = {"horse": [], "rider": []}
        for f, m in enumerate(frames):
            skin = rig.skin(m).tolist()
            blade = BVHTree.FromPolygons(rig.lance_skin(m).tolist(), lance_triangles)
            for what, part in (("horse", horse), ("rider", man)):
                if BVHTree.FromPolygons(skin, part).overlap(blade):
                    cuts[what].append(f)
        worst = stretch(rig, frames, man_all)
        log(name, "longest stretch", worst)
        assert worst[0] < MAX_STRETCH, "the rider's skin tears"
        log(name, "lance cuts the horse at", cuts["horse"], "the rider at", cuts["rider"])
        low = [rig.skin(m)[:, 2].min() for m in frames]
        assert not cuts["horse"] and not cuts["rider"], "the lance goes through somebody"
        grounded = not name.startswith(("Run_", "Attack_"))      # these two leap
        assert min(low) > -MAX_FLOAT and (max(low) < MAX_FLOAT or not grounded), (name, "off the ground", min(low), max(low))
        log(name, len(frames) - 1, "frames; lowest point", round(min(low), 3), "to", round(max(low), 3))
        write_clip(rig, name, frames)
    return rig, out


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    folder = argv[0]
    out = argv[1] if len(argv) > 1 else folder
    arm, body, lance, clips = build_model(folder)
    build_clips(arm, body, lance, clips)
    export(arm, os.path.join(out, OUT_NAME))


if __name__ == "__main__":
    main()
