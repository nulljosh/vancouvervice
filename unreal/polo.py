"""Build a black short-sleeve polo that fits Joshua's MetaHuman body and skins to the same armature.
Headless: /Applications/Blender.app/Contents/MacOS/Blender -b --python unreal/polo.py
Reads unreal/assets/joshua_body.fbx, writes unreal/assets/polo.fbx plus front/side/posed
verification renders. Everything below is in the body's own local space (cm), same as the
source FBX bone rest positions -- object world matrices carry the cm->m scale, so mesh
vertex coords and armature bone head_local/tail_local numbers are directly comparable.
Add `-- hoodie` to the command for the grey hoodie instead (long sleeves, hood down, Gastown Polo
logo on the chest). It writes hoodie.fbx and hoodie_*.png, cut and skinned the same way.
"""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Vector, kdtree
from mathutils.bvhtree import BVHTree

HOODIE = "--" in sys.argv and "hoodie" in sys.argv[sys.argv.index("--") + 1:]
GARMENT = "hoodie" if HOODIE else "polo"
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BODY_FBX = os.path.join(REPO, "unreal/assets/joshua_body_v4.fbx")
LOGO_PNG = os.path.join(REPO, "unreal/assets/gastown_polo.png")  # from unreal/logo_png.mjs
POLO_FBX = os.path.join(REPO, f"unreal/assets/{GARMENT}.fbx")
OUT_FRONT = os.path.join(REPO, f"unreal/assets/{GARMENT}_front.png")
OUT_SIDE = os.path.join(REPO, f"unreal/assets/{GARMENT}_side.png")
OUT_POSED_45 = os.path.join(REPO, f"unreal/assets/{GARMENT}_posed_45.png")
OUT_POSED_90 = os.path.join(REPO, f"unreal/assets/{GARMENT}_posed_90.png")
OUT_POSED_R45 = os.path.join(REPO, f"unreal/assets/{GARMENT}_posed_r45.png")
OUT_TWIST = os.path.join(REPO, f"unreal/assets/{GARMENT}_twist.png")

# ---- tunables (cm, body local space) --------------------------------------------------
HEM_Z = 94.0                 # tucks into the jeans waistband (100) on the 6 ft body
NECK_CUT_Z = 137.5           # torso mesh stops here, collar geometry added above
TORSO_RADIUS = 27.0          # max horizontal dist from spine axis kept as "torso"
SLEEVE_T_MAX = 0.55          # fraction of shoulder->elbow kept as sleeve (short sleeve)
SLEEVE_RADIUS = 13.0         # max dist from upperarm bone axis kept as "sleeve"
ARM_RADIUS = 9.0             # past the cuff, this close to the arm axis is bare arm, never "torso"
CLOTH_OFFSET = 2.0           # cm; 4.5 ballooned the chest into a bust
FRONT_SIGN = -1.0            # -Y is front (checked against renders below)
if HOODIE:
    SLEEVE_T_MAX = 0.92      # fraction of elbow->wrist: a long sleeve
    CLOTH_OFFSET = 3.5       # looser than the polo, and outside the jeans (3.0)
LOGO_SIZE = 8.0              # chest logo, square

# ---------------------------------------------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=BODY_FBX)

arm = bpy.data.objects["root"]
# cuts follow the rig, so a rebuilt body keeps the fit (the 2026-10-01 scoop neck was a cut tuned for the old body)
_B = arm.data.bones
NECK_CUT_Z = _B["neck_01"].head_local.z - 2.0
HEM_Z = _B["pelvis"].head_local.z + (-2.0 if HOODIE else 4.0)  # the hoodie hangs over the waistband
body = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.endswith("_LOD1"))  # export names vary

# "SKM_Joshua_BodyMesh" is a wrapper empty carrying the cm->m (0.01) scale; "root" (the
# armature) is parented to it. Bake that scale onto the armature itself and drop the
# wrapper, so the exported hierarchy is a clean armature+mesh with no parent empty.
wrapper = bpy.data.objects.get("SKM_Joshua_BodyMesh")
if wrapper:
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")

