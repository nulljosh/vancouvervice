extends CharacterBody3D
## Third-person hero: camera-relative W A S D, Shift run, Space jump, mouse look. Tab swaps who you are.

const WALK := 2.4
const RUN := 6.5
const JUMP := 5.0
const GRAV := 18.0
const ACCEL := 14.0        # ground: how fast speed follows the stick
const AIR_ACCEL := 3.0     # air: a little steering, no full stops mid-jump
const ARM := 4.2           # camera distance

var model: Node3D
var anim: AnimationPlayer
var skel: Skeleton3D
var map := {}
var yaw := 0.0
var pitch := -0.2
var cine_t := 0.0    # mission passed: the camera orbits for this long
var shake := 0.0     # camera jolt from crashes, blasts and recoil; decays on its own
var shake_scale := 1.0  # Settings > Game > Camera shake
var cam_pivot: Node3D
var arm: SpringArm3D
var cam: Camera3D
var qa_forward := false
var qa_jump := false
var shoot_t := 0.0          # seconds left in the shooting pose
var sens := 1.0
var inv := false            # invert look up/down
var base_fov := 70.0
var arm_len := ARM          # camera distance on foot (settings, mouse wheel)
var look_t := 99.0          # seconds since the mouse last moved the camera
var aiming := false         # right mouse, Q, or any shot: over the shoulder, tighter view, he faces where you look
var pad_aim := false        # a controller's left trigger is down (pad.gd)
var aim_lock := false       # Q toggles aiming (a Magic Mouse can't hold right and click left at once)
var aim_t := 0.0            # a shot keeps the gun up this long
var driving := false
var driveby := false        # right mouse or any shot in a car: the crosshair is up and the view holds its angle to the car
var _car_yaw := NAN         # the car's heading last frame, NAN on foot
var fling_t := 0.0   # thrown (through a windshield, by a blast): no control until he lands and gets up

## Throw him: he tumbles through the air on `v`, lands, lies a moment, gets up.
## Ends a tumble at once (respawn, hero switch): upright, back on the ground, in control.
func stop_fling() -> void:
	fling_t = 0.0; floor_snap_length = 0.3
	if model: model.rotation.x = 0.0

func fling(v: Vector3) -> void:
	velocity = v; fling_t = 2.2; floor_snap_length = 0.0
var aimer: SkeletonModifier3D  # arms up while shooting or aiming (aim.gd)
var speed_kick := 0.0       # extra field of view at speed, set by the car
var drive_car: Node3D       # the car he drives: the chase camera swings in behind it every frame (action._drive sets these)
var drive_st := 0.0
var drive_v := 0.0
var turn := 0.0
var feet: Array[int] = []   # foot/toe bones, for planting the soles on the ground
var sole := 0.0             # bind-pose height of the lowest foot bone above the mesh's lowest point
var lift := 0.0             # model.position.y that keeps the soles on the ground
var air_t := 0.0
var body := {}              # final pose after modifiers, model space: hip, hands (highest), sole heights
var _hip := -1
var _hands: Array[int] = []

## Lowers arms that a clip leaves in an A/T-pose and swings them against the legs, after the animation runs.
class ArmFix extends SkeletonModifier3D:
	var arms := []   # [upper arm, forearm, thigh, calf] bone indices per side
	var wide := 0.2  # how far they hang from the body: more for puffy sleeves
	func _process_modification_with_delta(_dt: float) -> void:
		var sk := get_skeleton()
		if not sk: return
		var m: Transform3D = (sk.get_parent() as Node3D).transform * sk.transform
		var inv := m.basis.inverse()
		var down := (inv * Vector3.DOWN).normalized(); var fwd := (inv * Vector3.BACK).normalized()
		for a in arms:
			var g := sk.get_bone_global_pose(a[0])
			var dir := (sk.get_bone_global_pose(a[1]).origin - g.origin).normalized()
			var out := dir - down * dir.dot(down); out -= fwd * out.dot(fwd)
			out = out.normalized() if out.length() > 0.001 else Vector3.ZERO
			# opposite leg drives the swing: right thigh forward, left arm forward
			var leg := (sk.get_bone_global_pose(a[3]).origin - sk.get_bone_global_pose(a[2]).origin).normalized()
			var target := (down + out * wide + fwd * clampf(-leg.dot(fwd) * 1.1, -0.45, 0.45)).normalized()
			g.basis = Basis(Quaternion(dir, target)) * g.basis
			sk.set_bone_global_pose(a[0], g)

