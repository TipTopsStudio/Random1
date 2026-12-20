extends RefCounted
# Original aircraft, drones, crate and dog for the killstreaks, built from code.
# Every model is in metres and points its nose along -Z.

static var cache := {}
static var paints := {}


static func paint(key: String) -> StandardMaterial3D:
	if paints.has(key):
		return paints[key]
	var spec: Array = {
		"slate": [Color("4b5560"), 0.35, 0.5], "ink": [Color("1d232b"), 0.45, 0.42],
		"sand": [Color("a08a63"), 0.15, 0.7], "moss": [Color("556048"), 0.15, 0.68],
		"teal": [Color("1f6f78"), 0.3, 0.42], "orange": [Color("e2702a"), 0.1, 0.5],
		"steel": [Color("8d969e"), 0.8, 0.32], "glass": [Color("10222c"), 0.7, 0.08],
		"rubber": [Color("15161a"), 0.0, 0.9], "coat": [Color("5c4632"), 0.0, 0.95],
		"coat_dark": [Color("221b17"), 0.0, 0.95], "cloth": [Color("e6e2d6"), 0.0, 0.95],
		"lamp": [Color("ffb053"), 0.0, 0.4], "vest": [Color("2d3b36"), 0.0, 0.85],
	}[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = spec[0]
	m.metallic = spec[1]
	m.roughness = spec[2]
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if key == "lamp":
		m.emission_enabled = true
		m.emission = spec[0]
		m.emission_energy_multiplier = 3.0
	elif key not in ["glass", "steel"]: # worn paint
		var noise := FastNoiseLite.new()
		noise.seed = hash(key)
		noise.frequency = 0.035
		noise.fractal_octaves = 4
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.72, 0.72, 0.72))
		ramp.set_color(1, Color.WHITE)
		var tex := NoiseTexture2D.new()
		tex.width = 256
		tex.height = 256
		tex.seamless = true
		tex.noise = noise
		tex.color_ramp = ramp
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * (1.6 if key.begins_with("coat") else 0.35)
	paints[key] = m
	return m


static func _skin(parent: Node3D, rings: Array, key: String) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = rings[0].size()
	for ring in rings:
		for p in ring:
			st.add_vertex(p)
	for r in rings.size() - 1:
		for i in n:
			var a := r * n + i
			var b := r * n + (i + 1) % n
			for v in [a, b, a + n, b, b + n, a + n]:
				st.add_index(v)
	for r in [0, rings.size() - 1]:
		for i in range(1, n - 1):
			for v in [r * n, r * n + i, r * n + i + 1]:
				st.add_index(v)
	st.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	mesh.material_override = paint(key)
	parent.add_child(mesh)
	return mesh


# rings: [z, centre y, half width, half height, squareness (2 = ellipse)]
static func hull(parent: Node3D, rings: Array, key: String, x := 0.0) -> MeshInstance3D:
	var out := []
	for r in rings:
		var ring := []
		for i in 24:
			var a := TAU * i / 24.0
			var e := 2.0 / float(r[4])
			ring.append(Vector3(x + signf(cos(a)) * pow(absf(cos(a)), e) * r[2], r[1] + signf(sin(a)) * pow(absf(sin(a)), e) * r[3], r[0]))
		out.append(ring)
	return _skin(parent, out, key)


# A flat tapered surface from root to tip. up is its thickness direction.
static func fin(parent: Node3D, root: Vector3, tip: Vector3, root_chord: float, tip_chord: float, thick: float, key: String, up := Vector3.UP) -> MeshInstance3D:
	var out := []
	for s in [[root, root_chord, thick], [tip, tip_chord, thick * 0.4]]:
		var ring := []
		for p in [[-0.5, 0.0], [-0.3, 0.5], [0.1, 0.45], [0.5, 0.0], [0.1, -0.35], [-0.3, -0.4]]:
			ring.append(s[0] + Vector3(0, 0, p[0] * s[1]) + up * p[1] * s[2])
		out.append(ring)
	return _skin(parent, out, key)


static func box(parent: Node3D, at: Vector3, size: Vector3, key: String) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.material_override = paint(key)
	mesh.position = at
	parent.add_child(mesh)
	return mesh