# drop the other LODs and empties, keep the scene clean for render + export
for name in ["SKM_Joshua_BodyMesh_LOD0", "SKM_Joshua_BodyMesh_LOD2", "SKM_Joshua_BodyMesh_LOD3",
             "SKM_Joshua_BodyMesh", "SKM_Joshua_BodyMesh_LodGroup"]:
    o = bpy.data.objects.get(name)
    if o:
        bpy.data.objects.remove(o, do_unlink=True)

bones = arm.data.bones
def bpos(name, which="head"):
    b = bones[name]
    return (b.head_local if which == "head" else b.tail_local).copy()

spine_axis_xy = Vector((0.0, -2.5))  # rough spine center in XY across torso height

shoulder_l, elbow_l = bpos("upperarm_l", "head"), bpos("lowerarm_l", "head")
shoulder_r, elbow_r = bpos("upperarm_r", "head"), bpos("lowerarm_r", "head")
# arm segments the sleeves cover, and the segment on each side that the cuff cuts across
SLEEVES = CUFFS = [(shoulder_l, elbow_l), (shoulder_r, elbow_r)]
if HOODIE:
    CUFFS = [(elbow_l, bpos("hand_l")), (elbow_r, bpos("hand_r"))]
    SLEEVES = SLEEVES + CUFFS

def sleeve_test(co, shoulder, elbow):
    axis = elbow - shoulder
    L = axis.length
    t = (co - shoulder).dot(axis) / (L * L)
    if t < -0.25 or t > SLEEVE_T_MAX:
        return False
    closest = shoulder + axis * max(0.0, min(1.0, t))
    return (co - closest).length <= SLEEVE_RADIUS

def torso_test(co):
    if co.z < HEM_Z or co.z > NECK_CUT_Z:
        return False
    r = (Vector((co.x, co.y)) - spine_axis_xy).length
    return r <= TORSO_RADIUS

def past_cuff(co, shoulder, elbow):
    """Arm below the sleeve. The torso cylinder reaches it, which hung a ragged flap off the inner sleeve."""
    axis = elbow - shoulder
    t = (co - shoulder).dot(axis) / axis.length_squared
    return t > SLEEVE_T_MAX and (co - (shoulder + axis * t)).length <= ARM_RADIUS

def keep_test(co):
    if any(past_cuff(co, a, b) for a, b in CUFFS):
        return False
    return torso_test(co) or any(sleeve_test(co, a, b) for a, b in SLEEVES)

# ---- duplicate body -> Polo shell, keep only the torso/sleeve region ------------------
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.duplicate()
polo = bpy.context.active_object
polo.name = GARMENT.capitalize()
polo.data.name = GARMENT.capitalize()
polo.data.materials.clear()  # before the mesh edit: clearing later would reset the logo's material index

bm = bmesh.new()
bm.from_mesh(polo.data)
bm.verts.ensure_lookup_table()
to_delete = [v for v in bm.verts if not keep_test(v.co)]
bmesh.ops.delete(bm, geom=to_delete, context="VERTS")
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
bm.normal_update()

# ---- offset outward along vertex normal for cloth thickness ---------------------------
for v in bm.verts:
    v.co += v.normal * CLOTH_OFFSET

# ---- collect boundary loops (hem / neck / sleeve_l / sleeve_r) before adding collar ----
boundary_edges = [e for e in bm.edges if e.is_boundary]
visited = set()
loops = []
for e in boundary_edges:
    if e in visited:
        continue
    group = set()
    stack = [e]
    while stack:
        cur = stack.pop()
        if cur in group:
            continue
        group.add(cur)
        for v in cur.verts:
            for e2 in v.link_edges:
                if e2.is_boundary and e2 not in group:
                    stack.append(e2)
    visited |= group
    loops.append(group)