func _ready() -> void:
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	cs.shape = cap; cs.position.y = 0.9; add_child(cs)
	collision_mask = 3  # layer 1 the world, layer 2 car boxes (action.solid): he bumps into cars, never through
	floor_snap_length = 0.3; floor_max_angle = deg_to_rad(50)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON  # he moves on the physics tick: drawn between ticks so he glides at any frame rate
	cam_pivot = Node3D.new(); cam_pivot.top_level = true; add_child(cam_pivot); cam_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # the camera moves per frame
	arm = SpringArm3D.new(); arm.spring_length = ARM; arm.margin = 0.2
	var probe := SphereShape3D.new(); probe.radius = 0.25; arm.shape = probe  # a ball, not a ray: the near plane never pokes through walls
	arm.add_excluded_object(get_rid()); cam_pivot.add_child(arm)
	cam = Camera3D.new(); cam.doppler_tracking = Camera3D.DOPPLER_TRACKING_PHYSICS_STEP; cam.fov = 70; cam.near = 0.05; cam.far = 3000; arm.add_child(cam); cam.current = true

func wear(scene: PackedScene, anims: Dictionary) -> void:
	if model: model.queue_free()
	model = scene.instantiate(); add_child(model); map = anims
	turn = anims.get("turn", 0.0)
	model.rotation.y = yaw + PI + turn
	var found := model.find_children("*", "AnimationPlayer", true, false)
	anim = found[0] if found.size() else null
	if map.has("anims_from") and anim: _borrow_anims(map.anims_from)
	var sks := model.find_children("*", "Skeleton3D", true, false)
	skel = sks[0] if sks.size() else null
	_materials()
	_feet()
	_gun()
	if skel:
		aimer = preload("res://scripts/aim.gd").new(); aimer.influence = 0.0; skel.add_child(aimer)
	if map.get("arms_down", false) and skel: _arm_fix()
	if skel:
		_hip = -1; _hands.clear(); body = {}
		for i in skel.get_bone_count():
			var n := skel.get_bone_name(i).to_lower()
			if _hip < 0 and (n.ends_with("pelvis") or n == "hips"): _hip = i
			if n.ends_with(" hand") or n.ends_with("lefthand") or n.ends_with("righthand"): _hands.append(i)
		skel.skeleton_updated.connect(_on_pose)
	if anim:
		for k in ["idle", "walk", "run", "shoot"]:
			if not anim.has_animation(map.get(k, "")): continue
			var a := anim.get_animation(map[k]); a.loop_mode = Animation.LOOP_LINEAR
			if map.get("strip_root", "") != "": # walk cycles that also move the body: keep the bob, drop the drift
				for ti in a.get_track_count():
					if a.track_get_type(ti) == Animation.TYPE_POSITION_3D and String(a.track_get_path(ti)) == map.strip_root:
						var y0: Vector3 = a.track_get_key_value(ti, 0)
						for kk in a.track_get_key_count(ti):
							var v: Vector3 = a.track_get_key_value(ti, kk); a.track_set_key_value(ti, kk, Vector3(y0.x, v.y, y0.z))
		anim.speed_scale = 1.0
		_play("idle")
		anim.advance(0.0)
	if map.has("hat"): _hat(Color(map.hat))
	lift = 0.0; _ground_feet(1.0)

## Swap the cap: a colour string puts that snapback on, "" takes it off (the clothes store, main.outfits).
func set_hat(col: String) -> void:
	for h in model.find_children("Hat", "", true, false): h.get_parent().queue_free(); h.name = "Old"
	if col != "": _hat(Color(col))
	for h in model.find_children("Haircut", "", true, false): h.visible = col == ""  # a cap hides the cut

## Haircuts from the barber (shops.gd, main.hair), built over his own hair from a few parts: [shape, size, position, colour],
## in metres from the middle of the hairline, +y up and +z the way he faces. A ball or dome's size is (radius, height, 0).
const HAIR := {
	"mohawk": [["fin", Vector3(0.03, 0.09, 0.05), Vector3(0, 0.07, 0.09), "#ff4fa3"], ["fin", Vector3(0.03, 0.11, 0.05), Vector3(0, 0.1, 0.05), "#ff4fa3"], ["fin", Vector3(0.03, 0.12, 0.05), Vector3(0, 0.115, 0.01), "#ff4fa3"],
		["fin", Vector3(0.03, 0.12, 0.05), Vector3(0, 0.11, -0.03), "#ff4fa3"], ["fin", Vector3(0.03, 0.11, 0.05), Vector3(0, 0.09, -0.07), "#ff4fa3"], ["fin", Vector3(0.03, 0.1, 0.05), Vector3(0, 0.05, -0.105), "#ff4fa3"]],
	"afro": [["ball", Vector3(0.155, 0.3, 0), Vector3(0, 0.08, -0.025), "#2a1a12"]],
	"bowl": [["dome", Vector3(0.128, 0.135, 0), Vector3(0, -0.01, -0.005), "#1b1512"]],
	"knot": [["ball", Vector3(0.045, 0.08, 0), Vector3(0, 0.14, -0.03), "#8a4b2a"], ["fin", Vector3(0.05, 0.02, 0.05), Vector3(0, 0.1, -0.03), "#1b1c1f"]],
}

