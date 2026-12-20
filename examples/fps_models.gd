extends RefCounted

static func material(color: Color, emissive := false, roughness := 0.68, metallic := 0.0) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	result.metallic = metallic
	result.emission_enabled = emissive
	result.emission = color
	return result


static func block(parent: Node3D, center: Vector3, size: Vector3, finish: StandardMaterial3D) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	shape.material = finish
	var model := MeshInstance3D.new()
	model.mesh = shape
	model.position = center
	parent.add_child(model)
	return model


static func an94(parent: Node3D) -> Dictionary:
	var receiver := material(Color("#1f262d"), false, 0.45, 0.55)
	var steel := material(Color("#36404a"), false, 0.35, 0.75)
	var polymer := material(Color("#181d22"), false, 0.78, 0.05)
	var mag_bakelite := material(Color("#2a2f36"), false, 0.65, 0.1)
	var tritium := material(Color("#5ce6ff"), true)
	var sleeve := material(Color("#2f3c47"), false, 0.85, 0.0)
	var glove := material(Color("#1b2026"), false, 0.82, 0.0)

	# Main receiver & ribbed dust cover
	block(parent, Vector3(0.0, 0.0, -0.30), Vector3(0.068, 0.085, 0.44), receiver)
	block(parent, Vector3(0.0, 0.048, -0.28), Vector3(0.058, 0.028, 0.36), steel)
	# Pistol grip & trigger guard
	var grip := block(parent, Vector3(0.0, -0.075, -0.14), Vector3(0.042, 0.125, 0.055), polymer)
	grip.rotation.x = -0.32
	block(parent, Vector3(0.0, -0.055, -0.22), Vector3(0.018, 0.032, 0.075), steel)
	# Folding stock base
	block(parent, Vector3(0.0, -0.005, -0.02), Vector3(0.052, 0.075, 0.18), polymer)
	# Handguard
	block(parent, Vector3(0.0, 0.002, -0.56), Vector3(0.064, 0.076, 0.24), polymer)
	# Side optic rail
	block(parent, Vector3(-0.038, 0.018, -0.24), Vector3(0.014, 0.022, 0.18), steel)
	# Rear diopter sight + glowing tritium dots
	block(parent, Vector3(0.0, 0.072, -0.15), Vector3(0.036, 0.026, 0.032), steel)
	block(parent, Vector3(-0.011, 0.077, -0.15), Vector3(0.007, 0.007, 0.034), tritium)
	block(parent, Vector3(0.011, 0.077, -0.15), Vector3(0.007, 0.007, 0.034), tritium)

	# Reciprocating barrel & muzzle brake assembly (kicks back on fire)
	var barrel := Node3D.new()
	parent.add_child(barrel)
	block(barrel, Vector3(0.0, 0.014, -0.76), Vector3(0.024, 0.024, 0.32), steel)
	block(barrel, Vector3(0.0, -0.014, -0.68), Vector3(0.028, 0.022, 0.22), receiver)
	# Signature AN-94 two-chamber muzzle brake
	block(barrel, Vector3(0.0, 0.014, -0.93), Vector3(0.036, 0.034, 0.065), steel)
	# Front sight hood + tritium post
	block(barrel, Vector3(0.0, 0.056, -0.84), Vector3(0.024, 0.044, 0.028), steel)
	block(barrel, Vector3(0.0, 0.075, -0.84), Vector3(0.006, 0.012, 0.008), tritium)

	# Reciprocating bolt / charging handle
	var bolt := Node3D.new()
	parent.add_child(bolt)
	block(bolt, Vector3(0.038, 0.024, -0.34), Vector3(0.024, 0.018, 0.075), steel)
	block(bolt, Vector3(0.056, 0.024, -0.32), Vector3(0.026, 0.014, 0.016), steel)

	# Signature AN-94 right-canted curved magazine
	var mag := Node3D.new()
	mag.position = Vector3(0.018, -0.042, -0.36)
	mag.rotation = Vector3(0.18, 0.0, -0.26)
	parent.add_child(mag)
	block(mag, Vector3(0.0, -0.095, 0.0), Vector3(0.034, 0.19, 0.068), mag_bakelite)
	var mag_tip := block(mag, Vector3(0.0, -0.21, -0.018), Vector3(0.034, 0.075, 0.068), mag_bakelite)
	mag_tip.rotation.x = 0.24

	# First-person arms & gloved hands
	var r_arm := block(parent, Vector3(0.075, -0.105, -0.02), Vector3(0.095, 0.095, 0.30), sleeve)
	r_arm.rotation = Vector3(-0.22, -0.16, 0.0)
	block(parent, Vector3(0.018, -0.082, -0.145), Vector3(0.062, 0.068, 0.085), glove)

	var l_arm := block(parent, Vector3(-0.085, -0.095, -0.38), Vector3(0.092, 0.092, 0.30), sleeve)
	l_arm.rotation = Vector3(-0.18, 0.36, 0.22)
	block(parent, Vector3(-0.012, -0.038, -0.54), Vector3(0.068, 0.064, 0.095), glove)

	var flash := block(barrel, Vector3(0.0, 0.014, -1.03), Vector3(0.11, 0.11, 0.20), material(Color("#ffd287"), true))
	flash.visible = false
	return {
		"muzzle": flash,
		"barrel": barrel,
		"bolt": bolt,
		"magazine": mag,
	}


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var reverse := normal.dot(outward) < 0.0
	surface.set_normal(-normal if reverse else normal)
	surface.add_vertex(a)
	surface.add_vertex(c if reverse else b)
	surface.add_vertex(b if reverse else c)