def loop_centroid(edges):
    vs = set()
    for e in edges:
        vs.update(e.verts)
    c = Vector((0, 0, 0))
    for v in vs:
        c += v.co
    return c / len(vs), vs

# straight hem: the lowest boundary loop is the hem (neck and sleeves sit far above it).
# Pull every hem vertex to one level so the bottom edge reads as a cut, not a wobble.
hem_edges = min(loops, key=lambda g: loop_centroid(g)[0].z)
for v in loop_centroid(hem_edges)[1]:
    v.co.z = HEM_Z

# straight cuffs, same idea: slide each sleeve's edge along the arm onto one plane across it
for shoulder, elbow in CUFFS:
    axis = elbow - shoulder
    cuff = shoulder + axis * SLEEVE_T_MAX
    cuff_edges = min(loops, key=lambda g: (loop_centroid(g)[0] - cuff).length)
    for v in loop_centroid(cuff_edges)[1]:
        v.co -= axis * ((v.co - cuff).dot(axis) / axis.length_squared)

neck_loop_edges = None
best_z = -1e9
for grp in loops:
    c, vs = loop_centroid(grp)
    if c.z > best_z:
        best_z = c.z
        neck_loop_edges = grp

vs0 = set()
for e in neck_loop_edges:
    vs0.update(e.verts)
center = sum((v.co for v in vs0), Vector((0, 0, 0))) / len(vs0)

def radial_out(co):
    out = Vector((co.x - center.x, co.y - center.y, 0.0))
    if out.length > 1e-6:
        out.normalize()
    return out

def extrude_ring(edges, offset_fn):
    """Extrude a boundary edge loop into a connected face strip, offset the new rim."""
    ext = bmesh.ops.extrude_edge_only(bm, edges=list(edges))
    geom = ext["geom"]
    new_verts = [g for g in geom if isinstance(g, bmesh.types.BMVert)]
    new_edges = [g for g in geom if isinstance(g, bmesh.types.BMEdge)]
    nv_set = set(new_verts)
    far_edges = [e for e in new_edges if e.verts[0] in nv_set and e.verts[1] in nv_set]
    for v in new_verts:
        v.co = offset_fn(v.co)
    return new_verts, far_edges

# ---- build a folded polo collar on the neck loop: a short stand, then a flap that
# folds outward and slightly down, like a real polo collar -----------------------------
# a single ring keeps the collar band manifold and well-weighted; a second folded-out
# ring pinched at the shoulder corners (where the neck loop is sharply non-circular) and
# that pinch tore open under a pose, so the collar stays a simple raised stand.
if not HOODIE:
    extrude_ring(neck_loop_edges, lambda co: co + Vector((0, 0, 1.0)) + radial_out(co) * 0.5)

# ---- hoodie: the hood lies down behind the neck. Each ring is (out, up) in cm at the front and
# at the back, eased between the two, so the back folds over into a hood and the front stays a
# low rolled neckline ---------------------------------------------------------------------
HOOD_RINGS = [((1.0, 1.5), (1.0, 3.0)), ((0.8, 0.3), (4.0, 1.0)), ((0.6, -0.6), (3.0, -4.0)), ((0.2, -0.6), (-2.0, -5.0))]

def hood_offset(front, back):
    def move(co):
        out = radial_out(co)
        b = max(0.0, min(1.0, -FRONT_SIGN * out.y + 0.3))
        b = b * b * (3.0 - 2.0 * b)
        return co + out * (front[0] + (back[0] - front[0]) * b) + Vector((0, 0, front[1] + (back[1] - front[1]) * b))
    return move

if HOODIE:
    ring = neck_loop_edges
    for front, back in HOOD_RINGS:
        _, ring = extrude_ring(ring, hood_offset(front, back))