## Give him this cut; "" is his own hair.
func set_hair(style: String) -> void:
	for h in model.find_children("Haircut", "", true, false): h.get_parent().queue_free(); h.name = "Old"
	var f := _head_fit()
	if not HAIR.has(style) or f.is_empty(): return
	var cut := Node3D.new(); cut.name = "Haircut"
	for part in HAIR[style]:
		var size: Vector3 = part[1]; var mi := MeshInstance3D.new(); var mat := StandardMaterial3D.new(); mat.albedo_color = Color(str(part[3])); mat.roughness = 0.9
		if part[0] == "fin":
			var bm := BoxMesh.new(); bm.size = size; bm.material = mat; mi.mesh = bm
		else:
			var sm := SphereMesh.new(); sm.radius = size.x; sm.height = size.y; sm.is_hemisphere = part[0] == "dome"; sm.radial_segments = 24; sm.rings = 12; sm.material = mat; mi.mesh = sm
		mi.position = part[2]; cut.add_child(mi)
	var at := BoneAttachment3D.new(); at.bone_idx = f[0]; skel.add_child(at); at.add_child(cut)
	var hb: Transform3D = f[1]; var top: float = f[2]; var front: Vector3 = f[3]; var fit: float = map.get("hair_fit", 1.2)
	cut.transform = hb.affine_inverse() * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * fit), Vector3(hb.origin.x, top - 0.088, lerpf(hb.origin.z, front.z, 0.5)))
	cut.visible = model.find_children("Hat", "", true, false).is_empty()

## The gun in his right hand. Each weapon is its own model, built from a few parts on the hand bone: [shape, size, y, z,
## colour], in metres, +y out of the barrel and +z up. A "mag" part drops out while he reloads. "box" size is (width,
## length, height); "tube" is (radius, length, 0).
const STEEL := "#17181c"
const GREY := "#3a3e45"
const WOOD := "#6b4226"
const OLIVE := "#4a5138"
const GUNS := {
	"pistol": [["box", Vector3(0.035, 0.2, 0.045), 0.16, 0.035, STEEL], ["box", Vector3(0.032, 0.05, 0.11), 0.09, -0.02, GREY], ["mag", Vector3(0.026, 0.04, 0.03), 0.09, -0.085, STEEL]],
	"smg": [["box", Vector3(0.05, 0.26, 0.075), 0.17, 0.03, STEEL], ["tube", Vector3(0.011, 0.1, 0), 0.35, 0.035, GREY], ["box", Vector3(0.034, 0.05, 0.11), 0.08, -0.05, GREY],
		["mag", Vector3(0.028, 0.045, 0.2), 0.2, -0.1, STEEL], ["box", Vector3(0.02, 0.2, 0.02), -0.06, 0.05, GREY], ["box", Vector3(0.03, 0.02, 0.1), -0.16, 0.01, GREY]],
	"shotgun": [["tube", Vector3(0.014, 0.56, 0), 0.42, 0.045, STEEL], ["tube", Vector3(0.012, 0.44, 0), 0.36, 0.015, GREY], ["box", Vector3(0.05, 0.16, 0.07), 0.1, 0.025, STEEL],
		["box", Vector3(0.05, 0.16, 0.05), 0.36, 0.005, WOOD], ["box", Vector3(0.042, 0.26, 0.085), -0.1, -0.005, WOOD]],
	"rifle": [["box", Vector3(0.05, 0.26, 0.08), 0.14, 0.03, STEEL], ["box", Vector3(0.046, 0.2, 0.055), 0.36, 0.035, OLIVE], ["tube", Vector3(0.01, 0.2, 0), 0.55, 0.04, GREY],
		["mag", Vector3(0.028, 0.06, 0.17), 0.18, -0.085, STEEL], ["box", Vector3(0.034, 0.05, 0.1), 0.06, -0.05, OLIVE], ["box", Vector3(0.042, 0.2, 0.09), -0.09, 0.015, OLIVE], ["box", Vector3(0.02, 0.1, 0.035), 0.14, 0.09, GREY]],
	"sniper": [["tube", Vector3(0.012, 0.62, 0), 0.6, 0.045, STEEL], ["box", Vector3(0.05, 0.4, 0.06), 0.16, 0.015, WOOD], ["box", Vector3(0.044, 0.3, 0.1), -0.13, -0.005, WOOD],
		["tube", Vector3(0.024, 0.26, 0), 0.16, 0.07, STEEL], ["tube", Vector3(0.03, 0.05, 0), 0.29, 0.07, GREY], ["mag", Vector3(0.028, 0.07, 0.06), 0.18, -0.045, STEEL], ["tube", Vector3(0.02, 0.07, 0), 0.92, 0.045, GREY]],
	"launcher": [["tube", Vector3(0.055, 0.85, 0), 0.2, 0.08, OLIVE], ["tube", Vector3(0.066, 0.06, 0), 0.62, 0.08, STEEL], ["tube", Vector3(0.066, 0.08, 0), -0.22, 0.08, STEEL],
		["box", Vector3(0.034, 0.05, 0.11), 0.08, -0.02, GREY], ["box", Vector3(0.034, 0.04, 0.09), 0.3, -0.01, GREY], ["mag", Vector3(0.07, 0.16, 0.07), 0.7, 0.08, "#8a2b20"]],
}
var gun: Node3D            # on the hand bone; its children are the parts
var gun_name := ""
var gun_flash: MeshInstance3D
func _gun() -> void:
	if not skel: return
	var hand := -1
	for i in skel.get_bone_count():
		if skel.get_bone_name(i).to_lower() == "righthand": hand = i
	if hand < 0: return
	var at := BoneAttachment3D.new(); at.bone_idx = hand; skel.add_child(at)
	gun = Node3D.new(); at.add_child(gun); gun_name = ""
	gun.scale = Vector3.ONE / maxf(0.001, skel.global_transform.basis.get_scale().y)
	set_gun("pistol")

