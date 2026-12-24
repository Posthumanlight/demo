"""Magi Synesis: a low-poly staff, a rig taken from the Magi Noviate, the staff in her right hand, and a staff cast.

From the repo root:
blender --background --factory-startup --python raw_assets/f0_empire/units/t2_u1_magi_synesis_build.py --
    raw_assets/f0_empire/units [<output folder>]

Rebuilds everything from the untouched exports in that folder: tweak the numbers below and re-run. Hand edits to the
.blend are lost on the next run.
    in:  t2_u1_magi_synesis.glb          her body: one static mesh, no skeleton
         t2_u1_magi_synesis_weapon.glb   her staff
         t2_magi_noviate.glb             the skeleton, skin weights and clips (nearly the same body and robe)
    out: t2_u1_magi_synesis_weapon_low.glb      the low-poly staff alone
         t2_u1_magi_synesis_staff.blend / .glb  the rigged body with the staff (the .glb is what goes into assets/)
The model faces -Y in Blender (+Z in glTF / Godot); Z is up; her right hand is at -X. Lengths are metres.
"""
import bpy, bmesh, sys, os, math
import numpy as np
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree
from bpy_extras import anim_utils

BODY, WEAPON, DONOR = "t2_u1_magi_synesis.glb", "t2_u1_magi_synesis_weapon.glb", "t2_magi_noviate.glb"
OUT_WEAPON, OUT_NAME = "t2_u1_magi_synesis_weapon_low.glb", "t2_u1_magi_synesis_staff"

# ---------------------------------------------------------------- staff
# Staff space: origin = grip centre, +Z = toward the crown (+Y in glTF / Godot). h = share of the length, from the foot.
STAFF_LENGTH = 1.7
STAFF_TRIANGLES = 560
TRIANGLE_RANGE = (300, 600)
GRIP_H = 0.625                     # middle of the leather
SHAFT_SLIM = 0.64                  # the shaft's thickness, as a share of the export's: thin enough for her hand
SLIM_BLEND = (0.74, 0.80)          # h where the slim shaft grows back to the crown's full size
CROWN_H = 0.90                     # middle of the crown, where a spell leaves
# The shaft is turned again on a lathe, as wide as the export at these h (the foot's tip, its bulge, its neck, a
# moulding, the shaft, a double moulding, the leather, a moulding, the upper shaft); the crown above is the export's own,
# with fewer triangles.
SHAFT_RINGS = (0.0, 0.0975, 0.128, 0.140, 0.1475, 0.156, 0.552, 0.560, 0.575, 0.581, 0.676, 0.6875, 0.698, 0.750)
SHAFT_TOP = 0.764                  # as wide as the last ring: ends inside the crown's collar
LEATHER_RINGS = (0.581, 0.676)
SHAFT_SIDES = 8
CROWN_CUT = 0.757
SHARP_DEGREES = 50.0               # more than the 45 between two sides of the shaft, so that it looks round
# Two materials, no textures: the export's are flat colours. sRGB colour, metallic, roughness.
BRASS = ((245, 175, 32), 0.6, 0.35)
LEATHER = ((117, 64, 26), 0.0, 0.8)
BRASS_SLOT, LEATHER_SLOT = 0, 1


def log(*a):
    print("SYNESIS", *a)


def update():
    bpy.context.view_layer.update()


