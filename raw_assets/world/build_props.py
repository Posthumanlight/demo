"""Builds the small props of the adventure map (docs/art/strategic-map-graphics.md).

    blender --background --factory-startup --python raw_assets/world/build_props.py -- godot_files/assets/world/props

Every prop is one mesh: 1 unit high, standing on the ground around the origin, flat-shaded, coloured by its vertices (dark
at the foot, light on top) and without textures or materials, so that all of them share one material in the game. Fixed
seeds: the same models every time. Blender's Z is up here; the export turns it into Godot's Y.
"""
import math, os, random, sys
import bpy, bmesh
from mathutils import Matrix, Vector


def srgb(hexa):
    return [int(hexa[i:i + 2], 16) / 255 for i in (0, 2, 4)]


class Prop:
    """Collects parts, then paints the whole by height and writes it."""

    def __init__(self, name, seed):
        self.name, self.mesh, self.random = name, bmesh.new(), random.Random(seed)
        self.tints = {}  # face -> (dark, light, lowest and highest point of its part)

    def _own(self, faces, dark, light):
        faces = list(faces); heights = [v.co.z for face in faces for v in face.verts]
        for face in faces:
            self.tints[face] = (srgb(dark), srgb(light), min(heights), max(heights))

    def cone(self, rim, foot, top, sides, dark, light, zigzag=0.0, at=(0, 0), lean=(0, 0)):
        """An open cone: a rim of points at height `foot`, one point at `top`. Zigzag shortens every other rim point."""
        r = self.random; turn = r.uniform(0, math.tau)
        ring = []
        for i in range(sides):
            a = turn + i * math.tau / sides
            reach = rim * (1 - zigzag * (i % 2)) * r.uniform(0.92, 1.08)
            ring.append(self.mesh.verts.new((at[0] + math.cos(a) * reach, at[1] + math.sin(a) * reach,
                                             foot + zigzag * 0.25 * rim * (i % 2))))
        tip = self.mesh.verts.new((at[0] + lean[0], at[1] + lean[1], top))
        self._own([self.mesh.faces.new((ring[i], ring[(i + 1) % sides], tip)) for i in range(sides)], dark, light)

    def lathe(self, rings, sides, dark, light, jitter=0.0, at=(0, 0), cap=True, lean=(0, 0)):
        """Rings of (radius, height) joined into a solid without a floor."""
        r = self.random; turn = r.uniform(0, math.tau); loops = []
        for radius, height in rings:
            loops.append([self.mesh.verts.new((
                at[0] + lean[0] * height + math.cos(turn + i * math.tau / sides) * radius * r.uniform(1 - jitter, 1 + jitter),
                at[1] + lean[1] * height + math.sin(turn + i * math.tau / sides) * radius * r.uniform(1 - jitter, 1 + jitter),
                height)) for i in range(sides)])
        faces = [self.mesh.faces.new((a[i], a[(i + 1) % sides], b[(i + 1) % sides], b[i]))
                 for a, b in zip(loops, loops[1:]) for i in range(sides)]
        if cap:
            faces.append(self.mesh.faces.new(loops[-1]))
        self._own(faces, dark, light)

    def blob(self, centre, size, dark, light, jitter=0.12, detail=1):
        """A lumpy ball."""
        made = bmesh.ops.create_icosphere(self.mesh, subdivisions=detail, radius=1.0)['verts']
        turn = Matrix.Rotation(self.random.uniform(0, math.tau), 3, 'Z')
        for v in made:
            k = self.random.uniform(1 - jitter, 1 + jitter); p = turn @ v.co
            v.co = Vector((centre[0] + p.x * size[0] * k, centre[1] + p.y * size[1] * k, centre[2] + p.z * size[2] * k))
        self._own({f for v in made for f in v.link_faces}, dark, light)

    def box(self, low, high, dark, light, jitter=0.0):
        r = self.random; v = []
        for z in (low[2], high[2]):
            for x, y in ((low[0], low[1]), (high[0], low[1]), (high[0], high[1]), (low[0], high[1])):
                v.append(self.mesh.verts.new((x + r.uniform(-jitter, jitter), y + r.uniform(-jitter, jitter),
                                              z if z == 0 else z + r.uniform(-jitter, jitter))))
        sides = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)]
        self._own([self.mesh.faces.new([v[i] for i in s]) for s in sides], dark, light)

    def save(self, folder):
        self.mesh.verts.ensure_lookup_table()
        low = min(v.co.z for v in self.mesh.verts); high = max(v.co.z for v in self.mesh.verts)
        # Light from below to above, half over the whole prop and half over each part, so that parts stand out.
        light_at = {}
        for face, (dark, light, foot, top) in self.tints.items():
            for v in face.verts:
                light_at[face, v] = 0.5 * (v.co.z - low) / (high - low) + 0.5 * (v.co.z - foot) / max(top - foot, 1e-6)
        middle = [(min(v.co[i] for v in self.mesh.verts) + max(v.co[i] for v in self.mesh.verts)) / 2 for i in (0, 1)]
        for v in self.mesh.verts:
            v.co = Vector((v.co.x - middle[0], v.co.y - middle[1], (max(v.co.z, 0) - max(low, 0)) / (high - max(low, 0))))
        paint = self.mesh.loops.layers.color.new('Color')
        for face in list(self.mesh.faces):
            dark, light = self.tints[face][:2]; shade = self.random.uniform(0.93, 1.07); face.smooth = False
            for loop in face.loops:
                h = light_at[face, loop.vert]
                loop[paint] = [min(1, (d + (l - d) * h) * shade) for d, l in zip(dark, light)] + [1]
        bmesh.ops.triangulate(self.mesh, faces=self.mesh.faces[:])
        data = bpy.data.meshes.new(self.name); self.mesh.to_mesh(data); self.mesh.free()
        thing = bpy.data.objects.new(self.name, data); bpy.context.scene.collection.objects.link(thing)
        bpy.ops.object.select_all(action='DESELECT'); thing.select_set(True); bpy.context.view_layer.objects.active = thing
        bpy.ops.export_scene.gltf(filepath=os.path.join(folder, self.name + '.glb'), export_format='GLB',
                                  use_selection=True, export_materials='NONE', export_vertex_color='ACTIVE',
                                  export_texcoords=False, export_animations=False)
        print('prop %-12s %d triangles' % (self.name, len(data.polygons)))