static func tube(parent: Node3D, from: Vector3, to: Vector3, radius: float, key: String, end := -1.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.bottom_radius = radius
	shape.top_radius = radius if end < 0.0 else end
	shape.height = from.distance_to(to)
	shape.radial_segments = 14
	mesh.mesh = shape
	mesh.material_override = paint(key)
	var y := (to - from).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized()
	mesh.transform = Transform3D(Basis(x, y, x.cross(y)), (from + to) * 0.5)
	parent.add_child(mesh)
	return mesh


static func rotor(parent: Node3D, at: Vector3, radius: float, blades: int, chord: float, name := "Rotor") -> Node3D:
	var hub := Node3D.new()
	hub.name = name
	hub.position = at
	parent.add_child(hub)
	tube(hub, Vector3(0, -0.14, 0), Vector3(0, 0.14, 0), chord * 0.9, "steel")
	for i in blades:
		var arm := Node3D.new()
		arm.rotation.y = TAU * i / blades
		hub.add_child(arm)
		fin(arm, Vector3(0.15, 0, 0), Vector3(radius, -0.06, 0), chord, chord * 0.75, 0.05, "ink")
	return hub


static func make(key: String) -> Node3D:
	if not cache.has(key):
		var root := Node3D.new()
		root.name = key.capitalize().replace(" ", "")
		match key:
			"attack": _attack(root)
			"escort": _escort(root)
			"lifter": _lifter(root)
			"jammer": _jammer(root)
			"recon": _recon(root)
			"strafer": _strafer(root)
			"watcher": _watcher(root)
			"wasp": _wasp(root)
			"lance": _lance(root)
			"crate": _crate(root)
			"dog": _dog(root)
		_own(root, root)
		var packed := PackedScene.new()
		packed.pack(root)
		root.free()
		cache[key] = packed
	return cache[key].instantiate()


static func _own(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		_own(child, root)


# Twin-boom attack helicopter with a shrouded tail fan between the booms.
static func _attack(r: Node3D) -> void:
	hull(r, [[-4.9, -0.35, 0.12, 0.1, 2.0], [-4.3, -0.3, 0.45, 0.4, 2.4], [-3.0, -0.1, 0.68, 0.72, 2.8], [-1.2, 0.1, 0.82, 0.95, 3.2], [0.8, 0.15, 0.85, 0.95, 3.2], [2.1, 0.2, 0.5, 0.6, 2.6], [2.7, 0.25, 0.15, 0.2, 2.0]], "moss")
	hull(r, [[-3.7, 0.2, 0.1, 0.08, 2.0], [-3.0, 0.5, 0.4, 0.34, 2.2], [-2.0, 0.85, 0.48, 0.42, 2.2], [-0.9, 1.0, 0.4, 0.3, 2.2], [-0.4, 1.0, 0.12, 0.1, 2.0]], "glass")
	hull(r, [[-0.9, 1.15, 0.2, 0.15, 2.4], [0.0, 1.3, 0.5, 0.35, 3.0], [1.6, 1.2, 0.42, 0.3, 3.0], [2.4, 1.0, 0.15, 0.12, 2.0]], "ink")
	for s in [-1.0, 1.0]:
		fin(r, Vector3(s * 0.7, 0.0, 0.1), Vector3(s * 2.5, -0.25, 0.4), 1.5, 0.9, 0.16, "moss")
		hull(r, [[-0.6, -0.5, 0.3, 0.3, 2.2], [1.1, -0.5, 0.3, 0.3, 2.2]], "ink", s * 1.75)
		hull(r, [[-0.2, -0.15, 0.1, 0.1, 2.0], [0.4, -0.1, 0.22, 0.22, 2.2], [3.4, 0.35, 0.16, 0.2, 2.4], [7.0, 0.75, 0.08, 0.14, 2.2]], "moss", s * 1.15)
		fin(r, Vector3(s * 1.15, 0.6, 6.6), Vector3(s * 1.35, 2.1, 7.2), 1.3, 0.7, 0.1, "moss", Vector3.RIGHT)
		tube(r, Vector3(s * 0.75, -0.7, -1.2), Vector3(s * 1.05, -1.4, -1.1), 0.07, "steel")
		tube(r, Vector3(s * 1.05, -1.5, -2.2), Vector3(s * 1.05, -1.5, 1.0), 0.07, "steel")
		tube(r, Vector3(s * 0.75, -0.6, 0.6), Vector3(s * 1.05, -1.5, 0.5), 0.07, "steel")
	fin(r, Vector3(-1.25, 1.3, 6.9), Vector3(1.25, 1.3, 6.9), 0.8, 0.8, 0.1, "moss")
	var gun := Node3D.new()
	gun.name = "Gun"
	gun.position = Vector3(0, -0.85, -3.4)
	r.add_child(gun)
	hull(gun, [[-0.25, 0, 0.24, 0.2, 2.2], [0.35, 0, 0.24, 0.2, 2.2]], "ink")
	for x in [-0.09, 0.09]:
		tube(gun, Vector3(x, -0.05, -0.2), Vector3(x, -0.05, -1.4), 0.045, "steel")
	rotor(r, Vector3(0, 1.95, 0.4), 6.2, 5, 0.42)
	tube(r, Vector3(0, 1.3, 0.4), Vector3(0, 1.95, 0.4), 0.16, "steel")


# Small round escort with two stacked rotors and a gun ring.
static func _escort(r: Node3D) -> void:
	hull(r, [[-1.9, 0, 0.2, 0.2, 2.0], [-1.5, 0, 0.75, 0.72, 2.1], [-0.6, 0.05, 1.02, 0.98, 2.2], [0.5, 0.1, 0.95, 0.9, 2.3], [1.5, 0.2, 0.4, 0.42, 2.2], [3.6, 0.35, 0.12, 0.14, 2.0]], "ink")
	hull(r, [[-2.0, 0.0, 0.12, 0.1, 2.0], [-1.62, 0.1, 0.62, 0.55, 2.1], [-0.8, 0.28, 0.9, 0.72, 2.2], [-0.1, 0.4, 0.75, 0.55, 2.2]], "glass")
	fin(r, Vector3(0, 0.3, 3.3), Vector3(0, 1.4, 3.8), 0.9, 0.5, 0.08, "teal", Vector3.RIGHT)
	fin(r, Vector3(-1.0, 0.4, 3.3), Vector3(1.0, 0.4, 3.3), 0.5, 0.5, 0.06, "teal")
	for s in [-1.0, 1.0]:
		tube(r, Vector3(s * 0.8, -0.25, -0.3), Vector3(s * 1.45, -0.35, -0.3), 0.08, "steel")
		hull(r, [[-0.7, -0.4, 0.16, 0.16, 2.2], [0.35, -0.4, 0.18, 0.18, 2.2]], "teal", s * 1.5)
		for a in 4:
			var o := Vector2.from_angle(TAU * a / 4.0) * 0.07
			tube(r, Vector3(s * 1.5 + o.x, -0.4 + o.y, -0.6), Vector3(s * 1.5 + o.x, -0.4 + o.y, -1.45), 0.03, "steel")
		tube(r, Vector3(s * 0.8, -1.35, -1.5), Vector3(s * 0.8, -1.35, 1.1), 0.05, "steel")
		for z in [-0.8, 0.5]:
			tube(r, Vector3(s * 0.55, -0.7, z), Vector3(s * 0.8, -1.35, z), 0.04, "steel")
	tube(r, Vector3(0, 0.8, 0), Vector3(0, 1.95, 0), 0.1, "steel")
	rotor(r, Vector3(0, 1.4, 0), 3.5, 3, 0.26)
	rotor(r, Vector3(0, 1.9, 0), 3.5, 3, 0.26, "Rotor2")


# Cargo drone: four ducted fans round a flat frame.
static func _lifter(r: Node3D) -> void:
	hull(r, [[-2.4, 0, 0.3, 0.15, 3.0], [-1.9, 0, 0.95, 0.4, 4.0], [1.9, 0, 0.95, 0.4, 4.0], [2.4, 0, 0.3, 0.15, 3.0]], "sand")
	box(r, Vector3(0, 0.42, 0), Vector3(1.1, 0.12, 2.6), "ink")
	for p in [Vector3(-2.5, 0.1, -2.1), Vector3(2.5, 0.1, -2.1), Vector3(-2.5, 0.1, 2.1), Vector3(2.5, 0.1, 2.1)]:
		tube(r, Vector3(signf(p.x) * 0.7, 0, p.z * 0.6), p, 0.12, "steel")
		var ring := MeshInstance3D.new()
		ring.mesh = TorusMesh.new()
		ring.mesh.inner_radius = 1.25
		ring.mesh.outer_radius = 1.5
		ring.material_override = paint("orange")
		ring.position = p
		r.add_child(ring)
		rotor(r, p, 1.22, 4, 0.2, "Rotor" + str(r.get_child_count()))
	box(r, Vector3(0, 0.0, -2.42), Vector3(0.5, 0.08, 0.06), "lamp")


# Jammer: long straight wing, pusher fan and a big antenna ring on its back.
static func _jammer(r: Node3D) -> void:
	hull(r, [[-3.6, 0, 0.1, 0.1, 2.0], [-3.0, 0.05, 0.42, 0.42, 2.2], [-1.0, 0.1, 0.55, 0.5, 2.4], [1.8, 0.1, 0.42, 0.42, 2.4], [2.7, 0.1, 0.2, 0.2, 2.0]], "slate")
	for s in [-1.0, 1.0]:
		fin(r, Vector3(s * 0.3, 0.2, -0.2), Vector3(s * 6.6, 0.6, 0.3), 1.2, 0.55, 0.16, "slate")
		hull(r, [[-1.0, 0.2, 0.08, 0.08, 2.0], [-0.6, 0.2, 0.2, 0.2, 2.0], [1.0, 0.2, 0.2, 0.2, 2.0], [1.5, 0.2, 0.06, 0.06, 2.0]], "teal", s * 3.2)
		tube(r, Vector3(s * 1.5, 0.3, 0.2), Vector3(s * 1.5, 0.3, 4.2), 0.09, "slate")
		fin(r, Vector3(s * 1.5, 0.3, 4.0), Vector3(s * 0.2, 1.7, 4.3), 0.9, 0.7, 0.09, "teal")
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = TorusMesh.new()
	ring.mesh.inner_radius = 1.05
	ring.mesh.outer_radius = 1.3
	ring.material_override = paint("teal")
	ring.position = Vector3(0, 1.1, -0.2)
	r.add_child(ring)
	box(ring, Vector3.ZERO, Vector3(2.2, 0.1, 0.22), "steel")
	tube(r, Vector3(0, 0.4, -0.2), Vector3(0, 1.1, -0.2), 0.12, "steel")
	var fan := Node3D.new()
	fan.position = Vector3(0, 0.1, 2.8)
	fan.rotation.x = PI * 0.5
	r.add_child(fan)
	rotor(fan, Vector3.ZERO, 0.9, 3, 0.18)


# Recon jet: one thin arrow of a wing, canards and a single buried engine.
static func _recon(r: Node3D) -> void:
	hull(r, [[-8.0, 0, 0.04, 0.04, 2.0], [-6.0, 0.02, 0.36, 0.26, 2.0], [-2.0, 0.1, 0.72, 0.46, 2.2], [3.0, 0.1, 0.95, 0.5, 2.6], [5.6, 0.05, 0.62, 0.36, 2.8]], "slate")
	hull(r, [[-5.6, 0.2, 0.05, 0.04, 2.0], [-4.8, 0.36, 0.26, 0.2, 2.0], [-3.4, 0.45, 0.3, 0.2, 2.0], [-2.4, 0.46, 0.06, 0.05, 2.0]], "glass")
	for s in [-1.0, 1.0]:
		fin(r, Vector3(s * 0.5, 0.05, 1.6), Vector3(s * 5.2, -0.1, 5.4), 6.4, 1.0, 0.24, "slate")
		fin(r, Vector3(s * 0.3, 0.12, -4.2), Vector3(s * 1.9, 0.2, -3.5), 1.1, 0.4, 0.08, "orange")
		fin(r, Vector3(s * 3.0, 0.0, 4.6), Vector3(s * 3.5, 1.7, 5.7), 1.7, 0.8, 0.1, "orange", Vector3.RIGHT)
	hull(r, [[5.5, 0.05, 0.5, 0.28, 2.8], [5.75, 0.05, 0.44, 0.24, 2.8]], "lamp")


# Strafing jet: forward-swept wing, engines under it and one large gun.
static func _strafer(r: Node3D) -> void:
	hull(r, [[-6.0, -0.1, 0.2, 0.2, 2.0], [-5.2, -0.05, 0.55, 0.55, 2.2], [-2.8, 0.1, 0.78, 0.85, 2.6], [1.5, 0.1, 0.8, 0.8, 2.8], [5.0, 0.3, 0.35, 0.4, 2.2], [6.2, 0.4, 0.08, 0.1, 2.0]], "sand")
	hull(r, [[-4.7, 0.45, 0.06, 0.05, 2.0], [-4.0, 0.75, 0.38, 0.35, 2.1], [-2.8, 0.95, 0.42, 0.36, 2.1], [-1.6, 0.9, 0.08, 0.08, 2.0]], "glass")
	tube(r, Vector3(0, -0.35, -5.4), Vector3(0, -0.35, -7.0), 0.17, "ink")
	for s in [-1.0, 1.0]:
		fin(r, Vector3(s * 0.6, 0.1, 1.2), Vector3(s * 6.2, 0.35, -0.6), 2.8, 1.2, 0.28, "sand")
		hull(r, [[-1.6, -0.55, 0.42, 0.42, 2.0], [-1.2, -0.55, 0.52, 0.52, 2.0], [1.8, -0.5, 0.48, 0.48, 2.0], [2.8, -0.45, 0.28, 0.28, 2.0]], "ink", s * 2.2)
		fin(r, Vector3(s * 0.3, 0.5, 5.2), Vector3(s * 2.0, 1.9, 5.9), 1.6, 0.8, 0.12, "orange")
		for x in [3.4, 4.2, 5.0]:
			hull(r, [[-1.6, -0.15, 0.02, 0.02, 2.0], [-1.2, -0.15, 0.12, 0.12, 2.0], [0.8, -0.15, 0.12, 0.12, 2.0]], "steel", s * x)


# High watcher: a thick crescent wing with a camera ball underneath.
static func _watcher(r: Node3D) -> void:
	hull(r, [[-2.6, 0, 0.2, 0.1, 2.0], [-1.6, 0.05, 1.1, 0.5, 2.2], [0.6, 0.1, 1.3, 0.6, 2.4], [2.0, 0.05, 0.7, 0.3, 2.4]], "ink")
	for s in [-1.0, 1.0]:
		fin(r, Vector3(s * 0.9, 0.05, -0.1), Vector3(s * 4.6, 0.25, 1.6), 3.4, 2.0, 0.5, "ink")
		fin(r, Vector3(s * 4.5, 0.25, 1.6), Vector3(s * 7.0, 0.9, 4.0), 2.0, 0.6, 0.2, "teal")
		hull(r, [[-1.4, 0.55, 0.3, 0.16, 3.0], [0.8, 0.5, 0.32, 0.16, 3.0]], "rubber", s * 0.9)
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	ball.mesh.radius = 0.42
	ball.mesh.height = 0.84
	ball.material_override = paint("glass")
	ball.position = Vector3(0, -0.5, -1.0)
	r.add_child(ball)


# Hand-thrown hunting drone: striped body, four stub wings folding from the middle.
static func _wasp(r: Node3D) -> void:
	hull(r, [[-0.42, 0, 0.01, 0.01, 2.0], [-0.34, 0, 0.05, 0.05, 2.0], [-0.1, 0, 0.075, 0.07, 2.2], [0.25, 0, 0.06, 0.055, 2.2], [0.42, 0, 0.02, 0.02, 2.0]], "ink")
	for z in [-0.18, 0.0, 0.18]:
		hull(r, [[z, 0, 0.078, 0.074, 2.2], [z + 0.06, 0, 0.076, 0.072, 2.2]], "orange")
	for s in [-1.0, 1.0]:
		fin(r, Vector3(s * 0.05, 0.02, -0.08), Vector3(s * 0.5, 0.06, 0.02), 0.16, 0.09, 0.02, "steel")
		fin(r, Vector3(s * 0.03, 0.02, 0.32), Vector3(s * 0.22, 0.16, 0.4), 0.12, 0.07, 0.015, "steel")
	box(r, Vector3(0, 0.03, -0.36), Vector3(0.05, 0.02, 0.02), "lamp")


static func _lance(r: Node3D) -> void:
	hull(r, [[-1.4, 0, 0.02, 0.02, 2.0], [-1.1, 0, 0.13, 0.13, 2.0], [-0.7, 0, 0.17, 0.17, 2.0], [1.1, 0, 0.17, 0.17, 2.0], [1.3, 0, 0.12, 0.12, 2.0]], "slate")
	hull(r, [[-0.6, 0, 0.176, 0.176, 2.0], [-0.4, 0, 0.176, 0.176, 2.0]], "orange")
	for i in 3:
		var d := Vector2.from_angle(TAU * i / 3.0 + PI * 0.5)
		fin(r, Vector3(d.x, d.y, 0) * 0.14 + Vector3(0, 0, 0.8), Vector3(d.x, d.y, 0) * 0.6 + Vector3(0, 0, 1.15), 0.7, 0.3, 0.03, "ink", Vector3(-d.y, d.x, 0))


static func _crate(r: Node3D) -> void:
	box(r, Vector3(0, 0.45, 0), Vector3(1.3, 0.78, 0.9), "teal")
	for y in [0.08, 0.82]:
		box(r, Vector3(0, y, 0), Vector3(1.4, 0.12, 1.0), "ink")
	for x in [-0.45, 0.45]:
		box(r, Vector3(x, 0.45, 0), Vector3(0.1, 0.84, 0.96), "orange")
	for z in [-0.46, 0.46]:
		box(r, Vector3(0, 0.5, z), Vector3(0.22, 0.16, 0.05), "steel")
	box(r, Vector3(0, 0.9, 0), Vector3(0.18, 0.05, 0.18), "lamp")
	var chute := Node3D.new()
	chute.name = "Chute"
	r.add_child(chute)
	var rings := []
	for i in 6:
		var a := PI * 0.5 * i / 5.0
		var ring := []
		for k in 24:
			var b := TAU * k / 24.0
			var bulge := 1.0 + 0.04 * cos(b * 8.0)
			ring.append(Vector3(cos(b) * 1.9 * maxf(cos(a), 0.05) * bulge, 3.4 + sin(a) * 1.1, sin(b) * 1.9 * maxf(cos(a), 0.05) * bulge))
		rings.append(ring)
	_skin(chute, rings, "orange")
	for k in 8:
		var b := TAU * k / 8.0
		tube(chute, Vector3(0, 0.9, 0), Vector3(cos(b) * 1.88, 3.42, sin(b) * 1.88), 0.012, "cloth")


# A guard dog. Legs, neck and tail are separate so they can be moved.
static func _dog(r: Node3D) -> void:
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = 0.52
	r.add_child(body)
	hull(body, [[-0.4, 0.04, 0.05, 0.07, 2.0], [-0.32, 0.02, 0.12, 0.17, 2.0], [-0.1, -0.01, 0.14, 0.18, 2.0], [0.15, 0.02, 0.12, 0.14, 2.0], [0.34, 0.03, 0.12, 0.14, 2.0], [0.44, 0.03, 0.05, 0.07, 2.0]], "coat")
	hull(body, [[-0.27, 0.05, 0.135, 0.17, 2.0], [-0.05, 0.035, 0.148, 0.175, 2.0], [0.06, 0.04, 0.14, 0.16, 2.0]], "vest")
	var neck := Node3D.new()
	neck.name = "Neck"
	neck.position = Vector3(0, 0.1, -0.32)
	body.add_child(neck)
	hull(neck, [[0.08, -0.05, 0.1, 0.12, 2.0], [-0.08, 0.1, 0.085, 0.1, 2.0], [-0.16, 0.19, 0.08, 0.085, 2.0]], "coat_dark")
	hull(neck, [[-0.1, 0.2, 0.05, 0.06, 2.0], [-0.17, 0.21, 0.085, 0.08, 2.0], [-0.26, 0.19, 0.07, 0.065, 2.2], [-0.32, 0.165, 0.042, 0.042, 2.4], [-0.43, 0.15, 0.032, 0.032, 2.4], [-0.45, 0.15, 0.012, 0.014, 2.0]], "coat")
	box(neck, Vector3(0, 0.172, -0.445), Vector3(0.032, 0.024, 0.024), "rubber")
	for s in [-1.0, 1.0]:
		fin(neck, Vector3(s * 0.045, 0.26, -0.14), Vector3(s * 0.062, 0.38, -0.15), 0.07, 0.015, 0.03, "coat_dark", Vector3.RIGHT)
		box(neck, Vector3(s * 0.048, 0.215, -0.272), Vector3(0.014, 0.014, 0.014), "rubber")
	var jaw := Node3D.new()
	jaw.name = "Jaw"
	jaw.position = Vector3(0, 0.13, -0.25)
	neck.add_child(jaw)
	hull(jaw, [[0.0, 0, 0.04, 0.018, 2.4], [-0.16, 0.0, 0.022, 0.012, 2.4]], "coat_dark")
	for leg in [["FL", -0.09, -0.24, 0.0], ["FR", 0.09, -0.24, 0.0], ["BL", -0.09, 0.3, 0.07], ["BR", 0.09, 0.3, 0.07]]:
		var hip := Node3D.new()
		hip.name = leg[0]
		hip.position = Vector3(leg[1], -0.04, leg[2])
		body.add_child(hip)
		var wide: float = 0.075 if leg[3] > 0.0 else 0.055
		tube(hip, Vector3(0, 0.06, 0), Vector3(0, -0.22, leg[3] * 0.3), wide, "coat", 0.036)
		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position = Vector3(0, -0.22, leg[3] * 0.3)
		hip.add_child(knee)
		tube(knee, Vector3.ZERO, Vector3(0, -0.23, 0), 0.034, "coat", 0.024)
		hull(knee, [[0.03, -0.24, 0.03, 0.02, 2.4], [-0.06, -0.245, 0.032, 0.018, 2.4]], "coat_dark")
	var tail := Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0, 0.08, 0.42)
	body.add_child(tail)
	tube(tail, Vector3.ZERO, Vector3(0, -0.16, 0.2), 0.045, "coat_dark", 0.05)
	tube(tail, Vector3(0, -0.16, 0.2), Vector3(0, -0.2, 0.38), 0.05, "coat_dark", 0.01)


# Trot or gallop. phase advances with the distance run, bite goes 0 to 1.
static func pose_dog(dog: Node3D, phase: float, speed: float, bite := 0.0) -> void:
	var body: Node3D = dog.get_node("Body")
	var swing := clampf(speed / 7.0, 0.0, 1.0)
	for leg in [["FL", 0.0], ["FR", 0.6], ["BL", PI], ["BR", PI + 0.6]]:
		var hip: Node3D = body.get_node(leg[0])
		hip.rotation.x = sin(phase + leg[1]) * 0.85 * swing
		hip.get_node("Knee").rotation.x = -maxf(0.0, cos(phase + leg[1])) * 1.1 * swing
	body.position.y = 0.52 + absf(sin(phase)) * 0.07 * swing + bite * 0.18
	body.rotation.x = sin(phase) * 0.12 * swing + bite * 0.5
	body.get_node("Neck").rotation.x = -sin(phase) * 0.1 * swing - bite * 0.25
	body.get_node("Neck/Jaw").rotation.x = -0.12 * swing - bite * 0.7
	body.get_node("Tail").rotation.y = sin(phase * 0.5) * 0.3


static func spin(node: Node3D, delta: float) -> void:
	for hub in node.find_children("Rotor*", "Node3D", true, false):
		hub.rotation.y = wrapf(hub.rotation.y + delta * (-27.0 if hub.name == "Rotor2" else 27.0), 0.0, TAU)
	var ring := node.get_node_or_null("Ring")
	if ring:
		ring.rotation.y += delta * 2.0
