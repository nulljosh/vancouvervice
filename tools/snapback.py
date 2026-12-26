# Builds Ben's snapback in headless Blender and writes godot/assets/snapback.glb.
#   ~/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/snapback.py -- godot/assets/snapback.glb
# Units are metres. Origin is the centre of the band (where the cap meets the head); the brim points
# forward (-Y in Blender, +Z in glTF and Godot). Six panels with sunken seams, an eyelet on each, a top
# button, a flat brim with a dark underside, and the half-moon opening with its piping and snap strap.
# Materials: "Cloth" (player.gd tints it), "Under", "Strap", "Eyelet".
import bpy, bmesh, math, os, sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "snapback.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, rgb, rough=0.95):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1.0); b.inputs["Roughness"].default_value = rough
    return m

def srgb(h):
    c = [int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)

CLOTH = mat("Cloth", srgb("#005a9c")); UNDER = mat("Under", srgb("#2c3434")); STRAP = mat("Strap", srgb("#121314"), 0.5)
EYE = mat("Eyelet", srgb("#2a3f52"))

RX, RY = 0.112, 0.128         # half width, half depth of the band
H_FRONT, H_BACK = 0.135, 0.12  # crown height at the front and back: deep enough to hold a full head of hair
BOXY = 0.6                    # 1 = a round dome (hair pokes through it), lower = steep sides like a real snapback
SEG, RINGS = 96, 24
ARCH_W, ARCH_H = 0.037, 0.05   # the half-moon opening above the strap: half width, height

def crown_point(az, el):
    # az: 0 = front (-Y), el: 0 = band .. pi/2 = top
    r = math.cos(el) ** BOXY
    x = math.sin(az) * r * RX
    y = -math.cos(az) * r * RY
    front = (1.0 - math.cos(az)) * 0.5          # 0 front .. 1 back
    h = H_FRONT + (H_BACK - H_FRONT) * front
    h += ((H_FRONT + H_BACK) * 0.5 - h) * math.sin(el) ** 4   # every panel meets the button at one height
    z = math.sin(el) * h
    return Vector((x, y, z))

def seam(az):
    k = round(az / (math.pi / 3.0)); return abs(az - k * math.pi / 3.0)

bm = bmesh.new(); grid = []
for r in range(RINGS + 1):
    el = (r / RINGS) * (math.pi / 2.0) * 0.985
    row = []
    for s in range(SEG):
        az = s / SEG * math.tau
        p = crown_point(az, el)
        if seam(az) < 0.01 and r > 0: p *= 0.988        # sunken seam lines
        row.append(bm.verts.new(p))
    grid.append(row)
top = bm.verts.new(Vector((0, 0, (H_FRONT + H_BACK) * 0.5)))
for r in range(RINGS):
    for s in range(SEG):
        a, b = grid[r][s], grid[r][(s + 1) % SEG]
        c, d = grid[r + 1][(s + 1) % SEG], grid[r + 1][s]
        bm.faces.new((a, b, c, d))
for s in range(SEG):
    bm.faces.new((grid[RINGS][s], grid[RINGS][(s + 1) % SEG], top))