## Show this weapon in his hand.
func set_gun(w: String) -> void:
	if gun == null or w == gun_name or not GUNS.has(w): return
	gun_name = w
	for c in gun.get_children(): gun.remove_child(c); c.queue_free()
	var tip := 0.0; var tip_z := 0.0
	for part in GUNS[w]:
		var size: Vector3 = part[1]; var mi := MeshInstance3D.new(); var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(str(part[4])); mat.roughness = 0.75 if str(part[4]) in [WOOD, OLIVE] else 0.45
		if part[0] == "tube":
			var cm := CylinderMesh.new(); cm.top_radius = size.x; cm.bottom_radius = size.x; cm.height = size.y; cm.radial_segments = 12; cm.rings = 0; cm.material = mat; mi.mesh = cm
		else:
			var bm := BoxMesh.new(); bm.size = size; bm.material = mat; mi.mesh = bm
		mi.position = Vector3(0, float(part[2]), float(part[3])); mi.name = "Mag" if part[0] == "mag" else "Part"; gun.add_child(mi, true)
		if part[0] != "mag" and mi.position.y + size.y * 0.5 > tip: tip = mi.position.y + size.y * 0.5; tip_z = mi.position.z
	gun_flash = MeshInstance3D.new(); gun_flash.name = "Flash"; var fm := CylinderMesh.new(); fm.bottom_radius = 0.05; fm.top_radius = 0.0; fm.height = 0.22; fm.radial_segments = 6; fm.rings = 0
	var hot := StandardMaterial3D.new(); hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; hot.albedo_color = Color(1.0, 0.82, 0.4, 0.9); hot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; hot.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.material = hot; gun_flash.mesh = fm; gun_flash.position = Vector3(0, tip + 0.11, tip_z); gun_flash.visible = false; gun_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun.add_child(gun_flash)

## A tongue of fire at the barrel for a twentieth of a second, turned a little each shot.
func flash_gun() -> void:
	if gun_flash == null: return
	var f := gun_flash; f.rotation.y = randf() * TAU; f.visible = true
	get_tree().create_timer(0.05).timeout.connect(func(): if is_instance_valid(f): f.visible = false)

## The magazine is out of the gun while he reloads (the shotgun has none: shells go in the tube).
func mag_in(yes: bool) -> void:
	var m: Node3D = gun.get_node_or_null("Mag") if gun else null
	if m and m.visible != yes: m.visible = yes