def conifer():
    p = Prop('conifer', 1)
    for rim, foot, top in ((0.34, 0.06, 0.62), (0.27, 0.32, 0.82), (0.18, 0.58, 1.0)):
        p.cone(rim, foot, top, 8, '28503a', '7fb062', zigzag=0.28)
    return p

def broadleaf():
    p = Prop('broadleaf', 2)
    p.lathe([(0.07, 0.0), (0.05, 0.45)], 4, '4a3524', '6b4e33', cap=False)
    p.blob((0.02, 0.0, 0.64), (0.40, 0.38, 0.34), '335a26', '9cc458')
    p.blob((-0.20, 0.12, 0.50), (0.24, 0.24, 0.20), '335a26', '8fb850')
    return p

def bush():
    p = Prop('bush', 3)
    p.blob((0.0, 0.0, 0.42), (0.62, 0.56, 0.56), '38632b', '9cc25e')
    p.blob((0.42, 0.22, 0.26), (0.38, 0.36, 0.36), '38632b', '8cb452')
    return p

def rock():
    p = Prop('rock', 5)
    p.lathe([(0.72, 0.0), (0.66, 0.42), (0.34, 0.92)], 6, '6b655f', 'bdb5a8', jitter=0.2, lean=(0.12, 0.05))
    p.lathe([(0.34, 0.0), (0.22, 0.34)], 5, '6b655f', 'bdb5a8', jitter=0.2, at=(0.62, 0.35))
    return p

def reeds():
    p = Prop('reeds', 6)
    for i in range(9):
        a = i * 2.4; reach = 0.12 + 0.34 * (i / 9) ** 0.7; at = (math.cos(a) * reach, math.sin(a) * reach)
        p.cone(0.055, 0.0, 1.0 - 0.055 * i, 3, '3f4c25', 'b7b266', at=at, lean=(at[0] * 0.5, at[1] * 0.5))
    return p

def ruin_wall():
    p = Prop('ruin_wall', 7); stone = ('6d675b', 'cdc5b1')
    x = -0.62
    for width, height in ((0.30, 1.0), (0.26, 0.78), (0.30, 0.52), (0.26, 0.24)):
        p.box((x, -0.14, 0), (x + width, 0.14, height), *stone, jitter=0.025); x += width + 0.012
    p.box((0.05, 0.22, 0), (0.30, 0.44, 0.16), *stone, jitter=0.04)
    return p

def ruin_column():
    p = Prop('ruin_column', 8); stone = ('756f62', 'd6cebb')
    p.box((-0.21, -0.21, 0), (0.21, 0.21, 0.10), *stone, jitter=0.01)
    p.lathe([(0.155, 0.08), (0.13, 0.55), (0.125, 0.93)], 7, *stone, jitter=0.03)
    p.cone(0.12, 0.90, 1.0, 5, *stone, lean=(0.06, 0.02))
    return p


if __name__ == '__main__':
    out = os.path.abspath(sys.argv[-1]); os.makedirs(out, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for make in (conifer, broadleaf, bush, rock, reeds, ruin_wall, ruin_column):
        make().save(out)