# ---- placket: 3-button strip at the front of the neck ----------------------------------
# anchor it to the real chest surface (sampled from the body mesh) instead of a guessed
# offset, so it clears the pec bulge instead of sinking into it. Built directly as bmesh
# geometry (not separate scene objects) so it shares Polo's own local coordinate space --
# separate objects created at these raw-cm coordinates have no parent transform and end
# up 100x too big/far away once joined into a 0.01-scaled hierarchy.
def front_surface_y(z, x=0.0, win=3.0):
    best = None
    for v in body.data.vertices:
        if abs(v.co.x - x) < win and abs(v.co.z - z) < win:
            if best is None or (FRONT_SIGN > 0 and v.co.y > best) or (FRONT_SIGN < 0 and v.co.y < best):
                best = v.co.y
    return best if best is not None else spine_axis_xy.y

def add_box(center, size):
    ret = bmesh.ops.create_cube(bm, size=1.0)
    verts = ret["verts"]
    bmesh.ops.scale(bm, vec=size, verts=verts)
    bmesh.ops.translate(bm, vec=center, verts=verts)
    return verts

if not HOODIE:
    placket_z = NECK_CUT_Z - 8.0
    placket_y = front_surface_y(placket_z) + FRONT_SIGN * 2.4
    add_box(Vector((0.0, placket_y, placket_z)), Vector((1.6, 0.5, 8.0)))

    for i in range(3):
        bz = NECK_CUT_Z - 5.0 - i * 3.5
        by = front_surface_y(bz) + FRONT_SIGN * 2.7
        add_box(Vector((0.0, by, bz)), Vector((0.9, 0.7, 0.9)))

def add_logo(center_x, center_z, size, n=12):
    """A square patch laid on the front of the cloth, 4 mm proud, with the whole logo on it (material slot 1)."""
    cloth = BVHTree.FromBMesh(bm)
    uv = bm.loops.layers.uv[0] if len(bm.loops.layers.uv) else bm.loops.layers.uv.new("UVMap")
    grid = []
    for row in range(n + 1):
        grid.append([])
        for col in range(n + 1):
            x, z = center_x + (col / n - 0.5) * size, center_z + (row / n - 0.5) * size
            hit = cloth.ray_cast(Vector((x, FRONT_SIGN * 100.0, z)), Vector((0, -FRONT_SIGN, 0)))[0]
            assert hit, "the chest logo missed the cloth"
            grid[row].append(bm.verts.new(hit + Vector((0, FRONT_SIGN * 0.4, 0))))
    for row in range(n):
        for col in range(n):
            corners = [(row, col), (row, col + 1), (row + 1, col + 1), (row + 1, col)]  # faces -Y, the front
            face = bm.faces.new([grid[r][c] for r, c in corners])
            face.material_index = 1
            for loop, (r, c) in zip(face.loops, corners):
                loop[uv].uv = (c / n, r / n)

if HOODIE:
    add_logo(shoulder_l.x * 0.5, shoulder_l.z - 10.0, LOGO_SIZE)  # the wearer's left chest

bm.normal_update()
bm.to_mesh(polo.data)
bm.free()
polo.data.update()