## Where things sit on his head: [head bone, its transform, top of the head (y), front of the head], in model space.
## Empty with no head bone.
## level: measured with the head as it was modelled, not as he holds it now. Ben stands with his chin down 12 degrees, and a cap
## fitted level onto that sat tipped back with his hair out in front.
func _head_fit(level := false) -> Array:
	if not skel: return []
	var head := -1
	for i in skel.get_bone_count():
		if skel.get_bone_name(i).to_lower() == "head": head = i
	if head < 0: return []
	var at := func(i: int) -> Transform3D: return skel.get_bone_global_rest(i) if level else skel.get_bone_global_pose(i)
	# Skinned mesh bounds live in bind space, so measure the skull from the rig's own markers instead.
	var inv := model.global_transform.affine_inverse(); var to_model := inv * skel.global_transform
	var hb: Transform3D = to_model * at.call(head)   # head bone, model space
	var tip_i := skel.find_bone("head_end"); var front_i := skel.find_bone("headfront")
	var tip: Vector3 = (to_model * at.call(tip_i)).origin if tip_i >= 0 else hb.origin + Vector3(0, 0.2, 0)
	var front: Vector3 = (to_model * at.call(front_i)).origin if front_i >= 0 else hb.origin + Vector3(0, 0.1, 0.1)
	return [head, hb, tip.y, front]

## A snapback on the head bone (snapback.glb, tinted to the hero's colour). Sized off the rig: the crown sits
## just over the hair and the brim points the way he faces (+Z), or behind him with hat_back.
func _hat(col: Color) -> void:
	var f := _head_fit(map.has("hat_fit"))  # a hero's own fit is made on the level head
	if f.is_empty(): return
	var head: int = f[0]; var hb: Transform3D = f[1]; var top: float = f[2]; var front: Vector3 = f[3]
	# The cap itself is modelled in Blender (tools/snapback.py): six panels, eyelets, button, flat brim, snap strap.
	var hat: Node3D = (load("res://assets/snapback.glb") as PackedScene).instantiate(); hat.name = "Hat"
	for mi in hat.find_children("*", "MeshInstance3D", true, false):
		for k in (mi as MeshInstance3D).mesh.get_surface_count():
			var m = (mi as MeshInstance3D).mesh.surface_get_material(k)
			if m is StandardMaterial3D and m.resource_name == "Cloth":
				m = m.duplicate(); m.albedo_color = col; (mi as MeshInstance3D).set_surface_override_material(k, m)
	var at := BoneAttachment3D.new(); at.bone_idx = head; skel.add_child(at); at.add_child(hat)
	# head_end sits a little above the skull: the rim goes 9 cm under it, at the hairline. The cap is deep enough for a full
	# head of hair, so never drop it to cover more (that put it over Ben's eyes). Check a new fit on all four sides:
	# tools/hat_check.py. hat_fit is (wide, tall, deep); hat_tilt above 0 dips the brim; hat_ahead moves it toward the face.
	var back := PI if map.get("hat_back", false) else 0.0   # Ben wears it backwards: brim behind, strap over the forehead
	var fit: Vector3 = map.get("hat_fit", Vector3.ONE * 1.05)
	var want := Transform3D(Basis(Vector3.UP, back) * Basis(Vector3.RIGHT, map.get("hat_tilt", -0.08)) * Basis.from_scale(fit),
		Vector3(hb.origin.x, top - 0.088, lerpf(hb.origin.z, front.z, 0.5) + float(map.get("hat_ahead", 0.0))))
	hat.transform = hb.affine_inverse() * want

## Dad's model shares Joshua's 24-bone rig, so he borrows Joshua's whole clip library (walk, run, jump, shoot).
func _borrow_anims(path: String) -> void:
	var donor := (load(path) as PackedScene).instantiate()
	var dp := donor.find_children("*", "AnimationPlayer", true, false)
	if dp.size():
		var lib: AnimationLibrary = (dp[0] as AnimationPlayer).get_animation_library("").duplicate(true)
		if anim.has_animation_library(""): anim.remove_animation_library("")
		anim.add_animation_library("", lib)
	donor.free()

## Exported PBR materials come in fully metallic when there's no metal map, which turns cloth and skin black.
## Pure-white albedo (sneakers, collars) blows out under the filmic sun, so it's toned to a soft off-white.
func _materials() -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i)
			if not (m is BaseMaterial3D): continue
			m = m.duplicate()
			if m.metallic_texture == null: m.metallic = 0.0
			m.roughness = maxf(m.roughness, 0.7)
			mi.set_surface_override_material(i, m)

