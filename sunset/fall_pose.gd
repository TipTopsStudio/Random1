extends SkeletonModifier3D

# Godot restores the animation pose after each modifier pass.
var elapsed := 0.0
var seed_value := 0.0
var headshot := false

func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	var settle := clampf(elapsed / 0.42, 0.0, 1.0)
	var ease_s := 1.0 - pow(1.0 - settle, 3.0)
	var bounce := sin(clampf(elapsed * 9.0, 0.0, PI)) * (1.0 - ease_s) * 0.25
	var s := seed_value
	var overrides: Dictionary = {
		"j_head": Quaternion.from_euler(Vector3((-0.78 if headshot else -0.35) * ease_s + bounce, 0.35 * s * ease_s, 0.42 * s * ease_s)),
		"j_spineupper": Quaternion.from_euler(Vector3(-0.22 * ease_s, 0.28 * s * ease_s, 0.18 * s * ease_s)),
		"j_spinelower": Quaternion.from_euler(Vector3(-0.18 * ease_s, -0.22 * s * ease_s, 0.14 * s * ease_s)),
		"j_shoulder_le": Quaternion.from_euler(Vector3(0.45 * ease_s, 0.25 * ease_s, -0.55 * ease_s)),
		"j_shoulder_ri": Quaternion.from_euler(Vector3(0.38 * ease_s, -0.28 * ease_s, 0.52 * ease_s)),
		"j_elbow_le": Quaternion.from_euler(Vector3(0.0, 0.0, 0.48 * ease_s)),
		"j_elbow_ri": Quaternion.from_euler(Vector3(0.0, 0.0, -0.44 * ease_s)),
		"j_knee_le": Quaternion.from_euler(Vector3(0.35 * ease_s, 0.0, 0.0)),
		"j_knee_ri": Quaternion.from_euler(Vector3(0.48 * ease_s, 0.0, 0.0)),
	}
	for bname: String in overrides.keys():
		var bi := skel.find_bone(bname)
		if bi >= 0:
			var cur_r := skel.get_bone_pose_rotation(bi)
			skel.set_bone_pose_rotation(bi, cur_r * (overrides[bname] as Quaternion))