def import_glb(path):
    """Imports a .glb and returns its objects by type, without the importer's bone display shape."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    for ob in [o for o in new if o.name.startswith("Icosphere")]:
        new.remove(ob)
        bpy.data.objects.remove(ob)
    return {kind: next((o for o in new if o.type == kind), None) for kind in ("MESH", "ARMATURE")}


def base_colour(ob):
    """(pixels as a height x width x RGB array of sRGB values, uv per loop) of a mesh's base colour texture."""
    nodes = ob.data.materials[0].node_tree.nodes
    image = nodes["Principled BSDF"].inputs["Base Color"].links[0].from_node.image
    w, h = image.size
    pixels = np.empty(w * h * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    uv = np.empty(len(ob.data.loops) * 2, dtype=np.float32)
    ob.data.uv_layers.active.data.foreach_get("uv", uv)
    return pixels.reshape(h, w, 4)[:, :, :3], uv.reshape(-1, 2)


def sample(pixels, uv):
    h, w = pixels.shape[:2]
    return pixels[np.clip((uv[:, 1] * h).astype(int), 0, h - 1), np.clip((uv[:, 0] * w).astype(int), 0, w - 1)]


def linear(srgb):
    return tuple(((c / 255 + 0.055) / 1.055) ** 2.4 if c > 10 else c / 255 / 12.92 for c in srgb) + (1.0,)


def plain_material(name, spec):
    colour, metallic, roughness = spec
    mat = bpy.data.materials.new(name)
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = linear(colour)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def smoothstep(x, a, b):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def triangle_count(me):
    return sum(len(p.vertices) - 2 for p in me.polygons)


def staff_z(h):
    return (h - GRIP_H) * STAFF_LENGTH


def turn_shaft(bm, tree):
    """Adds the shaft to `bm`: a closed lathe shape whose rings are as wide as the surface in `tree`."""
    rings = []

    def ring(h, r):
        rings.append((h, [bm.verts.new((r * math.cos(2 * math.pi * k / SHAFT_SIDES),
                                        r * math.sin(2 * math.pi * k / SHAFT_SIDES), staff_z(h)))
                          for k in range(SHAFT_SIDES)]))

    for h in SHAFT_RINGS[1:]:
        # From outside toward the axis; only the shaft is this close to it (the crown is wider).
        widths = []
        for k in range(16):
            out = Vector((math.cos(k * math.pi / 8), math.sin(k * math.pi / 8), 0.0))
            hit = tree.ray_cast(Vector((0, 0, staff_z(h))) + out * 0.08, -out)[0]
            widths.append(math.hypot(hit.x, hit.y))
        r = sum(widths) / len(widths) / math.cos(math.pi / SHAFT_SIDES) ** 0.5   # as wide as the round one on average
        ring(h, r)
    ring(SHAFT_TOP, r)
    tip = bm.verts.new((0, 0, staff_z(0.0)))
    for k in range(SHAFT_SIDES):
        j = (k + 1) % SHAFT_SIDES
        bm.faces.new((tip, rings[0][1][j], rings[0][1][k])).material_index = BRASS_SLOT
        for (h, low), (_, high) in zip(rings, rings[1:]):
            face = bm.faces.new((low[k], low[j], high[j], high[k]))
            face.material_index = LEATHER_SLOT if h == LEATHER_RINGS[0] else BRASS_SLOT
    bm.faces.new(rings[-1][1]).material_index = BRASS_SLOT


def decimate(ob, triangles):
    mod = ob.modifiers.new("Decimate", "DECIMATE")
    mod.ratio = triangles / triangle_count(ob.data)
    mod.use_collapse_triangulate = True
    with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob]):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def build_staff(folder):
    ob = import_glb(os.path.join(folder, WEAPON))["MESH"]
    me = ob.data
    me.transform(ob.matrix_world)
    ob.matrix_world = Matrix.Identity(4)
    ob.name = me.name = "Staff"
    before = triangle_count(me)

    # Into staff space, on the shaft's own axis (the export's shaft stands 2.5 cm beside the origin), and slimmer.
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    foot = min(v.co.z for v in bm.verts)
    height = max(v.co.z for v in bm.verts) - foot
    scale = STAFF_LENGTH / height
    shaft = [v.co for v in bm.verts if 0.16 < (v.co.z - foot) / height < 0.55]
    axis = Vector([(min(c[i] for c in shaft) + max(c[i] for c in shaft)) / 2 for i in (0, 1)])
    for v in bm.verts:
        h = (v.co.z - foot) / height
        r = scale * (SHAFT_SLIM + (1 - SHAFT_SLIM) * smoothstep(h, *SLIM_BLEND))
        v.co = Vector(((v.co.x - axis.x) * r, (v.co.y - axis.y) * r, staff_z(h)))
    crown_width = max(math.hypot(v.co.x, v.co.y) for v in bm.verts) * 2
    whole = BVHTree.FromBMesh(bm)

    shaft_bm = bmesh.new()
    turn_shaft(shaft_bm, whole)
    shaft_triangles = sum(len(f.verts) - 2 for f in shaft_bm.faces)
    cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, staff_z(CROWN_CUT)),
                                 plane_no=(0, 0, 1), clear_inner=True)["geom_cut"]
    bmesh.ops.holes_fill(bm, edges=[e for e in cut if isinstance(e, bmesh.types.BMEdge)])
    for layer in list(bm.loops.layers.uv):
        bm.loops.layers.uv.remove(layer)
    bm.to_mesh(me)
    bm.free()
    if "custom_normal" in me.attributes:
        me.attributes.remove(me.attributes["custom_normal"])
    decimate(ob, STAFF_TRIANGLES - shaft_triangles)
    crown_triangles = triangle_count(me)

    shaft_me = bpy.data.meshes.new("Shaft")
    shaft_bm.to_mesh(shaft_me)
    shaft_bm.free()
    bm = bmesh.new()
    bm.from_mesh(me)
    for face in bm.faces:
        face.material_index = BRASS_SLOT
    bm.from_mesh(shaft_me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    open_edges = sum(1 for e in bm.edges if len(e.link_faces) != 2)
    bm.to_mesh(me)
    bm.free()
    bpy.data.meshes.remove(shaft_me)

    slots = [p.material_index for p in me.polygons]
    me.materials.clear()
    me.materials.append(plain_material("StaffBrass", BRASS))
    me.materials.append(plain_material("StaffLeather", LEATHER))
    me.polygons.foreach_set("material_index", slots)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.set_sharp_from_angle(angle=math.radians(SHARP_DEGREES))

    triangles = triangle_count(me)
    length = max(v.co.z for v in me.vertices) - min(v.co.z for v in me.vertices)
    width = max(math.hypot(v.co.x, v.co.y) for v in me.vertices) * 2
    log("staff", before, "->", triangles, "triangles: crown", crown_triangles, "shaft", shaft_triangles, "| length",
        round(length, 3), "crown width", round(width, 3), "was", round(crown_width, 3), "| grip",
        round(200 * max(math.hypot(v.co.x, v.co.y) for v in me.vertices if abs(v.co.z) < 0.08), 1), "cm thick")
    assert TRIANGLE_RANGE[0] <= triangles <= TRIANGLE_RANGE[1], triangles
    assert open_edges == 0, "the staff has holes"
    assert abs(length / STAFF_LENGTH - 1) < 0.03 and abs(width / crown_width - 1) < 0.03, "the outline changed"
    return ob


# ---------------------------------------------------------------- rig
HEIGHT = 1.9                       # the Noviate's
# Where the Noviate's joints sit in Synesis (she stands further forward: her hair takes the room behind her).
JOINTS = {
    "spine": (0.004, -0.070, 1.158), "Bone_000": (0.004, -0.070, 1.039),
    "spine.001": (0.006, -0.075, 1.250), "spine.002": (0.005, -0.080, 1.358), "spine.003": (0.003, -0.075, 1.474),
    "spine.004": (0.000, -0.065, 1.603), "spine.005": (0.000, -0.075, 1.677),
    "thigh.L": (0.092, -0.070, 1.039), "shin.L": (0.110, -0.085, 0.579), "foot.L": (0.133, -0.039, 0.119),
    "thigh.R": (-0.100, -0.070, 1.039), "shin.R": (-0.163, -0.085, 0.579), "foot.R": (-0.217, -0.040, 0.119),
    "shoulder.L": (0.050, -0.030, 1.551), "upper_arm.L": (0.165, -0.030, 1.535),
    "forearm.L": (0.296, -0.042, 1.235), "hand.L": (0.423, -0.115, 1.010),
    "shoulder.R": (-0.035, -0.030, 1.551), "upper_arm.R": (-0.150, -0.030, 1.535),
    "forearm.R": (-0.300, -0.043, 1.235), "hand.R": (-0.418, -0.115, 1.010),
}
# These bones turn to point at their child's new place, so that a clip gives her arms the Noviate's directions.
AIMED = {"upper_arm.L": "forearm.L", "forearm.L": "hand.L", "upper_arm.R": "forearm.R", "forearm.R": "hand.R"}
# How far the arm's skin is from the line through its joints, at the shoulder, the elbow, the wrist and the fingertips.
ARM_RADII = (0.065, 0.065, 0.050, 0.080)
ARM_START = 0.10                   # metres below the shoulder joint: above it the arm and the chest share weights
FINGERTIPS = {"L": (0.480, -0.150, 0.850), "R": (-0.480, -0.150, 0.850)}
# Right hand: knuckle, joint(s), tip.
FINGERS = {
    "f_index": ((-0.467, -0.175, 0.932), (-0.474, -0.176, 0.9085), (-0.480, -0.1845, 0.886), (-0.483, -0.191, 0.868)),
    "f_middle": ((-0.470, -0.155, 0.922), (-0.486, -0.149, 0.895), (-0.4915, -0.155, 0.870), (-0.487, -0.158, 0.851)),
    "f_ring": ((-0.470, -0.127, 0.918), (-0.475, -0.1205, 0.895), (-0.4775, -0.1245, 0.871), (-0.475, -0.129, 0.853)),
    "f_pinky": ((-0.457, -0.093, 0.924), (-0.460, -0.091, 0.905), (-0.4635, -0.090, 0.886), (-0.464, -0.091, 0.873)),
    "thumb": ((-0.418, -0.158, 0.958), (-0.4195, -0.181, 0.930), (-0.427, -0.183, 0.906)),
}
SMOOTH_PASSES = 3                  # over the transferred weights
# Robe and cloak below this height share their weights with everything around them, so that pleats, lining and cloak move as
# one cloth: a few percent more of the other leg in every second pleat tears the hem when she runs.
CLOTH_TOP = (1.00, 1.15)           # fully below the first height, not at all above the second
CLOTH_RADIUS = 0.07
ORNAMENT_TRIANGLES = 110           # loose pieces up to this size move rigidly with the body under them (not her feet)
# Grip: the staff's centre from the middle of the knuckles, toward the palm and along the fingers.
GRIP_PALM, GRIP_ALONG = 0.023, 0.0265
STAFF_RADIUS = 0.025               # of the leather
FINGER_RADIUS = 0.007


def finger_bone(finger, joint):
    return f"{finger}.{joint + 1:02d}.R"


FINGER_BONES = [finger_bone(f, j) for f, points in FINGERS.items() for j in range(len(points) - 1)]


def arm_bones(side):
    return [f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"]


def weld(points):
    """(welded points, index of each point's welded one)"""
    _, first, inverse = np.unique(np.round(points / 1e-5).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    return points[first], inverse.reshape(-1)


def islands(count, triangles):
    parent = list(range(count))

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x
    for a, b, c in triangles.tolist():
        root = find(a)
        parent[find(b)] = root
        parent[find(c)] = root
    return np.array([find(i) for i in range(count)])


def feet_islands(points, to_weld, triangles):
    """Which vertices belong to a foot: a loose piece that touches the ground. (points: welded)"""
    island = islands(len(points), to_weld[triangles])
    size = np.bincount(island, minlength=len(points))
    lowest = np.full(len(points), np.inf)
    np.minimum.at(lowest, island, points[:, 2])
    return ((lowest < 0.03) & (size < 0.1 * len(points)))[island][to_weld]


def mesh_arrays(me):
    me.calc_loop_triangles()
    points = np.empty(len(me.vertices) * 3, dtype=np.float64)
    me.vertices.foreach_get("co", points)
    triangles = np.empty(len(me.loop_triangles) * 3, dtype=np.int64)
    me.loop_triangles.foreach_get("vertices", triangles)
    return points.reshape(-1, 3), triangles.reshape(-1, 3)


def along_chain(points, chain):
    """For every point: (distance to the chain of segments, length along it to the nearest place, which is negative before
    its start)."""
    best = np.full(len(points), np.inf)
    where = np.zeros(len(points))
    start = 0.0
    for i, (a, b) in enumerate(zip(chain, chain[1:])):
        a, b = np.array(a), np.array(b)
        length = np.linalg.norm(b - a)
        t = (points - a) @ (b - a) / length ** 2
        clamped = np.clip(t, 0.0, 1.0)
        d = np.linalg.norm(points - (a + clamped[:, None] * (b - a)), axis=1)
        s = start + (t if i == 0 else np.maximum(t, 0.0)) * length
        closer = d < best
        best[closer], where[closer] = d[closer], s[closer]
        start += length
    return best, where


class Surface:
    """A skinned surface to read weights from: the weights at the nearest point of the faces `allowed` lets through."""

    def __init__(self, points, triangles, weights, allowed):
        self.points, self.weights = points, weights
        self.triangles = triangles[allowed]
        self.tree = BVHTree.FromPolygons(points.tolist(), self.triangles.tolist())

    def read(self, point):
        hit, _, face, _ = self.tree.find_nearest(Vector(point))
        corners = self.triangles[face]
        a, b, c = self.points[corners]
        n = np.cross(b - a, c - a)
        area = n @ n
        p = np.array(hit)
        if area < 1e-18:
            return self.weights[corners[0]]
        u = np.clip(np.array([np.cross(c - b, p - b) @ n, np.cross(a - c, p - c) @ n, np.cross(b - a, p - a) @ n]) / area,
                    0, 1)
        return (self.weights[corners] * (u / u.sum())[:, None]).sum(0)


def load_donor(folder):
    parts = import_glb(os.path.join(folder, DONOR))
    return parts["ARMATURE"], parts["MESH"]


def donor_weights(mesh, names):
    weights = np.zeros((len(mesh.data.vertices), len(names)))
    column = {g.index: names.index(g.name) for g in mesh.vertex_groups}
    for v in mesh.data.vertices:
        for g in v.groups:
            weights[v.index, column[g.group]] = g.weight
    return weights / weights.sum(1, keepdims=True)


def fit_skeleton(arm):
    """Moves the joints into Synesis' body; returns how each bone's rest frame moved."""
    old = {b.name: b.matrix_local.copy() for b in arm.data.bones}
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for eb in arm.data.edit_bones:
        rot = old[eb.name].to_3x3()
        if eb.name in AIMED:
            to = Vector(JOINTS[AIMED[eb.name]]) - Vector(JOINTS[eb.name])
            rot = rot.col[1].normalized().rotation_difference(to.normalized()).to_matrix() @ rot
            eb.length = to.length
        eb.matrix = Matrix.Translation(JOINTS[eb.name]) @ rot.to_4x4()
    hand = arm.data.edit_bones["hand.R"]
    for finger, points in FINGERS.items():
        parent = hand
        for j, (a, b) in enumerate(zip(points, points[1:])):
            eb = arm.data.edit_bones.new(finger_bone(finger, j))
            eb.head, eb.tail = a, b
            eb.align_roll(Vector((1, 0, 0)))
            eb.parent = parent
            parent = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return {name: arm.data.bones[name].matrix_local @ m.inverted() for name, m in old.items()}


def load_body(folder):
    ob = import_glb(os.path.join(folder, BODY))["MESH"]
    me = ob.data
    me.transform(ob.matrix_world)
    ob.matrix_world = Matrix.Identity(4)
    low, high = min(v.co.z for v in me.vertices), max(v.co.z for v in me.vertices)
    scale = HEIGHT / (high - low)
    me.transform(Matrix.Scale(scale, 4) @ Matrix.Translation((0, 0, -low)))
    ob.name = "MagiSynesis"
    return ob


def finger_weights(points, on_hand, names, weights):
    """Gives the right hand's fingers to their bones: half and half at a joint, all of the last bone at the tip."""
    reach = {f: along_chain(points, chain) for f, chain in FINGERS.items()}
    order = list(FINGERS)
    nearest = np.argmin([reach[f][0] for f in order], axis=0)
    counts = {}
    for i in np.where(on_hand)[0]:
        finger = order[nearest[i]]
        s = reach[finger][1][i]
        chain = FINGERS[finger]
        lengths = [np.linalg.norm(np.subtract(b, a)) for a, b in zip(chain, chain[1:])]
        if s < -0.3 * lengths[0]:
            continue                                   # the palm
        stops = np.concatenate([[0.0], np.cumsum(lengths)])
        bones = ["hand.R"] + [finger_bone(finger, j) for j in range(len(lengths))]
        # Each bone's weight peaks in the middle of its own stretch; the hand's lies before the knuckle.
        middles = np.concatenate([[-0.5 * lengths[0]], (stops[:-1] + stops[1:]) / 2])
        middles[-1] = stops[-1] - 0.25 * lengths[-1]
        w = np.array([np.interp(s, middles, np.eye(len(bones))[k]) for k in range(len(bones))])
        weights[i] = 0.0
        for bone, value in zip(bones, w):
            weights[i, names.index(bone)] = value
        counts[finger] = counts.get(finger, 0) + 1
    log("finger vertices", counts)


def skin(arm, body, donor, moved):
    donor_names = [b.name for b in arm.data.bones if b.name not in FINGER_BONES]
    names = donor_names + FINGER_BONES
    column = {n: i for i, n in enumerate(names)}

    # The Noviate's surface, bent to Synesis' joints, so that the two arms lie in the same place.
    dw = donor_weights(donor, donor_names)
    dp, dt = mesh_arrays(donor.data)
    homogeneous = np.c_[dp, np.ones(len(dp))]
    bent = np.zeros_like(dp)
    for i, name in enumerate(donor_names):
        bent += dw[:, i:i + 1] * (homogeneous @ np.array(moved[name]).T)[:, :3]
    share = {side: dw[:, [column[b] for b in arm_bones(side)]].sum(1)[dt].mean(1) for side in "LR"}
    low_arm = dw[:, [column[f"{b}.{s}"] for b in ("forearm", "hand") for s in "LR"]].sum(1)[dt].mean(1)
    # The feet are stubs of their own under the robe: the robe's hem must not follow them, nor they the robe.
    feet = feet_islands(*weld(dp), dt)[dt[:, 0]]
    everything = Surface(bent, dt, dw, ~feet)
    feet_only = Surface(bent, dt, dw, feet)
    arm_only = {side: Surface(bent, dt, dw, share[side] > 0.5) for side in "LR"}
    no_low_arm = Surface(bent, dt, dw, (low_arm < 0.3) & ~feet)
    no_arm = Surface(bent, dt, dw, share["L"] + share["R"] < 0.15)

    # Synesis' vertices by what they are: arm (skin close to the arm's joints), hair (brown), the rest.
    raw, raw_triangles = mesh_arrays(body.data)
    points, to_weld = weld(raw)
    triangles = to_weld[raw_triangles]
    pixels, uv = base_colour(body)
    loops = np.empty(len(body.data.loops), dtype=np.int64)
    body.data.loops.foreach_get("vertex_index", loops)
    colour = np.zeros((len(points), 3))
    np.add.at(colour, to_weld[loops], sample(pixels, uv))
    colour /= np.bincount(to_weld[loops], minlength=len(points))[:, None]
    r, g, b = colour.T
    is_hair = (r < 0.55) & (r > 1.35 * g) & (b < g) & (points[:, 2] > 0.95)
    is_skin = (r > 0.5) & (b < 0.75 * r)
    kind = np.where(is_hair, "hair", "rest").astype("<U5")
    for side in "LR":
        chain = [JOINTS[n] for n in arm_bones(side)] + [FINGERTIPS[side]]
        d, s = along_chain(points, chain)
        lengths = [np.linalg.norm(np.subtract(q, p)) for p, q in zip(chain, chain[1:])]
        stops = np.concatenate([[0.0], np.cumsum(lengths)])
        near = d < np.interp(s, stops, ARM_RADII)
        kind[near & is_skin & (s > ARM_START)] = "arm" + side
        kind[near & is_skin & (s > -0.05) & (s <= ARM_START)] = "join"
        if side == "R":
            on_hand = near & is_skin & (s > stops[2] + 0.03)
    kind[feet_islands(points, np.arange(len(points)), triangles)] = "foot"
    sides = np.concatenate([triangles[:, [0, 1]], triangles[:, [1, 2]], triangles[:, [2, 0]]])
    edges = np.unique(np.sort(sides, axis=1), axis=0)
    # A vertex among those of an arm belongs to it, whatever its colour.
    for side in "LR":
        inside = (kind == "arm" + side).astype(float)
        votes = np.zeros(len(points))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(votes, edges[:, a], inside[edges[:, b]])
        stray = (votes > 0.6 * np.bincount(edges.ravel(), minlength=len(points))) & (inside == 0) & (kind != "join")
        kind[stray] = "arm" + side
        if side == "R":
            on_hand |= stray & (points[:, 2] < JOINTS["hand.R"][2])
    log("vertices", {str(k): int((kind == k).sum()) for k in np.unique(kind)})

    source = {"foot": feet_only, "hair": no_arm, "rest": no_low_arm, "join": everything, "armL": arm_only["L"], "armR": arm_only["R"]}
    weights = np.zeros((len(points), len(names)))
    for i, p in enumerate(points):
        weights[i, :len(donor_names)] = source[str(kind[i])].read(p)

    # Smooth along the surface, not between an arm and what hangs next to it.
    zone = np.array([{"armL": 1, "armR": 2, "hair": 3}.get(str(k), 0) for k in kind])
    join = kind == "join"
    same = (zone[edges[:, 0]] == zone[edges[:, 1]]) | join[edges[:, 0]] | join[edges[:, 1]]
    edges = edges[same]
    for _ in range(SMOOTH_PASSES):
        total, count = weights.copy(), np.ones(len(points))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(total, edges[:, a], weights[edges[:, b]])
            np.add.at(count, edges[:, a], 1)
        weights = total / count[:, None]

    cloth = np.where((kind == "rest") & (points[:, 2] < CLOTH_TOP[1]))[0]
    apart = np.linalg.norm(points[cloth][:, None] - points[cloth][None], axis=2)
    near = np.exp(-0.5 * (apart / CLOTH_RADIUS) ** 2)
    shared = near @ weights[cloth] / near.sum(1, keepdims=True)
    much = np.array([1 - smoothstep(z, *CLOTH_TOP) for z in points[cloth, 2]])[:, None]
    weights[cloth] = shared * much + weights[cloth] * (1 - much)

    finger_weights(points, on_hand, names, weights)

    # Loose pieces (scrolls, brooch, buckles, gem, locks of hair) move rigidly with the body under them.
    island = islands(len(points), triangles)
    sizes = np.bincount(island[triangles[:, 0]], minlength=len(points))
    main = int(np.argmax(sizes))
    under = Surface(points, triangles, weights, (island[triangles[:, 0]] == main) & ~np.isin(zone[triangles], (1, 2)).any(1))
    pieces = 0
    for root in np.where((sizes > 0) & (sizes <= ORNAMENT_TRIANGLES))[0]:
        piece = island == root
        if (kind[piece] == "foot").any():
            continue
        weights[piece] = under.read(points[piece].mean(0))
        pieces += 1

    # At most 4 bones per vertex.
    order = np.argsort(-weights, axis=1)
    np.put_along_axis(weights, order[:, 4:], 0.0, axis=1)
    weights[weights < 0.01] = 0.0
    total = weights.sum(1, keepdims=True)
    assert (total > 0.5).all(), "a vertex without weights"
    weights /= total
    log("skinned", len(points), "points,", pieces, "loose pieces")

    for i, name in enumerate(names):
        group = body.vertex_groups.new(name=name)
        column_weights = weights[to_weld, i]
        for v in np.where(column_weights > 0)[0].tolist():
            group.add([v], float(column_weights[v]), "REPLACE")
    body.parent = arm
    body.modifiers.new("Armature", "ARMATURE").object = arm


# ---------------------------------------------------------------- grip

def turn_bone(pb, rot):
    """Rotates a pose bone about its head (armature space)."""
    head = pb.head.copy()
    pb.matrix = Matrix.Translation(head) @ rot.to_4x4() @ Matrix.Translation(-head) @ pb.matrix
    update()


def point_bone(pb, direction):
    turn_bone(pb, pb.y_axis.normalized().rotation_difference(direction.normalized()).to_matrix())


def hold_staff(arm, staff):
    """Puts the staff into the resting right hand, closes the fingers around it and returns their pose."""
    knuckles = {f: Vector(FINGERS[f][0]) for f in FINGERS if f != "thumb"}
    middle = sum(knuckles.values(), Vector()) / len(knuckles)
    a = (knuckles["f_index"] - knuckles["f_pinky"]).normalized()        # the crown is on the thumb's side
    f = sum((Vector(FINGERS[k][2]) - knuckles[k] for k in knuckles), Vector())
    f = (f - f.dot(a) * a).normalized()
    n = f.cross(a)
    if n.dot(Vector(FINGERS["thumb"][0]) - middle) < 0:
        n = -n
    centre = middle + n * GRIP_PALM + f * GRIP_ALONG
    x = n
    y = a.cross(x)
    world = Matrix.Translation(centre) @ Matrix((x, y, a)).transposed().to_4x4()

    arm.data.pose_position = "REST"
    update()
    staff.parent, staff.parent_type, staff.parent_bone = arm, "BONE", "hand.R"
    update()
    staff.matrix_world = world
    arm.data.pose_position = "POSE"
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    update()

    # Each joint goes around the staff, a finger's thickness off it, as far as its bone is long.
    ring = STAFF_RADIUS + FINGER_RADIUS
    for finger, points in FINGERS.items():
        way = 1 if finger == "thumb" else -1
        place = Vector(points[0])
        offset = place - centre
        side = offset.dot(a) * a
        angle = math.atan2(offset.dot(f), offset.dot(n))
        for j, (p, q) in enumerate(zip(points, points[1:])):
            length = (Vector(q) - Vector(p)).length
            target = place
            for _ in range(720):
                angle += way * math.radians(0.5)
                target = centre + side + (n * math.cos(angle) + f * math.sin(angle)) * ring
                if (target - place).length >= length and (j > 0 or (target - place).dot(f) > 0):
                    break
            pb = arm.pose.bones[finger_bone(finger, j)]
            point_bone(pb, target - pb.head)
            place = pb.tail.copy()
        log("grip", finger, "ends at", round(math.degrees(angle) % 360), "degrees around the staff")
    return {name: arm.pose.bones[name].rotation_quaternion.copy() for name in FINGER_BONES}


# ---------------------------------------------------------------- clips
FPS = 24
CLIPS = ("Idle_12", "Running", "Hit_Reaction_1", "Strangled_and_Fall_Forward")
IDLE = "Idle_12"
ATTACK = "Attack_Staff_Cast"
ARM = ("upper_arm.R", "forearm.R", "hand.R")
MAX_REACH = 0.985                  # share of the arm's full length
ELBOW = Vector((-0.55, 0.45, -1.0))   # which way the elbow points
TWIST_TO_FOREARM = 0.5             # share of the hand's turn that the forearm takes over, so that the wrist doesn't wring

GRIP_FROM_FOOT = GRIP_H * STAFF_LENGTH
CROWN_FROM_GRIP = (CROWN_H - GRIP_H) * STAFF_LENGTH
CROWN_RADIUS = 0.22

# Idle: the staff stands here (its foot, on the ground).
PLANTED = Vector((-0.42, -0.27, 0.0))
# Hit: the staff stays planted and tilts with her: this share of her shoulder's movement.
HIT_FOLLOW = 0.8
# Run: the grip from the chest joint, and where the crown points.
RUN_GRIP, RUN_CROWN = Vector((-0.40, -0.02, -0.46)), Vector((0.0, -0.88, 0.48))
# Death: she sinks to her knees holding on to the planted staff, then it falls forward with her. The staff's foot, which
# way it falls, and at which frame it stands how steep (degrees, 90 = upright; > 90 leans toward her).
DEATH_FOOT, DEATH_FALL = Vector((-0.64, -0.72, 0.0)), Vector((0.02, -1.0, 0.0))
LYING = math.degrees(math.asin(CROWN_RADIUS / (CROWN_H * STAFF_LENGTH)))
DEATH_KEYS = ((0, 108), (79, 108), (97, 94), (139, 90), (151, 78), (157, 56), (163, 24), (168, LYING), (224, LYING))
SETTLE_FRAMES = 4                  # the Noviate's clip floats (19 cm at its end): she is lowered to the ground, smoothed

# Attack: frame, how the time runs from the key before it, chest twist (+ = right shoulder forward) and lean (degrees),
# left arm (degrees, - = forward), the grip, where the crown points. None = as in the idle's first frame.
ATTACK_KEYS = (
    (0, None, 0, 0, 0, None, None),
    (8, "smooth", -20, -8, -42, (-0.42, 0.00, 1.32), (-0.16, 0.50, 0.85)),       # lift, draw back
    (13, "strike", 22, 13, 18, (-0.23, -0.25, 1.11), (0.36, -0.88, 0.30)),       # thrust: the shot leaves
    (18, "smooth", 24, 14, 20, (-0.22, -0.28, 1.11), (0.36, -0.89, 0.28)),
    (30, "smooth", 0, 0, 0, None, None),
)
SHOT_FRAME = 13
SPINE_SHARE = (("spine.001", 0.25), ("spine.002", 0.35), ("spine.003", 0.40))
NECK_COUNTER = -0.7                # the neck turns back by this share of the twist, so that she keeps looking ahead
# Where the game starts the fireball (EventAnimation.chest and fireball.tres), in model metres.
BOARD_SCALE = 1.3 / HEIGHT         # UnitVisualDef.height
SHOT_START = Vector((0.0, -0.3, 1.3 * 0.6)) / BOARD_SCALE
SHOT_TOLERANCE = 0.2               # cells


def rotation_between(a, b):
    return a.normalized().rotation_difference(b.normalized()).to_matrix()


def bend_and_twist(q):
    """Angles (radians) of a rotation: away from the bone's own axis (Y), and around it."""
    twist = 2 * math.atan2(q.y, q.w)
    twist = (twist + math.pi) % (2 * math.pi) - math.pi
    straight = q @ Quaternion((0, 1, 0), -twist)
    return 2 * math.acos(min(abs(straight.w), 1.0)), twist


class StaffArm:
    """Moves the right arm so that the staff in its hand is where a clip wants it."""

    def __init__(self, arm, staff):
        self.arm = arm
        rest = {n: arm.data.bones[n].matrix_local.copy() for n in ("shoulder.R",) + ARM}
        self.rest = {n: m.to_3x3() for n, m in rest.items()}
        self.lengths = [(rest[ARM[i + 1]].translation - rest[ARM[i]].translation).length for i in (0, 1)]
        self.upper_offset = rest["shoulder.R"].inverted() @ rest["upper_arm.R"].translation
        for pb in arm.pose.bones:
            pb.matrix_basis = Matrix.Identity(4)
        update()
        self.rest_staff = staff.matrix_world.copy()
        self.hand_in_staff = self.rest_staff.inverted() @ rest["hand.R"]
        self.shortened = 0.0

    def staff_matrix(self, grip, crown, roll):
        turn = rotation_between(self.rest_staff.to_3x3().col[2], crown)
        spin = Matrix.Rotation(roll, 3, crown.normalized())
        return Matrix.Translation(grip) @ (spin @ turn @ self.rest_staff.to_3x3()).to_4x4()

    def solve(self, shoulder, grip, crown, roll):
        """(local rotations of the three arm bones, how much the wrist is strained, the staff's matrix) for a pose matrix
        of the shoulder bone. A staff out of reach comes nearer."""
        staff = self.staff_matrix(grip, crown, roll)
        hand = staff @ self.hand_in_staff
        start = shoulder @ self.upper_offset
        l1, l2 = self.lengths
        to = hand.translation - start
        d = min(to.length, (l1 + l2) * MAX_REACH)
        u = to.normalized()
        missing = u * d - to
        if missing.length > 1e-6:
            staff = Matrix.Translation(missing) @ staff
        along = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
        out = math.sqrt(max(l1 * l1 - along * along, 0.0))
        pole = (ELBOW - ELBOW.dot(u) * u).normalized()
        elbow = u * along + pole * out

        s = shoulder.to_3x3() @ self.rest["shoulder.R"].inverted()
        upper = s @ self.rest["upper_arm.R"]
        upper = rotation_between(upper.col[1], elbow) @ upper
        fore = upper @ self.rest["upper_arm.R"].inverted() @ self.rest["forearm.R"]
        fore = rotation_between(fore.col[1], u * d - elbow) @ fore
        straight = self.rest["forearm.R"].inverted() @ self.rest["hand.R"]
        wrist = ((fore @ straight).inverted() @ hand.to_3x3()).to_quaternion()
        bend, twist = bend_and_twist(wrist)
        fore = fore @ Matrix.Rotation(twist * TWIST_TO_FOREARM, 3, "Y")
        parent = {"upper_arm.R": s @ self.rest["upper_arm.R"],
                  "forearm.R": upper @ self.rest["upper_arm.R"].inverted() @ self.rest["forearm.R"],
                  "hand.R": fore @ straight}
        local = {n: (parent[n].inverted() @ m).to_quaternion()
                 for n, m in (("upper_arm.R", upper), ("forearm.R", fore), ("hand.R", hand.to_3x3()))}
        return local, bend * bend + 0.3 * twist * twist, staff, missing.length

    def best_roll(self, shoulders, grips, crowns, near=None):
        """The turn of the staff in the world that strains the wrist least over some poses (near: not far from it)."""
        def strain(roll):
            total = sum(self.solve(s, g, c, roll)[1] for s, g, c in zip(shoulders, grips, crowns))
            return total + (0.0 if near is None else 0.15 * (roll - near) ** 2)
        rolls = [math.radians(a) for a in range(-180, 180, 3)]
        if near is not None:
            rolls = [near + r for r in rolls]
        return min(rolls, key=strain)


def channelbag(action):
    return anim_utils.action_get_channelbag_for_slot(action, action.slots[0])


def set_track(action, bone, frames, values, channel="rotation_quaternion"):
    """Replaces one channel of a bone in a clip; rotations stay on one hemisphere, so that nothing spins between keys."""
    cb = channelbag(action)
    path = f'pose.bones["{bone}"].{channel}'
    for fc in [fc for fc in cb.fcurves if fc.data_path == path]:
        cb.fcurves.remove(fc)
    values = [v.copy() for v in values]
    if channel == "rotation_quaternion":
        for a, b in zip(values, values[1:]):
            if a.dot(b) < 0:
                b.negate()
    for i in range(len(values[0])):
        fc = cb.fcurves.new(path, index=i, group_name=bone)
        fc.keyframe_points.add(len(frames))
        for k, (frame, value) in enumerate(zip(frames, values)):
            fc.keyframe_points[k].co = (frame, value[i])
            fc.keyframe_points[k].interpolation = "LINEAR"
        fc.update()


def set_constant(action, bone, value, channel="rotation_quaternion"):
    start, end = action.frame_range
    set_track(action, bone, (start, end), (value, value), channel)


def show(arm, action, frame):
    arm.animation_data.action = action
    arm.animation_data.action_slot = action.slots[0]
    whole = math.floor(frame)
    bpy.context.scene.frame_set(whole, subframe=frame - whole)
    update()


def clip_frames(action, step=1):
    start, end = action.frame_range
    frames = [float(f) for f in range(math.ceil(start), math.floor(end) + 1, step)]
    return frames if end - frames[-1] < 1e-3 else frames + [end]


def at_keys(keys, frame):
    """A value between (frame, value) keys, moving smoothly from one to the next."""
    for (f0, a), (f1, b) in zip(keys, keys[1:]):
        if frame <= f1:
            return a + (b - a) * smoothstep(frame, f0, f1)
    return keys[-1][1]


def staff_low_point(staff_mesh, matrix):
    return min((matrix @ v.co).z for v in staff_mesh.vertices)


def settle(arm, body, action):
    """Lowers her in every frame of a clip until something of her touches the ground."""
    frames = clip_frames(action)
    root = arm.pose.bones["spine"]
    places, lows = [], []
    for f in frames:
        show(arm, action, f)
        places.append(root.location.copy())
        posed = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
        lows.append(min((posed.matrix_world @ v.co).z for v in posed.data.vertices))
    to_local = arm.data.bones["spine"].matrix_local.to_3x3().inverted()
    lowered = []
    for i, place in enumerate(places):
        near = lows[max(i - SETTLE_FRAMES, 0):i + SETTLE_FRAMES + 1]
        lowered.append(place + to_local @ Vector((0, 0, -sum(near) / len(near))))
    set_track(action, "spine", frames, lowered, "location")
    log(f"{action.name}: floated up to {max(lows):.2f}, now on the ground")


def make_clips(arm, body_mesh, staff, grip_pose):
    solver = StaffArm(arm, staff)
    pose = arm.pose.bones
    for name in [a.name for a in bpy.data.actions if a.name not in CLIPS]:
        bpy.data.actions.remove(bpy.data.actions[name])
    actions = {name: bpy.data.actions[name] for name in CLIPS}

    idle = actions[IDLE]
    show(arm, idle, 0.0)
    calm_shoulder = pose["shoulder.R"].rotation_quaternion.copy()
    for action in actions.values():
        set_constant(action, "shoulder.R", calm_shoulder)          # the raised or swinging shoulder of the old arm
        for bone, q in grip_pose.items():
            set_constant(action, bone, q)

    def shoulders_of(action, frames):
        """Per frame: the shoulder bone's pose, the chest joint and the arm's start."""
        result = []
        for f in frames:
            show(arm, action, f)
            m = pose["shoulder.R"].matrix.copy()
            result.append((m, pose["spine.003"].head.copy(), m @ solver.upper_offset))
        return result

    def bake(action, frames, body, grips, crowns, rolls):
        solved = [solver.solve(b[0], g, c, r) for b, g, c, r in zip(body, grips, crowns, rolls)]
        for bone in ARM:
            set_track(action, bone, frames, [s[0][bone] for s in solved])
        low = min(staff_low_point(staff.data, s[2]) for s in solved)
        log(f"{action.name}: staff's lowest point {low:.3f}, wrist strain up to",
            round(math.degrees(math.sqrt(max(s[1] for s in solved)))), "degrees, staff moved into reach by up to",
            round(max(s[3] for s in solved), 3))
        assert low > -0.02, f"{action.name}: the staff goes into the ground"
        return solved

    up = Vector((0, 0, 1))
    frames = clip_frames(idle, 4)
    body = shoulders_of(idle, frames)
    calm_arm_start = body[0][2]
    planted_grip = PLANTED + up * GRIP_FROM_FOOT
    idle_roll = solver.best_roll([b[0] for b in body], [planted_grip] * len(body), [up] * len(body))
    count = len(frames)
    bake(idle, frames, body, [planted_grip] * count, [up] * count, [idle_roll] * count)

    action = actions["Hit_Reaction_1"]
    frames = clip_frames(action)
    body = shoulders_of(action, frames)
    crowns = []
    for _, _, start in body:
        lean = (start - calm_arm_start) * HIT_FOLLOW
        crowns.append((Vector((lean.x, lean.y, 0)) + up * GRIP_FROM_FOOT).normalized())
    bake(action, frames, body, [PLANTED + c * GRIP_FROM_FOOT for c in crowns], crowns, [idle_roll] * len(frames))

    action = actions["Running"]
    frames = clip_frames(action)
    body = shoulders_of(action, frames)
    grips = [chest + RUN_GRIP for _, chest, _ in body]
    crowns = [RUN_CROWN.normalized()] * len(frames)
    roll = solver.best_roll([b[0] for b in body], grips, crowns)
    bake(action, frames, body, grips, crowns, [roll] * len(frames))

    action = actions["Strangled_and_Fall_Forward"]
    settle(arm, body_mesh, action)
    frames = clip_frames(action)
    body = shoulders_of(action, frames)
    crowns = []
    for f in frames:
        steep = math.radians(at_keys(DEATH_KEYS, f))
        crowns.append(DEATH_FALL.normalized() * math.cos(steep) + up * math.sin(steep))
    grips = [DEATH_FOOT + c * GRIP_FROM_FOOT for c in crowns]
    roll_keys, last = [], idle_roll
    for f, _ in DEATH_KEYS:
        i = min(int(f), len(frames) - 1)
        last = solver.best_roll([body[i][0]], [grips[i]], [crowns[i]], last)
        roll_keys.append((f, last))
    bake(action, frames, body, grips, crowns, [at_keys(roll_keys, f) for f in frames])

    make_attack(arm, staff, solver, idle, (planted_grip, up, idle_roll))
    for action in bpy.data.actions:
        action.use_fake_user = True                    # kept in the .blend, though no clip is the current one


def make_attack(arm, staff, solver, idle, planted):
    pose = arm.pose.bones
    show(arm, idle, 0.0)
    calm = {pb.name: (pb.location.copy(), pb.rotation_quaternion.copy(), pb.scale.copy()) for pb in pose}
    action = idle.copy()
    action.name = ATTACK
    cb = channelbag(action)
    for fc in list(cb.fcurves):
        cb.fcurves.remove(fc)
    last_frame = ATTACK_KEYS[-1][0]
    frames = [float(f) for f in range(last_frame + 1)]
    for name, (location, rotation, scale) in calm.items():
        set_track(action, name, (0, last_frame), (location, location), "location")
        set_track(action, name, (0, last_frame), (rotation, rotation))

    # The body first: chest, neck and left arm, frame by frame.
    ease = {"smooth": lambda t: t * t * (3 - 2 * t), "strike": lambda t: t ** 1.7}

    def between(frame):
        for a, b in zip(ATTACK_KEYS, ATTACK_KEYS[1:]):
            if frame <= b[0]:
                return a, b, ease[b[1]]((frame - a[0]) / (b[0] - a[0]))

    moving = [name for name, _ in SPINE_SHARE] + ["spine.004", "upper_arm.L"]
    tracks = {name: [] for name in moving}
    body = []
    arm.animation_data.action = None
    for frame in frames:
        a, b, t = between(frame)
        twist, lean, left = (a[i] + (b[i] - a[i]) * t for i in (2, 3, 4))
        for name, (location, rotation, scale) in calm.items():
            pose[name].location, pose[name].rotation_quaternion, pose[name].scale = location, rotation, scale
        update()
        for name, share in SPINE_SHARE:
            turn_bone(pose[name], Matrix.Rotation(math.radians(twist * share), 3, "Z")
                      @ Matrix.Rotation(math.radians(lean * share), 3, "X"))
        turn_bone(pose["spine.004"], Matrix.Rotation(math.radians(twist * NECK_COUNTER), 3, "Z"))
        turn_bone(pose["upper_arm.L"], Matrix.Rotation(math.radians(left), 3, "X"))
        for name in moving:
            tracks[name].append(pose[name].rotation_quaternion.copy())
        body.append(pose["shoulder.R"].matrix.copy())
    for name in moving:
        set_track(action, name, frames, tracks[name])

    # Then the staff: its place, its direction and its turn at the keys, and everything between them.
    keys, last = [], planted[2]
    for frame, _, _, _, _, grip, crown in ATTACK_KEYS:
        if grip is None:
            keys.append(planted)
            continue
        grip, crown = Vector(grip), Vector(crown).normalized()
        last = solver.best_roll([body[frame]], [grip], [crown], last)
        keys.append((grip, crown, last))
    solved = []
    for frame in frames:
        a, b, t = between(frame)
        (g0, c0, r0), (g1, c1, r1) = keys[ATTACK_KEYS.index(a)], keys[ATTACK_KEYS.index(b)]
        turn = Quaternion().slerp(c0.rotation_difference(c1), t)
        solved.append(solver.solve(body[int(frame)], g0.lerp(g1, t), turn @ c0, r0 + (r1 - r0) * t))
    for bone in ARM:
        set_track(action, bone, frames, [s[0][bone] for s in solved])

    low = min(staff_low_point(staff.data, s[2]) for s in solved)
    crown = solved[SHOT_FRAME][2] @ Vector((0, 0, CROWN_FROM_GRIP))
    off = (crown - SHOT_START).length * BOARD_SCALE
    log(ATTACK, last_frame / FPS, "s, shot at", round(SHOT_FRAME / last_frame, 3), "of it: the crown at",
        tuple(round(c, 2) for c in crown), "is", round(off, 3), "cells from where the fireball starts; staff's lowest point",
        round(low, 3), "; wrist", round(math.degrees(math.sqrt(max(s[1] for s in solved)))))
    assert low > -0.02, "the staff goes into the ground"
    assert off < SHOT_TOLERANCE, "the shot doesn't leave from the crown"


# ---------------------------------------------------------------- output

def export(path, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animation_mode="ACTIONS",
                              export_image_format="AUTO", export_yup=True)
    log("exported", path, os.path.getsize(path) // 1024, "KiB")


def build(folder):
    """Everything in the open file, ready to export: (armature, body, staff)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    staff = build_staff(folder)
    arm, donor = load_donor(folder)
    moved = fit_skeleton(arm)
    body = load_body(folder)
    skin(arm, body, donor, moved)
    bpy.data.objects.remove(donor)
    for track in list(arm.animation_data.nla_tracks):
        arm.animation_data.nla_tracks.remove(track)
    arm.animation_data.action = None
    grip_pose = hold_staff(arm, staff)
    make_clips(arm, body, staff, grip_pose)
    return arm, body, staff


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    folder = argv[0]
    out = argv[1] if len(argv) > 1 else folder
    os.makedirs(out, exist_ok=True)
    arm, body, staff = build(folder)

    # The staff alone, upright, its foot on the ground.
    alone = bpy.data.objects.new("MagiSynesisStaff", staff.data)
    alone.location.z = GRIP_FROM_FOOT
    bpy.context.scene.collection.objects.link(alone)
    show(arm, bpy.data.actions[IDLE], 0.0)
    export(os.path.join(out, OUT_WEAPON), [alone])
    bpy.data.objects.remove(alone)

    export(os.path.join(out, OUT_NAME + ".glb"), [arm, body, staff])
    bpy.data.orphans_purge(do_recursive=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(out, OUT_NAME + ".blend")), compress=True)
    log("body", triangle_count(body.data), "+ staff", triangle_count(staff.data), "triangles,", len(arm.data.bones),
        "bones, clips", sorted(a.name for a in bpy.data.actions))


if __name__ == "__main__":
    main()