func _feet() -> void:
	feet.clear(); sole = 0.0
	if not skel: return
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i).to_lower()
		if n.contains("foot") and not n.contains("footstep") or n.contains("toe"): feet.append(i)
	# how far the lowest foot bone sits above the sole, from the skin's bind pose (mesh space = model space)
	var mi: MeshInstance3D = null
	for m in skel.find_children("*", "MeshInstance3D", true, false): mi = m; break
	if not mi or not mi.skin or feet.is_empty(): feet.clear(); return
	var lowest := INF
	for bi in mi.skin.get_bind_count():
		var bone := skel.find_bone(mi.skin.get_bind_name(bi)) if mi.skin.get_bind_name(bi) != "" else mi.skin.get_bind_bone(bi)
		if bone in feet: lowest = minf(lowest, mi.skin.get_bind_pose(bi).affine_inverse().origin.y)
	if lowest == INF: feet.clear(); return
	sole = maxf(0.0, lowest - mi.get_aabb().position.y)

## Records the final pose (after the arm fix) for QA; get_bone_global_pose only shows it at this moment.
func _on_pose() -> void:
	var m := model.transform * _skel_in_model(); var hands := -INF; var low := INF
	for i in _hands: hands = maxf(hands, (m * skel.get_bone_global_pose(i)).origin.y)
	for i in feet: low = minf(low, (m * skel.get_bone_global_pose(i)).origin.y)
	body = {"hip": (m * skel.get_bone_global_pose(_hip)).origin.y if _hip >= 0 else 0.0, "hands": hands, "sole": low - sole}

## The skeleton's transform in the model's own space, without needing the tree.
func _skel_in_model() -> Transform3D:
	var t := Transform3D.IDENTITY; var n: Node = skel
	while n and n != model:
		if n is Node3D: t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

## Keeps the soles on the ground whatever the clip does to the hips. Runs on the floor only, so jumps still read.
func _ground_feet(k: float) -> void:
	if not skel or feet.is_empty(): return
	var m := _skel_in_model(); var lowest := INF
	for i in feet: lowest = minf(lowest, (m * skel.get_bone_global_pose(i)).origin.y)
	lift = lerpf(lift, clampf(sole - lowest, -0.6, 0.6), k)
	model.position.y = lift

var arm_fix: SkeletonModifier3D
func _arm_fix() -> void:
	var fix := ArmFix.new(); fix.wide = map.get("arms_wide", 0.2); skel.add_child(fix); arm_fix = fix
	var B := func(names: Array) -> int:
		for n in names:
			var i := skel.find_bone(n)
			if i >= 0: return i
		return -1
	for s in [["L", "Left"], ["R", "Right"]]:
		var o := "R" if s[0] == "L" else "L"
		var up: int = B.call(["Bip01 %s UpperArm" % s[0], "%sArm" % s[1]])
		var fore: int = B.call(["Bip01 %s Forearm" % s[0], "%sForeArm" % s[1]])
		var th: int = B.call(["Bip01 %s Thigh" % o, ("Right" if s[1] == "Left" else "Left") + "UpLeg"])
		var ca: int = B.call(["Bip01 %s Calf" % o, ("Right" if s[1] == "Left" else "Left") + "Leg"])
		if up >= 0 and fore >= 0 and th >= 0 and ca >= 0: fix.arms.append([up, fore, th, ca])

func _play(k: String, speed := 1.0) -> void:
	if not anim: return
	var n: String = map.get(k, map.get("walk", ""))
	if not anim.has_animation(n): return
	if anim.current_animation != n: anim.play(n, 0.25)
	anim.speed_scale = speed

