extends RefCounted
# Follows one bullet through walls and people. It only reports what was passed; walk.gd does the damage, sounds and holes.

# How much wall each kind of gun gets through, in metres of wood or siding, and the force left after each person.
const POWER := {
	"SNIPER RIFLE": [1.5, 1.0], "LIGHT MACHINE GUN": [1.2, 0.9], "ASSAULT RIFLE": [0.9, 0.85],
	"SUBMACHINE GUN": [0.6, 0.75], "HANDGUN": [0.6, 0.75], "MACHINE PISTOL": [0.5, 0.7], "SHOTGUN": [0.35, 0.6],
}
const FMJ := 1.7
const PERSON := 0.12 # wall power a body takes
const SHEET := 0.04 # thickness of a surface with nothing behind it
const WEAKEST := 0.4 # force left when the last of the power went into walls

# One metre of these counts as this many metres of wood. Nothing gets through the ground.
const SOFT := 1.0
const METAL := 2.5
const STONE := 5.0
const SOLID := 1000.0
const KINDS := [
	[0.0, ["decal", "puddle", "splatter", "blast_round", "wire_fence", "global_wire", "foliage", "clothes", "flag", "curtain", "chainlink", "gobo"]],
	[SOFT, ["roof", "window", "glass", "stucco", "cardboard", "carpet", "office_wall"]],
	[SOLID, ["_ter_", "ground", "dirt", "asphalt", "sidewalk", "curb", "rock", "manhole", "sandbag"]],
	[STONE, ["concrete", "brick", "stone", "cement", "statue"]],
	[METAL, ["metal", "veh_", "steel", "iron", "stove", "fridge", "refrigerator", "ac_unit", "transformer", "tiara", "jeep", "bus_", "trailer",
		"garage_door", "filing_cabinet", "trashcan", "mailbox", "chrome", "tire", "pipes", "wreck", "lampost", "car_"]],
]


# What a bullet loses on a surface with this name.
static func hardness(title: String) -> float:
	title = title.to_lower()
	if title.begins_with("*") and "(" in title: # a blend is as hard as what is under it
		title = title.get_slice("(", 1).get_slice(":", 0)
	for kind in KINDS:
		for word in kind[1]:
			if word in title: return kind[0]
	return SOFT


static func power(cat: String, full_metal: bool) -> Array:
	var row: Array = POWER.get(cat, POWER.HANDGUN)
	return [row[0] * (FMJ if full_metal else 1.0), row[1]]


# Remember what every triangle of a level mesh is made of.
static func learn(shape: ConcavePolygonShape3D, mesh: Mesh, title: String) -> void:
	if shape.has_meta("wall"): return
	var ends := PackedInt32Array()
	var hard := PackedFloat32Array()
	var count := 0
	for i in mesh.get_surface_count():
		var indexed: int = mesh.surface_get_array_index_len(i)
		count += (indexed if indexed > 0 else mesh.surface_get_array_len(i)) / 3
		var mat := mesh.surface_get_material(i)
		ends.append(count)
		var named := mat.resource_name if mat else ""
		hard.append(hardness(named if named.begins_with("wc/") or named.begins_with("*") else named + " " + title))
	shape.set_meta("wall", {"faces": shape.get_faces(), "ends": ends, "hard": hard})


# Everything the bullet meets, in order: kind is "person", "glass", "in" or "out", with the force it has there.
# skip are bodies it ignores. strength comes from power().
static func follow(space: PhysicsDirectSpaceState3D, start: Vector3, dir: Vector3, length: float, people: int, glass: int, skip: Array[RID], strength: Array) -> Array:
	var met := _people(space, start, dir, length, people | glass, glass, skip)
	var out := []
	var faces := [] # walls ahead, read as far as needed
	var left: float = strength[0]
	var body := 1.0
	var walls := 0.0 # power spent on walls, which is what weakens the bullet
	var at := 0
	var last := -1.0
	while left > 0.0:
		while at >= faces.size():
			if not _next(space, start, dir, length, skip, faces): break
		var wall: Dictionary = faces[at] if at < faces.size() else {}
		while not met.is_empty() and (wall.is_empty() or met[0].dist <= wall.dist) and left > 0.0:
			var one: Dictionary = met.pop_front()
			one.force = _force(walls, strength[0]) * body
			out.append(one)
			if one.kind == "person":
				left -= PERSON
				body *= strength[1]
		if wall.is_empty() or left <= 0.0: break
		at += 1
		if wall.hard == 0.0: continue # leaves, wire and stains
		wall.force = _force(walls, strength[0]) * body
		if wall.front or wall.solid:
			wall.kind = "in"
			if wall.dist - last > 0.02: out.append(wall)
			if wall.hard >= SOLID: break
			var depth := _depth(space, start, dir, length, skip, faces, at - 1)
			left -= maxf(depth, SHEET) * wall.hard
			walls += maxf(depth, SHEET) * wall.hard
			if left <= 0.0: break
			if wall.solid: faces.resize(at) # other things may stand inside it
			if depth > 0.0:
				var back: Dictionary = faces[at] if not wall.solid else {"position": wall.position + dir * depth, "normal": dir, "collider": wall.collider, "dist": wall.dist + depth}
				if not wall.solid:
					for i in range(at, faces.size()):
						if faces[i].collider == wall.collider and faces[i].hard > 0.0 and faces[i].dist - wall.dist > 0.004:
							back = faces[i]
							back.paid = true
							break
				var leave := back.duplicate()
				leave.kind = "out"
				leave.normal = back.normal if back.normal.dot(dir) > 0 else -back.normal
				leave.force = _force(walls, strength[0]) * body
				out.append(leave)
		elif not wall.has("paid") and wall.dist - last > 0.02: # the back of a surface, met on its own
			wall.kind = "in"
			out.append(wall)
			left -= SHEET * wall.hard
			walls += SHEET * wall.hard
		last = wall.dist
	return out


