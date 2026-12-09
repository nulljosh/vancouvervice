extends SkeletonModifier3D
## Two-handed pistol stance laid over whatever the legs are doing: the right arm points straight down the aim,
## the left hand comes across to the grip. Blended in and out with `influence` while shooting or aiming.

var aim_dir := Vector3.FORWARD    # world space

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or influence <= 0.001: return
	var d := (sk.global_transform.basis.inverse() * aim_dir).normalized()
	_point(sk, "RightArm", "RightForeArm", (d + Vector3(0, -0.04, 0)).normalized())
	_point(sk, "RightForeArm", "RightHand", d)
	var grip := sk.get_bone_global_pose(sk.find_bone("RightHand")).origin
	var ls := sk.get_bone_global_pose(sk.find_bone("LeftArm")).origin
	_point(sk, "LeftArm", "LeftForeArm", (grip - ls).normalized().lerp(Vector3(0, -1, 0), 0.25).normalized())
	var le := sk.get_bone_global_pose(sk.find_bone("LeftForeArm")).origin
	_point(sk, "LeftForeArm", "LeftHand", (grip - le).normalized())

## Turns one bone so the line to its child points along `dir` (skeleton space), keeping the rest of its twist.
func _point(sk: Skeleton3D, bone: String, child: String, dir: Vector3) -> void:
	var b := sk.find_bone(bone); var c := sk.find_bone(child)
	if b < 0 or c < 0: return
	var g := sk.get_bone_global_pose(b)
	var cur := sk.get_bone_global_pose(c).origin - g.origin
	if cur.length() < 0.0001: return
	var q := Quaternion(cur.normalized(), dir)
	var ng := Basis(q) * g.basis.orthonormalized()
	var p := sk.get_bone_parent(b)
	var pg := sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(b, (pg.inverse() * ng).get_rotation_quaternion())