## Mouse look reads screen pixels, not the scaled canvas: with 5.1's desktop UI scale, .relative shrinks by the scale
## (the camera turned 4x slower on a 5K iMac). screen_relative is what .relative was before the scale.
func apply_look(e: InputEventMouseMotion) -> void:
	var d := e.screen_relative
	yaw -= d.x * 0.004 * sens; pitch = clamp(pitch - d.y * 0.003 * sens * (-1.0 if inv else 1.0), -1.1, 0.35)
	look_t = 0.0

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("aim_toggle") and not driving: aim_lock = not aim_lock
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: apply_look(e)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: arm_len = clampf(arm_len - 0.4, 2.0, 8.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: arm_len = clampf(arm_len + 0.4, 2.0, 8.0)

## Stamina: sprinting drains it in about nine seconds; it comes back slowly, faster standing still. Run it dry and you
## can only walk until it's back to 30.
var stamina := 100.0
var winded := false
func stamina_tick(dt: float, sprinting: bool, moving: bool) -> void:
	if sprinting: stamina = maxf(0.0, stamina - 11.0 * dt)
	else: stamina = minf(100.0, stamina + (6.0 if moving else 11.0) * dt)
	if stamina <= 0.0: winded = true
	elif winded and stamina >= 30.0: winded = false

func _physics_process(dt: float) -> void:
	if fling_t > 0.0:
		fling_t -= dt
		velocity.y -= GRAV * dt
		if is_on_floor() and fling_t < 1.9: velocity.x *= 0.85; velocity.z *= 0.85  # skids to a stop on the road
		move_and_slide()
		if model: model.rotation.x = 0.0 if fling_t <= 0.0 else (-PI / 2.0 if is_on_floor() and fling_t < 1.9 else model.rotation.x - 9.0 * dt)
		if fling_t <= 0.0: floor_snap_length = 0.3
		return
	var inp := Input.get_vector("left", "right", "forward", "back")
	if qa_forward: inp = Vector2(0, -1)
	var dir := Basis(Vector3.UP, yaw) * Vector3(inp.x, 0, inp.y)
	var running := Input.is_action_pressed("run") and not winded
	stamina_tick(dt, running and inp.length() > 0.1, inp.length() > 0.1)
	var speed := (RUN if running else WALK) * minf(1.0, inp.length())
	var flat := Vector2(velocity.x, velocity.z).move_toward(Vector2(dir.x, dir.z).normalized() * speed, (ACCEL if is_on_floor() else AIR_ACCEL) * (RUN if running else WALK) * dt)
	velocity.x = flat.x; velocity.z = flat.y
	if is_on_floor():
		air_t = 0.0
		if Input.is_action_just_pressed("jump") or qa_jump: velocity.y = JUMP; qa_jump = false; floor_snap_length = 0.0
	else:
		air_t += dt; velocity.y -= GRAV * dt
		if velocity.y < 0.0: floor_snap_length = 0.3
	move_and_slide()
	if global_position.y < -5.0: global_position.y = 0.5; velocity = Vector3.ZERO  # fell through the world: put him back
	var moving := flat.length() > 0.3
	if shoot_t > 0.0: shoot_t -= dt
	elif model and aiming: model.rotation.y = lerp_angle(model.rotation.y, yaw + PI + turn, 15.0 * dt)  # strafe facing the crosshair
	elif model and dir.length() > 0.1: model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z) + turn, 10.0 * dt)
	if air_t > 0.2 and map.has("jump"): _play("jump")
	elif moving:
		var fast := flat.length() > WALK + 0.5
		# clips are authored at a pace; scale them to the real ground speed so feet don't skate
		var base: float = map.get("run_speed", RUN) if fast and map.has("run") else map.get("walk_speed", WALK)
		_play("run" if fast and map.has("run") else "walk", clampf(flat.length() / base, 0.5, 2.6))
	else: _play("idle")