static func _force(walls: float, full: float) -> float:
	return lerpf(1.0, WEAKEST, minf(walls / full, 1.0))


# How thick the wall is that starts at this face. 0 is a surface without a back. Stone without one is taken as a solid block.
static func _depth(space: PhysicsDirectSpaceState3D, start: Vector3, dir: Vector3, length: float, skip: Array[RID], faces: Array, from: int) -> float:
	var wall: Dictionary = faces[from]
	if wall.solid:
		for reach: float in [0.3, 1.0, 3.0]:
			var query := PhysicsRayQueryParameters3D.create(wall.position + dir * reach, wall.position, 1)
			query.exclude = skip
			var hit := space.intersect_ray(query)
			if not hit.is_empty() and hit.collider == wall.collider:
				return wall.position.distance_to(hit.position)
		return 99.0
	var bare := 99.0 if wall.hard >= STONE else 0.0
	var i := from + 1
	while true:
		if i >= faces.size() and not _next(space, start, dir, length, skip, faces): return bare
		var face: Dictionary = faces[i]
		if face.dist - wall.dist > 4.0: return bare
		if face.collider == wall.collider and face.hard > 0.0 and face.dist - wall.dist > 0.004:
			return bare if face.front else face.dist - wall.dist
		i += 1
	return 0.0


# Read one more wall surface along the line.
static func _next(space: PhysicsDirectSpaceState3D, start: Vector3, dir: Vector3, length: float, skip: Array[RID], faces: Array) -> bool:
	var from: float = faces[-1].dist + 0.003 if not faces.is_empty() else 0.0
	if from >= length or faces.size() >= 96: return false
	var query := PhysicsRayQueryParameters3D.create(start + dir * from, start + dir * length, 1)
	query.exclude = skip
	var hit := space.intersect_ray(query)
	if hit.is_empty(): return false
	hit.dist = maxf(start.distance_to(hit.position), from)
	hit.solid = true
	hit.front = true
	hit.hard = SOFT
	var shape = hit.collider.shape_owner_get_shape(0, 0) if hit.collider is CollisionObject3D else null
	if shape and shape.has_meta("wall") and hit.face_index >= 0:
		var wall: Dictionary = shape.get_meta("wall")
		var n: int = hit.face_index * 3
		var turn: Basis = hit.collider.global_basis
		var a: Vector3 = turn * wall.faces[n]
		var normal: Vector3 = (a - turn * wall.faces[n + 2]).cross(a - turn * wall.faces[n + 1])
		hit.solid = false
		hit.front = normal.dot(dir) * signf(turn.determinant()) < 0.0
		hit.hard = wall.hard[mini(wall.ends.bsearch(hit.face_index, false), wall.hard.size() - 1)]
	faces.append(hit)
	return true


static func _people(space: PhysicsDirectSpaceState3D, start: Vector3, dir: Vector3, length: float, mask: int, glass: int, skip: Array[RID]) -> Array:
	var out := []
	var gone := skip.duplicate()
	for i in 24:
		var query := PhysicsRayQueryParameters3D.create(start, start + dir * length, mask)
		query.exclude = gone
		var hit := space.intersect_ray(query)
		if hit.is_empty(): break
		gone.append(hit.rid)
		hit.kind = "glass" if hit.collider.collision_layer & glass else "person"
		hit.dist = start.distance_to(hit.position)
		out.append(hit)
	return out