me = bpy.data.meshes.new("Crown"); bm.to_mesh(me); bm.free()
crown = bpy.data.objects.new("Crown", me); bpy.context.collection.objects.link(crown)
crown.data.materials.append(CLOTH); crown.data.materials.append(UNDER)
sol = crown.modifiers.new("thick", "SOLIDIFY"); sol.thickness = 0.0035; sol.offset = -1.0; sol.material_offset = 1
# The half-moon opening at the back, cut clean through the solid cap.
bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=1.0, depth=0.12, location=(0, RY, 0.0), rotation=(math.pi / 2, 0, 0))
cutter = bpy.context.active_object; cutter.scale = (ARCH_W, ARCH_H, 1.0); cutter.data.materials.append(CLOTH)
cut = crown.modifiers.new("arch", "BOOLEAN"); cut.operation = "DIFFERENCE"; cut.object = cutter; cut.solver = "EXACT"
bpy.context.view_layer.objects.active = crown
for md in ("thick", "arch"): bpy.ops.object.modifier_apply(modifier=md)
bpy.data.objects.remove(cutter)
crown_bvh = BVHTree.FromObject(crown, bpy.context.evaluated_depsgraph_get())
def tube(name, pts, r, material):   # a round cord through pts (piping round the opening)
    cu = bpy.data.curves.new(name, "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = 2
    sp = cu.splines.new("POLY"); sp.points.add(len(pts) - 1)
    for q, v in zip(sp.points, pts): q.co = (*v, 1.0)
    o = bpy.data.objects.new(name, cu); bpy.context.collection.objects.link(o); cu.materials.append(material)
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.convert(target="MESH"); return o
edge = []
for i in range(41):
    t = math.pi * i / 40; x, z = math.cos(t) * (ARCH_W + 0.0012), max(math.sin(t) * (ARCH_H + 0.0012), 0.001)
    hit = crown_bvh.ray_cast(Vector((x, 0.4, z)), Vector((0, -1, 0)))[0]
    if hit: edge.append(hit)
tube("Piping", edge, 0.0016, CLOTH)

# Brim: a flat D in front of the band, deepest at the centre, with a gentle camber at the sides.
bm = bmesh.new(); inner, outer = [], []
N = 28
for i in range(N + 1):
    t = -1.0 + 2.0 * i / N
    az = t * math.radians(74)
    b = Vector((math.sin(az) * RX, -math.cos(az) * RY, 0.0))
    nrm = Vector((math.sin(az) * RY, -math.cos(az) * RX, 0.0)).normalized()
    depth = 0.074 * (math.cos(az) ** 1.3)
    o = b + nrm * depth
    camber = -0.008 * (abs(t) ** 2)
    b.z += 0.002; o.z += camber
    inner.append(bm.verts.new(b - nrm * 0.012)); outer.append(bm.verts.new(o))
for i in range(N):
    bm.faces.new((inner[i], outer[i], outer[i + 1], inner[i + 1]))   # normal up: cloth on top, Under on the shell below
me = bpy.data.meshes.new("Brim"); bm.to_mesh(me); bm.free()
brim = bpy.data.objects.new("Brim", me); bpy.context.collection.objects.link(brim)
brim.data.materials.append(CLOTH); brim.data.materials.append(UNDER)
sol = brim.modifiers.new("thick", "SOLIDIFY"); sol.thickness = 0.006; sol.offset = -1.0; sol.material_offset = 1
brim.rotation_euler[0] = math.radians(-4)   # a touch of downward tip

def add(obj_name, prim, material, loc, rot=(0, 0, 0), **kw):
    prim(location=loc, rotation=rot, **kw)
    o = bpy.context.active_object; o.name = obj_name; o.data.materials.append(material); return o

add("Button", bpy.ops.mesh.primitive_uv_sphere_add, CLOTH, (0, 0, (H_FRONT + H_BACK) * 0.5 + 0.001), radius=0.012, segments=16, ring_count=8)
bpy.context.active_object.scale = (1, 1, 0.55)
for k in range(6):  # one eyelet per panel, high on the crown
    az = (k + 0.5) * math.pi / 3.0
    p = crown_point(az, math.radians(52)); n = p.normalized()
    e = add("Eyelet%d" % k, bpy.ops.mesh.primitive_cylinder_add, EYE, tuple(p + n * 0.0005), radius=0.0045, depth=0.0015, vertices=12)
    e.rotation_euler = n.to_track_quat("Z", "Y").to_euler()
# snap strap across the arch: a band that follows the head, two rows of studs
def band(az, z, out_): r = 1.0 + out_ / RY; return Vector((math.sin(az) * RX * r, -math.cos(az) * RY * r, z))
bm = bmesh.new(); W_ = math.radians(24); K = 24; rows = []
for i in range(K + 1):
    az = math.pi - W_ + 2 * W_ * i / K
    rows.append([bm.verts.new(band(az, z, o)) for z, o in ((0.001, 0.0008), (0.001, 0.0032), (0.017, 0.0032), (0.017, 0.0008))])
for i in range(K):
    for j in range(4): bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][(j + 1) % 4], rows[i][(j + 1) % 4]))
bm.faces.new(rows[0]); bm.faces.new(rows[-1][::-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
me = bpy.data.meshes.new("Strap"); bm.to_mesh(me); bm.free(); me.materials.append(STRAP)
bpy.context.collection.objects.link(bpy.data.objects.new("Strap", me))
for i in range(7):
    az = math.pi + math.radians(-15 + 5 * i); p = band(az, 0.009, 0.0036); n = Vector((p.x, p.y, 0)).normalized()
    e = add("Stud%d" % i, bpy.ops.mesh.primitive_cylinder_add, STRAP, tuple(p), radius=0.0026, depth=0.0022, vertices=12)
    e.rotation_euler = n.to_track_quat("Z", "Y").to_euler()

# Logo: a white "604", the area code, in our own Seawall face, stitched on the front panels. (It was the real Dodgers "LA"
# until 6.0. A game for sale can't wear a team's logo.)
# Each figure is filled, triangulated, subdivided so it can bend, then every vertex is shot onto the crown and
# lifted 1.5 mm off the cloth.
LOGO = mat("Logo", srgb("#f2f4f6"), 0.8)
bvh = BVHTree.FromObject(crown, bpy.context.evaluated_depsgraph_get())
font_file = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "brand", "Seawall.ttf")
for i, (ch, dx, dz, lift) in enumerate([("6", -0.0215, 0.0, 0.0015), ("0", 0.0, 0.0, 0.0015), ("4", 0.0215, 0.0, 0.0015)]):
    cu = bpy.data.curves.new("V%d" % i, "FONT"); cu.body = ch; cu.size = 0.036; cu.align_x = "CENTER"; cu.align_y = "CENTER"
    cu.font = bpy.data.fonts.load(font_file)
    ob = bpy.data.objects.new("Logo%d" % i, cu); bpy.context.collection.objects.link(ob)
    ob.location = (dx, -0.4, 0.05 + dz); ob.rotation_euler = (math.pi / 2, 0, 0)
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.convert(target="MESH"); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True)
    for v in bm.verts:
        hit, nrm, _, _ = bvh.ray_cast(Vector((v.co.x, -0.4, v.co.z)), Vector((0, 1, 0)))
        if hit: v.co = hit + (nrm if nrm.y < 0 else -nrm).normalized() * lift   # outward is toward the front (-Y)
    bm.to_mesh(ob.data); bm.free()
    ob.data.materials.clear(); ob.data.materials.append(LOGO)
    ob.select_set(False)

for o in bpy.context.scene.objects:
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    if o.type == "MESH":
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    o.select_set(False)
bpy.ops.object.select_all(action="SELECT")
bpy.context.view_layer.objects.active = crown
bpy.ops.object.convert(target="MESH")   # bake the solidify modifiers
bpy.ops.object.join()
crown.name = "Snapback"
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
print("snapback written", out, len(crown.data.polygons), "faces")