# ---- material: near-black cotton, or cool grey fleece with the logo in a second slot ----
mat = bpy.data.materials.new(GARMENT.capitalize())
mat.use_nodes = True
bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Base Color"].default_value = (0.22, 0.23, 0.25, 1.0) if HOODIE else (0.02, 0.02, 0.02, 1.0)
bsdf.inputs["Roughness"].default_value = 0.8
polo.data.materials.append(mat)
if HOODIE:
    logo = bpy.data.materials.new("HoodieLogo")  # hoodie_install.py finds the slot by this name
    logo.use_nodes = True
    bsdf = next(n for n in logo.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    tex = logo.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(LOGO_PNG)
    logo.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    logo.node_tree.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    polo.data.materials.append(logo)

# ---- smooth: subdivide once and apply so it reads as fabric, not skin -----------------
subsurf = polo.modifiers.new("Smooth", type="SUBSURF")
subsurf.levels = 1
subsurf.render_levels = 1
bpy.context.view_layer.objects.active = polo
bpy.ops.object.modifier_apply(modifier=subsurf.name)
bpy.ops.object.shade_smooth()

# ---- skin to the SAME armature: bake weights from the REAL posed surface --------------
# Copying, or even barycentric-interpolating, the body's own rest-pose weights still let
# the cloth diverge from the body under a pose right at the shoulder saddle: the body's
# weight painting has a genuinely sharp transition there that its own dense mesh blends
# smoothly, but the polo's coarser topology can't reproduce from a static weight copy --
# any nearest-surface weight transfer, however precise at rest, inherits that same sharp
# edge and tears the same way. Fix: don't copy weights, copy TRACKED SURFACE MOTION.
# Bind the polo to the body with a Surface Deform modifier (glues every polo vertex to a
# barycentric point on the body and follows the body's true evaluated deformation), record
# where that pins each vertex across several real test poses, then solve per-vertex bone
# weights by least squares so a normal Armature modifier reproduces those tracked
# positions. That bakes the body's actual posed shape into skin weights instead of
# guessing them from its rest-pose paint job.

# per-body-vertex bone weights, read once straight off MeshVertex.groups (already
# per-vertex, far cheaper than looping every vertex group for every vertex)
body_vertex_weights = [{g.group: g.weight for g in v.groups} for v in body.data.vertices]
body_group_names = [vg.name for vg in body.vertex_groups]
for name in body_group_names:
    polo.vertex_groups.new(name=name)

# candidate bones per polo vertex, with a distance-weighted prior. Using only the single
# nearest body triangle's own bones under-covers the shoulder saddle: right at that
# region the body's own weight paint is a sharp transition (a vertex can be ~100% one
# bone right next to one that's ~100% another), so a polo vertex can land on a body
# triangle that happens to carry zero weight for the very bone (upperarm_l) it actually
# needs to follow -- no least-squares solve can reach a moving target with a candidate
# set that never included the bone doing the moving. Pooling the K nearest body vertices
# (not just the one nearest triangle) guarantees any bone influencing that neighborhood
# is at least offered as a candidate; the fit below still decides how much of it to use.
body_kd = kdtree.KDTree(len(body.data.vertices))
for idx, v in enumerate(body.data.vertices):
    body_kd.insert(v.co, idx)
body_kd.balance()

K_NEIGHBORS = 16
candidates = []  # list of {group_idx: prior_weight}
for v in polo.data.vertices:
    prior = {}
    wsum = 0.0
    for co, idx, dist in body_kd.find_n(v.co, K_NEIGHBORS):
        w = 1.0 / (dist + 0.1)
        wsum += w
        for gidx, gw in body_vertex_weights[idx].items():
            prior[gidx] = prior.get(gidx, 0.0) + w * gw
    if wsum > 1e-8:
        prior = {g: w / wsum for g, w in prior.items()}
    candidates.append(prior)

polo.parent = body.parent
polo.matrix_parent_inverse = body.matrix_parent_inverse.copy()

def set_pose(bone_rotations):
    """Zero every pose bone, then apply the given {bone_name: (x,y,z) degrees} on top."""
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="POSE")
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0.0, 0.0, 0.0)
    for name, deg in bone_rotations.items():
        pb = arm.pose.bones[name]
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = tuple(math.radians(d) for d in deg)
    bpy.context.view_layer.update()
    bpy.ops.object.mode_set(mode="OBJECT")

# sample poses to fit against: rest plus a spread across the left arm (to constrain the
# fit, not just the two verification angles), the right arm, and a spine twist
SAMPLE_POSES = [
    ("rest", {}),
    ("l30", {"upperarm_l": (30.0, 0.0, 0.0)}),
    ("l45", {"upperarm_l": (45.0, 0.0, 0.0)}),
    ("l60", {"upperarm_l": (60.0, 0.0, 0.0)}),
    ("l90", {"upperarm_l": (90.0, 0.0, 0.0)}),
    ("r45", {"upperarm_r": (45.0, 0.0, 0.0)}),
    ("twist", {"spine_03": (30.0, 0.0, 0.0)}),
]
if HOODIE:  # long sleeves cross the elbow, so the fit has to see it move
    SAMPLE_POSES += [("elbow_l", {"lowerarm_l": (45.0, 0.0, 0.0)}), ("elbow_r", {"lowerarm_r": (45.0, 0.0, 0.0)})]