static func bevel(parent: Node3D, center: Vector3, size: Vector3, edge: float, finish: StandardMaterial3D) -> MeshInstance3D:
	var half := size * 0.5
	var cut := minf(edge, minf(half.x, minf(half.y, half.z)) * 0.45)
	var perimeter := PackedVector2Array([
		Vector2(-half.x + cut, -half.y), Vector2(half.x - cut, -half.y),
		Vector2(half.x, -half.y + cut), Vector2(half.x, half.y - cut),
		Vector2(half.x - cut, half.y), Vector2(-half.x + cut, half.y),
		Vector2(-half.x, half.y - cut), Vector2(-half.x, -half.y + cut),
	])
	var rings: Array[PackedVector3Array] = []
	for ring_index in 4:
		var ring := PackedVector3Array()
		var end_face := ring_index == 0 or ring_index == 3
		var z := half.z - (0.0 if end_face else cut)
		if ring_index < 2:
			z = -z
		for point in perimeter:
			var rim := point * (Vector2(1.0 - cut / half.x, 1.0 - cut / half.y) if end_face else Vector2.ONE)
			ring.append(Vector3(rim.x, rim.y, z))
		rings.append(ring)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 3:
		for column in 8:
			var next := (column + 1) % 8
			var a := rings[row][column]
			var b := rings[row][next]
			var c := rings[row + 1][next]
			var d := rings[row + 1][column]
			var outward := a + b + c + d
			_triangle(surface, a, b, c, outward)
			_triangle(surface, a, c, d, outward)
	for side in [0, 3]:
		var face := rings[side]
		var normal := Vector3(0.0, 0.0, face[0].z)
		for column in range(1, 7):
			_triangle(surface, face[0], face[column], face[column + 1], normal)
	var item := MeshInstance3D.new()
	item.mesh = surface.commit()
	item.material_override = finish
	item.position = center
	parent.add_child(item)
	return item


static func _tube(parent: Node3D, from: Vector3, to: Vector3, start_width: float, end_width: float,
		finish: StandardMaterial3D) -> MeshInstance3D:
	var axis := to - from
	var shape := CylinderMesh.new()
	shape.bottom_radius = start_width
	shape.top_radius = end_width
	shape.height = axis.length()
	shape.radial_segments = 16
	shape.material = finish
	var model := MeshInstance3D.new()
	model.mesh = shape
	model.position = from.lerp(to, 0.5)
	model.quaternion = Quaternion(Vector3.UP, axis.normalized())
	parent.add_child(model)
	return model


static func _oval(parent: Node3D, center: Vector3, size: Vector3, finish: StandardMaterial3D) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	shape.radial_segments = 20
	shape.rings = 12
	shape.material = finish
	var model := MeshInstance3D.new()
	model.mesh = shape
	model.position = center
	model.scale = size
	parent.add_child(model)
	return model


