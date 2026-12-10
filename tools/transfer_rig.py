# Blender -b --factory-startup --python tools/transfer_rig.py -- donor.glb mesh.glb out.glb [turn]
# `turn` spins the mesh 180 degrees first, for a body that faces away (Rodin A-pose bodies already face like Meshy's). Check a shot after.
# Rigs a bare A-pose character mesh (Rodin, Tripo...) for free with a walker's Meshy skeleton: the mesh is turned to face
# the same way, scaled to the donor's height and stood on the ground, then takes the donor body's skin weights from the
# nearest point on its surface. Same 24 bones, so Joshua's walk and run clips play on it like on ped_m.
import bpy, sys, math
from mathutils import Vector, Matrix
args = sys.argv[sys.argv.index('--') + 1:]; donor_p, mesh_p, out_p = args[:3]; turn = 'turn' in args[3:]
bpy.ops.wm.read_factory_settings(use_empty=True)

def probe(o):
    vs = [o.matrix_world @ v.co for v in o.data.vertices]
    zmin = min(v.z for v in vs); H = max(v.z for v in vs) - zmin
    cy = sum(v.y for v in vs) / len(vs); cx = sum(v.x for v in vs) / len(vs)
    return {"zmin": zmin, "H": H, "cx": cx, "cy": cy}

bpy.ops.import_scene.gltf(filepath=donor_p)
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
for o in [o for o in bpy.data.objects if o.type == 'MESH' and o.name.startswith('Ico')]: bpy.data.objects.remove(o)
body = next(o for o in bpy.data.objects if o.type == 'MESH')
d = probe(body)

before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=mesh_p)
new = [o for o in bpy.data.objects if o not in before and o.type == 'MESH']
assert len(new) == 1, [o.name for o in new]
m = new[0]; mw = m.matrix_world.copy(); m.parent = None; m.matrix_world = mw
bpy.ops.object.select_all(action='DESELECT'); m.select_set(True); bpy.context.view_layer.objects.active = m
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
p = probe(m)
if turn: m.data.transform(Matrix.Rotation(math.pi, 4, 'Z')); p = probe(m)
k = d["H"] / p["H"]
m.data.transform(Matrix.Translation((d["cx"], d["cy"], 0)) @ Matrix.Scale(k, 4) @ Matrix.Translation((-p["cx"], -p["cy"], -p["zmin"])))
m.data.update()

# Rodin's "Shaded" material puts the baked colour in Emission: move it to Base Color so it takes light like the other walkers
for mat in m.data.materials:
    if not (mat and mat.use_nodes): continue
    nt = mat.node_tree; bsdf = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None)
    if bsdf is None: continue
    em = bsdf.inputs['Emission Color']
    for l in list(em.links):
        nt.links.new(l.from_socket, bsdf.inputs['Base Color']); nt.links.remove(l)
    em.default_value = (0, 0, 0, 1); bsdf.inputs['Emission Strength'].default_value = 0.0
    bsdf.inputs['Metallic'].default_value = 0.0; bsdf.inputs['Roughness'].default_value = 0.85

# skin weights from the donor's body, nearest surface point, interpolated
for g in body.vertex_groups: m.vertex_groups.new(name=g.name)
dt = m.modifiers.new("weights", 'DATA_TRANSFER'); dt.object = body
dt.use_vert_data = True; dt.data_types_verts = {'VGROUP_WEIGHTS'}; dt.vert_mapping = 'POLYINTERP_NEAREST'
dt.layers_vgroup_select_src = 'ALL'; dt.layers_vgroup_select_dst = 'NAME'
bpy.ops.object.modifier_apply(modifier=dt.name)

# onto the donor's armature, same world placement
wm = m.matrix_world.copy(); m.parent = arm; m.matrix_parent_inverse = arm.matrix_world.inverted(); m.matrix_world = wm
am = m.modifiers.new("Armature", 'ARMATURE'); am.object = arm
m.name = body.name
bpy.data.objects.remove(body)

# proof the skin follows the bones: bend the left knee and the left shin must move, the head must not
dg = bpy.context.evaluated_depsgraph_get()
def pts(): return [m.matrix_world @ v.co for v in m.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh().vertices]
a0 = pts()
pb = arm.pose.bones["LeftLeg"]; pb.rotation_mode = 'XYZ'; pb.rotation_euler = (1.2, 0, 0); bpy.context.view_layer.update()
a1 = pts(); pb.rotation_euler = (0, 0, 0); bpy.context.view_layer.update()
H = d["H"]; moved = [(a1[i] - a0[i]).length for i in range(len(a0))]
low = [moved[i] for i in range(len(a0)) if a0[i].z < d["zmin"] + 0.25 * H]; top = [moved[i] for i in range(len(a0)) if a0[i].z > d["zmin"] + 0.85 * H]
print("RIG", "scale %.3f" % k, "verts", len(a0), "shins moved max %.2f m" % max(low), "head moved max %.3f m" % max(top))
assert max(low) > 0.1 and max(top) < 0.01, "skin weights did not land"
for pb in arm.pose.bones: pb.custom_shape = None  # the importer's bone gizmo would export as a stray sphere mesh
for o in [o for o in bpy.data.objects if o.type == 'MESH' and o.name.startswith('Ico')]: bpy.data.objects.remove(o)
bpy.ops.export_scene.gltf(filepath=out_p, export_format='GLB', export_animations=True, export_skins=True, export_image_format='JPEG', export_jpeg_quality=88)
print("wrote", out_p)