sdmod = polo.modifiers.new("SurfaceBind", type="SURFACE_DEFORM")
sdmod.target = body
set_pose({})
bpy.ops.object.select_all(action="DESELECT")
polo.select_set(True)
bpy.context.view_layer.objects.active = polo
bpy.ops.object.surfacedeform_bind(modifier=sdmod.name)
print("surface deform bound:", sdmod.is_bound)

target_positions = {}  # pose_name -> [Vector, ...] (surface-deform-tracked polo verts)
bone_matrices = {}      # pose_name -> {group_idx: (3x3 R, 3 T) numpy}
for pose_name, rot in SAMPLE_POSES:
    set_pose(rot)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    polo_eval = polo.evaluated_get(depsgraph)
    mesh_eval = polo_eval.to_mesh()
    target_positions[pose_name] = [v.co.copy() for v in mesh_eval.vertices]
    polo_eval.to_mesh_clear()

    mats = {}
    for gidx, name in enumerate(body_group_names):
        pb = arm.pose.bones.get(name)
        b = arm.data.bones.get(name)
        if pb is None or b is None:
            continue
        M = np.array(pb.matrix @ b.matrix_local.inverted())
        mats[gidx] = (M[:3, :3], M[:3, 3])
    bone_matrices[pose_name] = mats

set_pose({})
polo.modifiers.remove(sdmod)

# solve each vertex's bone weights: find w minimizing how far a normal LBS blend of the
# candidate bones lands from the surface-deform-tracked target across every sample pose
# at once, ridge-regularized toward the rest-pose barycentric prior so a near-singular
# fit (common with 3+ overlapping candidate bones) can't send neighboring vertices to
# wildly different solutions -- that instability is what "solve it exactly, per vertex,
# with no prior" produced: a correct-on-average but visually noisy, flickering surface.
LAMBDA = 0.3
fit_errors = []
for i in range(len(polo.data.vertices)):
    prior = candidates[i]
    cand = sorted(g for g in prior if any(g in bone_matrices[p] for p, _ in SAMPLE_POSES))
    if not cand:
        continue
    v0 = np.array(polo.data.vertices[i].co)
    w0 = np.array([prior[g] for g in cand])
    rows, targets = [], []
    for pose_name, _ in SAMPLE_POSES:
        mats = bone_matrices[pose_name]
        cols = []
        for g in cand:
            R, T = mats.get(g, (np.eye(3), np.zeros(3)))
            cols.append(R @ v0 + T)
        rows.append(np.stack(cols, axis=1))  # 3 x K
        targets.append(np.array(target_positions[pose_name][i]))
    A = np.vstack(rows)          # (3*P) x K
    t = np.concatenate(targets)  # (3*P,)
    K = len(cand)
    AtA = A.T @ A + LAMBDA * np.eye(K)
    Atb = A.T @ t + LAMBDA * w0
    w = np.linalg.solve(AtA, Atb)
    w = np.clip(w, 0.0, None)
    total = w.sum()
    if total <= 1e-8:
        continue
    w = w / total
    fit_errors.append(float(np.abs(A @ w - t).mean()))
    for g, wg in zip(cand, w):
        if wg > 1e-4:
            polo.vertex_groups[body_group_names[g]].add([i], float(wg), "REPLACE")

print("weight-fit mean residual (cm):", sum(fit_errors) / max(1, len(fit_errors)))

armmod = polo.modifiers.new("root", type="ARMATURE")
armmod.object = arm
armmod.use_vertex_groups = True
# plain linear blend skinning, NOT dual quaternion: the weights above were solved by
# fitting a linear (R@v0+T) blend model to the surface-deform-tracked targets, so the
# runtime deform mode has to match that model exactly or the reconstruction breaks
armmod.use_deform_preserve_volume = False