static func carbine(parent: Node3D) -> MeshInstance3D:
	var body := material(Color("#6c6756"), false, 0.43, 0.38)
	var steel := material(Color("#3d454a"), false, 0.36, 0.65)
	var edge := material(Color("#8b8e83"), false, 0.38, 0.48)
	var polymer := material(Color("#32352f"), false, 0.77)
	var fabric := material(Color("#575c4c"), false, 0.91)
	var glove := material(Color("#393a32"), false, 0.90)
	var accent := material(Color("#d8ac60"), false, 0.56)
	var optic := material(Color("#6c9e82"), true, 0.17, 0.47)
	bevel(parent, Vector3(0, 0.019, -0.305), Vector3(0.104, 0.112, 0.47), 0.016, body)
	bevel(parent, Vector3(0, 0.065, -0.33), Vector3(0.083, 0.046, 0.43), 0.012, steel)
	bevel(parent, Vector3(0, -0.018, -0.28), Vector3(0.113, 0.053, 0.32), 0.012, polymer)
	bevel(parent, Vector3(0, 0.012, -0.56), Vector3(0.099, 0.097, 0.175), 0.014, steel)
	bevel(parent, Vector3(0, 0.012, -0.09), Vector3(0.075, 0.088, 0.18), 0.011, polymer)
	bevel(parent, Vector3(0, -0.066, -0.194), Vector3(0.048, 0.088, 0.069), 0.009, polymer).rotation.x = -0.24
	bevel(parent, Vector3(0, -0.104, -0.415), Vector3(0.064, 0.183, 0.102), 0.012, polymer).rotation.x = 0.13
	for index in 5:
		bevel(parent, Vector3(0, 0.087, -0.29 - index * 0.034), Vector3(0.071, 0.015, 0.018), 0.003, edge)
	for side in [-1.0, 1.0]:
		bevel(parent, Vector3(side * 0.052, 0.025, -0.36), Vector3(0.012, 0.039, 0.21), 0.004, polymer)
		for index in 4:
			bevel(parent, Vector3(side * 0.055, 0.016, -0.50 - index * 0.036), Vector3(0.006, 0.025, 0.016), 0.002, edge)
		bevel(parent, Vector3(side * 0.054, 0.043, -0.234), Vector3(0.004, 0.014, 0.055), 0.001, accent)
	_tube(parent, Vector3(0, 0.025, -0.62), Vector3(0, 0.025, -0.84), 0.022, 0.016, steel)
	_tube(parent, Vector3(0, 0.025, -0.80), Vector3(0, 0.025, -0.90), 0.030, 0.022, edge)
	_tube(parent, Vector3(0, 0.025, -0.899), Vector3(0, 0.025, -0.902), 0.015, 0.015, polymer)
	bevel(parent, Vector3(0, 0.102, -0.33), Vector3(0.084, 0.025, 0.124), 0.007, body)
	for side in [-1.0, 1.0]:
		bevel(parent, Vector3(side * 0.029, 0.136, -0.36), Vector3(0.014, 0.047, 0.052), 0.005, polymer).rotation.z = side * 0.23
	bevel(parent, Vector3(0, 0.163, -0.36), Vector3(0.048, 0.010, 0.050), 0.003, steel)
	bevel(parent, Vector3(0, 0.132, -0.358), Vector3(0.004, 0.006, 0.017), 0.001, optic)

	_tube(parent, Vector3(0.17, -0.21, 0.15), Vector3(0.038, -0.097, -0.14), 0.064, 0.046, fabric)
	_oval(parent, Vector3(0.039, -0.085, -0.176), Vector3(0.080, 0.099, 0.115), glove).rotation.x = 0.13
	_tube(parent, Vector3(-0.23, -0.29, 0.03), Vector3(-0.047, -0.071, -0.51), 0.068, 0.048, fabric)
	_oval(parent, Vector3(-0.046, -0.033, -0.54), Vector3(0.087, 0.068, 0.135), glove).rotation.z = 0.27
	bevel(parent, Vector3(-0.101, -0.071, -0.44), Vector3(0.046, 0.018, 0.040), 0.005, accent).rotation.z = 0.51

	var flash := _oval(parent, Vector3(0, 0.025, -0.96), Vector3(0.10, 0.085, 0.22), material(Color("#ffb455"), true))
	flash.visible = false
	return flash


