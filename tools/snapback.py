# Builds Ben's snapback in headless Blender and writes godot/assets/snapback.glb.
#   ~/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/snapback.py -- godot/assets/snapback.glb
# Units are metres. Origin is the centre of the band (where the cap meets the head); the brim points
# forward (-Y in Blender, +Z in glTF and Godot). Six panels with sunken seams, an eyelet on each, a top
# button, a flat brim with a dark underside, and the back arch with its snap strap.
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
H_FRONT, H_BACK = 0.1, 0.078  # crown height at the front and back
SEG, RINGS = 72, 18

def crown_point(az, el):
    # az: 0 = front (-Y), el: 0 = band .. pi/2 = top
    x = math.sin(az) * math.cos(el) * RX
    y = -math.cos(az) * math.cos(el) * RY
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
        az = (s + 0.5) / SEG * math.tau
        # back arch opening: the bottom of the back panels, about 7 cm wide and 4.5 cm tall
        if math.cos(az) < -0.93 and r < 7: continue
        bm.faces.new((a, b, c, d))
for s in range(SEG):
    bm.faces.new((grid[RINGS][s], grid[RINGS][(s + 1) % SEG], top))
me = bpy.data.meshes.new("Crown"); bm.to_mesh(me); bm.free()
crown = bpy.data.objects.new("Crown", me); bpy.context.collection.objects.link(crown)
crown.data.materials.append(CLOTH); crown.data.materials.append(UNDER)
sol = crown.modifiers.new("thick", "SOLIDIFY"); sol.thickness = 0.0035; sol.offset = -1.0; sol.material_offset = 1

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
# snap strap across the arch, with two rows of studs
sy = RY * 0.965
add("Strap", bpy.ops.mesh.primitive_cube_add, STRAP, (0, sy, 0.009), size=1)
bpy.context.active_object.scale = (0.085, 0.004, 0.016)
for i in range(5):
    add("Stud%d" % i, bpy.ops.mesh.primitive_cylinder_add, STRAP, (-0.028 + i * 0.014, sy + 0.003, 0.009), (math.pi / 2, 0, 0), radius=0.0032, depth=0.003, vertices=10)

# Logo: an interlocked white "LA", Dodgers-cap style (Joshua asked for the real cap), stitched on the front panels.
# Each letter is filled, triangulated, subdivided so it can bend, then every vertex is shot onto the crown and
# lifted 1.5 mm off the cloth.
LOGO = mat("Logo", srgb("#f2f4f6"), 0.8)
bvh = BVHTree.FromObject(crown, bpy.context.evaluated_depsgraph_get())
font_file = "/System/Library/Fonts/Supplemental/Georgia Bold.ttf"
for i, (ch, dx, dz, lift) in enumerate([("L", -0.008, -0.003, 0.0015), ("A", 0.0045, 0.004, 0.0019)]):
    cu = bpy.data.curves.new("V%d" % i, "FONT"); cu.body = ch; cu.size = 0.052; cu.align_x = "CENTER"; cu.align_y = "CENTER"
    if os.path.exists(font_file): cu.font = bpy.data.fonts.load(font_file)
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