print("polo verts:", len(polo.data.vertices), "vgroups:", len(polo.vertex_groups))

# ---- render setup ------------------------------------------------------------------
# give the body a plain skin tone for these verification renders only (its real baked
# material has no texture loaded here) so the black polo reads clearly against it
skin_mat = bpy.data.materials.new("SkinPreview")
skin_mat.use_nodes = True
skin_bsdf = next(n for n in skin_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
skin_bsdf.inputs["Base Color"].default_value = (0.75, 0.57, 0.48, 1.0)
skin_bsdf.inputs["Roughness"].default_value = 0.6
body.data.materials.clear()
body.data.materials.append(skin_mat)

scene = bpy.context.scene
engine_items = [i.identifier for i in scene.render.bl_rna.properties["engine"].enum_items]
for cand in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
    if cand in engine_items:
        scene.render.engine = cand
        break
scene.render.resolution_x = 900
scene.render.resolution_y = 1200
scene.render.film_transparent = False
if hasattr(scene, "world") and scene.world is None:
    scene.world = bpy.data.worlds.new("World")
scene.world.use_nodes = True
bg = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs["Color"].default_value = (0.72, 0.75, 0.8, 1.0)
bg.inputs["Strength"].default_value = 1.1

sun_data = bpy.data.lights.new("Sun", type="SUN")
sun_data.energy = 3.0
sun = bpy.data.objects.new("Sun", sun_data)
bpy.context.collection.objects.link(sun)
sun.rotation_euler = (math.radians(55), 0, math.radians(35))

fill_data = bpy.data.lights.new("Fill", type="SUN")
fill_data.energy = 1.2
fill = bpy.data.objects.new("Fill", fill_data)
bpy.context.collection.objects.link(fill)
fill.rotation_euler = (math.radians(60), 0, math.radians(-140))

cam_data = bpy.data.cameras.new("Cam")
cam_data.lens = 50
cam = bpy.data.objects.new("Cam", cam_data)
bpy.context.collection.objects.link(cam)
scene.camera = cam

target = Vector((0, 0, 1.05))

def point_camera(loc):
    cam.location = loc
    direction = target - loc
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

def render(path):
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", path)

point_camera(Vector((0, FRONT_SIGN * 1.7, 1.05)))
render(OUT_FRONT)

point_camera(Vector((1.7, 0, 1.05)))
render(OUT_SIDE)

# ---- posed checks: rotate each test bone, confirm the shirt follows with no gap --------
# reuses the same set_pose(...) used above for weight-fit sampling (zeroes every bone,
# then applies the given rotations), so what's rendered here matches what was fit
set_pose({"upperarm_l": (45.0, 0.0, 0.0)})
point_camera(Vector((0, FRONT_SIGN * 1.7, 1.05)))
render(OUT_POSED_45)

set_pose({"upperarm_l": (90.0, 0.0, 0.0)})
point_camera(Vector((0, FRONT_SIGN * 1.7, 1.05)))
render(OUT_POSED_90)

set_pose({"upperarm_r": (45.0, 0.0, 0.0)})
point_camera(Vector((0, FRONT_SIGN * 1.7, 1.05)))
render(OUT_POSED_R45)

set_pose({"spine_03": (30.0, 0.0, 0.0)})
point_camera(Vector((1.7, 0, 1.05)))
render(OUT_TWIST)

set_pose({})

# ---- export skeletal mesh (armature + polo, deform bones only, no leaf bones) ---------
bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True)
polo.select_set(True)
bpy.context.view_layer.objects.active = polo

bpy.ops.export_scene.fbx(
    filepath=POLO_FBX,
    use_selection=True,
    object_types={"ARMATURE", "MESH"},
    add_leaf_bones=False,
    use_armature_deform_only=True,
    bake_anim=False,
    mesh_smooth_type="FACE",
    use_mesh_modifiers=True,
)
print("exported", POLO_FBX)