static func operative(parent: Node3D, player_team := false) -> Array[Node3D]:
	var armor := material(Color("#485a54") if player_team else Color("#73574a"), false, 0.77, 0.08)
	var plate := material(Color("#667970") if player_team else Color("#a4805e"), false, 0.58, 0.21)
	var joints := material(Color("#383d38"), false, 0.89)
	var steel := material(Color("#39413f"), false, 0.43, 0.53)
	var lens := material(Color("#51645d"), false, 0.15, 0.51)
	var accent := material(Color("#a6c6ab") if player_team else Color("#dd9c56"), false, 0.74)

	# Torso & tactical chest rig
	_oval(parent, Vector3(0, 1.07, 0.006), Vector3(0.47, 0.64, 0.37), armor)
	bevel(parent, Vector3(0, 1.14, -0.123), Vector3(0.37, 0.34, 0.17), 0.045, plate)
	bevel(parent, Vector3(0, 1.16, 0.132), Vector3(0.27, 0.36, 0.093), 0.034, joints)
	for side in [-1.0, 1.0]:
		bevel(parent, Vector3(side * 0.121, 1.30, -0.074), Vector3(0.064, 0.17, 0.20), 0.020, joints)
	for pouch in [-1.0, 0.0, 1.0]:
		bevel(parent, Vector3(pouch * 0.095, 1.016, -0.205), Vector3(0.079, 0.138, 0.077), 0.016, joints)
		bevel(parent, Vector3(pouch * 0.095, 1.064, -0.245), Vector3(0.071, 0.022, 0.008), 0.003, plate)
	# Belt & waist
	bevel(parent, Vector3(0, 0.80, 0), Vector3(0.392, 0.12, 0.28), 0.038, joints)
	bevel(parent, Vector3(0, 0.81, -0.145), Vector3(0.10, 0.054, 0.022), 0.008, steel)

	# Helmet, headset & tactical visor
	var head := Node3D.new()
	head.position = Vector3(0, 1.40, 0)
	parent.add_child(head)
	_oval(head, Vector3(0, 0.10, 0), Vector3(0.245, 0.275, 0.256), joints)
	_oval(head, Vector3(0, 0.175, 0.012), Vector3(0.306, 0.185, 0.307), plate)
	bevel(head, Vector3(0, 0.137, -0.136), Vector3(0.234, 0.074, 0.069), 0.013, steel)
	bevel(head, Vector3(0, 0.141, -0.169), Vector3(0.197, 0.046, 0.017), 0.006, lens)
	bevel(head, Vector3(0, 0.074, -0.129), Vector3(0.144, 0.090, 0.095), 0.018, joints)
	for side in [-1.0, 1.0]:
		bevel(head, Vector3(side * 0.14, 0.113, -0.003), Vector3(0.048, 0.108, 0.104), 0.019, steel)

	var limbs: Array[Node3D] = []
	for side in [-1, 1]:
		var leg := Node3D.new()
		parent.add_child(leg)
		leg.position = Vector3(side * 0.125, 0.78, 0.0)
		_tube(leg, Vector3(0, -0.03, 0), Vector3(0, -0.35, -0.012), 0.098, 0.076, armor)
		_tube(leg, Vector3(0, -0.35, -0.012), Vector3(0, -0.69, 0.016), 0.080, 0.059, joints)
		bevel(leg, Vector3(0, -0.34, -0.076), Vector3(0.122, 0.139, 0.071), 0.025, plate)
		bevel(leg, Vector3(0, -0.700, -0.046), Vector3(0.148, 0.142, 0.273), 0.026, steel)
		limbs.append(leg)

	# Right arm + carried rifle for bots
	var r_arm := Node3D.new()
	parent.add_child(r_arm)
	r_arm.position = Vector3(0.30, 1.26, -0.02)
	_oval(r_arm, Vector3(-0.015, -0.07, -0.022), Vector3(0.184, 0.198, 0.198), plate)
	_tube(r_arm, Vector3(-0.013, -0.05, 0), Vector3(0, -0.224, -0.113), 0.087, 0.066, armor)
	_tube(r_arm, Vector3(0, -0.224, -0.113), Vector3(-0.032, -0.214, -0.33), 0.067, 0.047, joints)
	bevel(r_arm, Vector3(0.073, -0.098, -0.022), Vector3(0.012, 0.056, 0.086), 0.003, accent)
	if not player_team:
		bevel(r_arm, Vector3(-0.04, -0.20, -0.42), Vector3(0.060, 0.083, 0.39), 0.012, steel)
		_tube(r_arm, Vector3(-0.04, -0.17, -0.57), Vector3(-0.04, -0.17, -0.77), 0.019, 0.014, steel)
		bevel(r_arm, Vector3(-0.025, -0.27, -0.44), Vector3(0.037, 0.14, 0.066), 0.008, joints).rotation.z = -0.20
	limbs.append(r_arm)

	# Left arm
	var l_arm := Node3D.new()
	parent.add_child(l_arm)
	l_arm.position = Vector3(-0.30, 1.26, -0.02)
	_oval(l_arm, Vector3(0.014, -0.07, 0), Vector3(0.184, 0.198, 0.192), plate)
	_tube(l_arm, Vector3(0, -0.06, 0), Vector3(-0.013, -0.263, -0.046), 0.083, 0.065, armor)
	_tube(l_arm, Vector3(-0.013, -0.263, -0.046), Vector3(0.001, -0.41, -0.125), 0.062, 0.044, joints)
	limbs.append(l_arm)
	limbs.append(head)
	return limbs