func _process(dt: float) -> void:
	if model and is_on_floor(): _ground_feet(minf(1.0, 12.0 * dt))
	var at := get_global_transform_interpolated().origin  # where he's drawn this frame, not the last physics tick: a car at 26 m/s moves 43 cm a tick, and chasing those steps shook the camera
	if at.distance_to(global_position) > 6.0: at = global_position; reset_physics_interpolation()  # a teleport: no smear
	var target := at + Vector3(0, 1.6, 0)
	var p := cam_pivot.global_position
	# snappy sideways, softer vertically so jumps and curbs don't jolt the view
	p = Vector3(lerpf(p.x, target.x, minf(1.0, 16.0 * dt)), lerpf(p.y, target.y, minf(1.0, 8.0 * dt)), lerpf(p.z, target.z, minf(1.0, 16.0 * dt)))
	if p.distance_to(target) > 6.0: p = target  # teleports and Tab swaps: cut, don't fly
	cam_pivot.global_position = p
	look_t += dt
	aim_t = maxf(0.0, aim_t - dt)
	if Input.is_action_pressed("shoot") and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (Engine.get_meta("touch", false) or Engine.get_meta("pad", false))): aim_t = 2.0  # shooting raises the gun on its own
	if driving: aim_lock = false
	var gun_up: bool = (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or aim_lock or pad_aim or aim_t > 0.0) and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (Engine.get_meta("touch", false) or Engine.get_meta("pad", false)))
	aiming = gun_up and not driving; driveby = gun_up and driving
	var back := PI if Input.is_action_pressed("look_back") else 0.0
	var want_len := 1.9 if aiming else (6.6 + speed_kick * 0.14 if driving else arm_len)  # pulls back as the car speeds up
	arm.spring_length = lerpf(arm.spring_length, want_len, minf(1.0, 8.0 * dt))
	arm.position.x = lerpf(arm.position.x, 0.6 if aiming else 0.0, minf(1.0, 10.0 * dt))  # over the right shoulder
	var kick := speed_kick if driving else (5.0 if Vector2(velocity.x, velocity.z).length() > WALK + 0.5 else 0.0)
	cam.fov = lerpf(cam.fov, base_fov + kick - (16.0 if aiming else 0.0), minf(1.0, 6.0 * dt))
	if driving and is_instance_valid(drive_car):
		var bz := drive_car.get_global_transform_interpolated().basis.z; var ch := atan2(bz.x, bz.z)
		if driveby:  # shooting from the car: the view turns with the car, so an aim out the side stays out the side
			if not is_nan(_car_yaw): yaw += angle_difference(_car_yaw, ch)
		elif look_t > 1.5 and cine_t <= 0.0 and not Input.is_action_pressed("look_back"):  # the camera settles in behind the car, leans into turns and drops lower with speed
			var fast := clampf(absf(drive_v) / 26.0, 0.0, 1.0)
			yaw = lerp_angle(yaw, ch + drive_st * 0.2 * clampf(drive_v / 12.0, -1.0, 1.0), minf(1.0, (2.0 + fast * 1.5) * dt)); pitch = lerpf(pitch, -0.22 + fast * 0.08, minf(1.0, 1.5 * dt))
		_car_yaw = ch
	else: _car_yaw = NAN
	if cine_t > 0.0: cine_t -= dt; yaw += dt * 0.55; pitch = lerpf(pitch, -0.32, minf(1.0, 2.0 * dt))
	cam_pivot.rotation = Vector3(pitch, yaw + back, 0)
	shake = move_toward(shake, 0.0, 1.6 * dt)
	cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.18 * shake_scale; cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.18 * shake_scale
	if model and not driving: model.visible = arm.get_hit_length() > 0.8  # a wall right behind you pulls the camera into your head: hide the body, don't show the inside of it
	if arm_fix and is_instance_valid(arm_fix) and anim:  # only while standing, walking or running: a gun, a jump or a fall has its own arms
		var plain: bool = anim.current_animation in [map.get("idle", ""), map.get("walk", ""), map.get("run", "")] and not aiming and shoot_t <= 0.0
		arm_fix.influence = move_toward(arm_fix.influence, 1.0 if plain else 0.0, 7.0 * dt)
	if aimer and is_instance_valid(aimer):
		if aiming: aimer.aim_dir = -cam.global_transform.basis.z
		aimer.influence = move_toward(aimer.influence, 1.0 if (shoot_t > 0.0 or aiming) else 0.0, 7.0 * dt)

## Road midpoints make bad places to stand: step sideways off the centreline onto the sidewalk.
static func curb(city: Node, p: Vector2) -> Vector2:
	var drive = city.get("_drive")
	if typeof(drive) != TYPE_DICTIONARY: return p
	var seg := []; var bd := INF
	for list in drive.values():
		for s in list:
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1]))
			if d < bd: bd = d; seg = s
	if seg.is_empty() or bd > 3.0: return p
	var a: Vector2 = seg[0]; var b: Vector2 = seg[1]
	var side := (b - a).normalized().orthogonal()
	for sgn in [1.0, -1.0]:
		var wall := 14.0
		for k in range(2, 29):
			if city.blocked(p + side * sgn * k * 0.5): wall = k * 0.5; break
		if wall < 14.0 and wall > 4.0: return p + side * sgn * (wall - 1.2)  # just off the building line
	return p + side * 5.5

## Turns him (and the camera) toward the longest clear line of sight, so a spawn never starts nose to a wall.
func face_open(city: Node) -> void:
	var p := Vector2(global_position.x, global_position.z); var best := -1.0
	for i in 16:
		var d := Vector2.from_angle(i * TAU / 16.0); var r := 0.5
		while r < 30.0 and not city.blocked(p + d * r): r += 0.5
		if r > best + 0.5: best = r; yaw = atan2(-d.x, -d.y)
	if model: model.rotation.y = yaw + PI + turn
