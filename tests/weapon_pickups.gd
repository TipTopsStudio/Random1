extends SceneTree
# Weapons on the ground and the bots that carry them.
# godot --script tests/weapon_pickups.gd [-- pictures]
const C = preload("res://sunset/loadout.gd")
const Drops = preload("res://sunset/weapon_drops.gd")
var g
var shots := false

func _initialize(): run.call_deferred()

func frames(n: int):
	for i in n: await physics_frame

func picture(name: String):
	if not shots: return
	for i in 3: await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.save_png("res://build/match/%s.png" % name)

func press(key: Key):
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = down
		g._unhandled_input(event)

func gun(key: String, mag := 5, reserve := 10, parts := []) -> Dictionary:
	return {"key": key, "camo": "Default", "parts": parts, "mag": mag, "reserve": reserve, "under": []}

func stand(pos: Vector3):
	g.actor.position = pos
	g.actor.velocity = Vector3.ZERO
	g.actor.reset_physics_interpolation()

func ready_hands():
	for i in 400:
		await physics_frame
		if not g.swapping and not g.reloading and g.vm_loco != "first_raise": return
	assert(false, "the weapon never came up")

func run():
	shots = "pictures" in OS.get_cmdline_user_args()
	C.game_mode = "ffa"
	C.bot_count = 2
	C.primary_weapon = "AK-47" if C.get_weapon_def("AK-47").key == "ak47" else C.get_weapon_def("ak47").name
	C.secondary_weapon = C.get_weapon_def("deagle").name
	C.primary_attachments = ["gl"]
	C.secondary_attachments = []
	C.perk1_equip = "Marathon"
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	await frames(30)
	g._pick_prematch_class(C.active_class_idx) if false else null
	g.prematch_class_picked = true
	g.prematch_active = false
	g.picker.hide()
	if g.prematch_hud_box: g.prematch_hud_box.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	assert(g.slot_defs[0].key == "ak47" and g.attach.fitted(0) == ["gl"])
	for b in g.bots:
		assert(b.weapon in g.REPLAY_WEAPONS.map(func(w): return w.key))
		b.body.position = Vector3(0, -60, 0)
	g.bots_enabled = false
	var all: Array = g.REPLAY_WEAPONS
	var ground := Vector3(0, 0, -8)
	await floors(all)
	await swap(ground)
	await ammo()
	await life()
	await bots(all)
	print("PASS weapon pickups")
	quit()

# Every weapon lies flat with its lowest point on the floor.
func floors(all: Array):
	var origin := Vector3(-3.6, 1.0, -2.0)
	stand(Vector3(-20, 0.2, 12))
	var bodies := []
	for i in all.size():
		g.drops.spawn(gun(all[i].key), origin + Vector3(i % 8, 0, i / 8 * 0.7), 100 + i)
		if g.drops.items.size() == Drops.LIMIT or i == all.size() - 1:
			for wait in 900:
				await physics_frame
				if g.drops.items.all(func(d): return d.age >= Drops.FALL_TIME): break
			for d in g.drops.items:
				assert(d.pivot, d.key + " has no model")
				var box: AABB = d.pivot.transform * Drops.bounds(d.pivot, d.pivot)
				assert(absf(box.position.y - d.lift) < 0.02, "%s floats %s" % [d.key, box.position.y])
				assert(box.size.y < 0.45 and Vector2(box.size.x, box.size.z).length() > 0.12 and Vector2(box.size.x, box.size.z).length() < 1.6, "%s lies wrong %s" % [d.key, box.size])
			if shots:
				var eye := Camera3D.new(); g.add_child(eye)
				for part in 2:
					var rows: Array = g.drops.items.slice(part * 10, part * 10 + 10)
					if rows.is_empty(): continue
					var mid := Vector3.ZERO
					for k in rows.size():
						rows[k].node.position = Vector3(-2.0 + k % 4, rows[k].node.position.y, -2.0 + k / 4 * 0.8)
						rows[k].node.rotation = Vector3.ZERO
						mid += rows[k].node.position / rows.size()
					for other in g.drops.items: other.node.visible = other in rows
					eye.fov = 50
					eye.look_at_from_position(mid + Vector3(0, 2.9, 1.5), mid)
					eye.make_current()
					await picture("drops_%d_%d" % [i / Drops.LIMIT, part])
				eye.free()
				g.cam.make_current()
			print("FLOOR ", g.drops.items.map(func(d): return d.key))
			for d in g.drops.items.duplicate(): g.drops._remove(d)

func swap(at: Vector3):
	stand(at + Vector3.UP * 0.2)
	await ready_hands()
	var saved := [C.primary_weapon, C.secondary_weapon, C.primary_attachments.duplicate()]
	# Two grenades of the launcher are gone. They must not come back by trading the rifle.
	g.attach.slots[0].stowed = [0, 1]
	g.ammo = 11; g.reserve = 33
	g.drops.spawn(gun("m4a1", 17, 40, ["acog"] if "acog" in preload("res://sunset/attachments.gd").available("m4a1") else []), g.actor.position + Vector3(0.5, 0, -0.6), 900)
	for i in 600:
		await physics_frame
		if g.drops.near and not g.drops._warm(g.drops.near) == false: break
	assert(g.drops.box.visible and "M4" in g.drops.name_label.text, "no prompt")
	g.pitch = -0.5
	await frames(4)
	await picture("pickup_prompt")
	var from := Time.get_ticks_usec()
	press(KEY_F)
	print("SWAP took %.1f ms" % ((Time.get_ticks_usec() - from) / 1000.0))
	assert(g.slot_defs[0].key == "m4a1" and g.ammo == 17 and g.reserve == 40, "not swapped")
	assert([C.primary_weapon, C.secondary_weapon, C.primary_attachments] == saved, "the class was changed")
	var left: Dictionary = g.drops.items[0]
	assert(g.drops.items.size() == 1 and left.key == "ak47" and left.mag == 11 and left.reserve == 33 and left.under == [0, 1] and left.parts == ["gl"])
	await frames(8); await picture("pickup_raise")
	await ready_hands(); await frames(60); await picture("pickup_done")
	g._fire(); assert(g.ammo == 16)
	# Back to the rifle, with what was left in it.
	stand(left.node.position + Vector3.UP * 0.1)
	await frames(30)
	press(KEY_F)
	for i in 300:
		if g.slot_defs[0].key == "ak47": break
		await physics_frame
	assert(g.slot_defs[0].key == "ak47" and g.ammo == 11 and g.attach.slots[0].stowed == [0, 1])
	await ready_hands()
	# The other slot takes weapons too, launchers included, and keeps its neighbour's state.
	g._start_weapon_switch(); await ready_hands()
	assert(g.active_weapon == 1)
	for d in g.drops.items.duplicate(): g.drops._remove(d)
	for key in ["rpg7", "barrett", "bknife", "spas12"]:
		g.drops.spawn(gun(key, 1, 2), g.actor.position, 901)
		for i in 900:
			await physics_frame
			if g.drops.near and g.drops.near.key == key: press(KEY_F)
			if g.slot_defs[1].key == key: break
		assert(g.slot_defs[1].key == key and g.active_weapon == 1 and g.ammo == 1 and g.reserve == 2, key)
		assert(g.weapon_ammo[0] == 11 and g.attach.slots[0].stowed == [0, 1], "the other weapon changed")
		await ready_hands()
		await picture("pickup_" + key)
		for d in g.drops.items.duplicate(): g.drops._remove(d)
	print("PASS swap")

func ammo():
	var most: int = maxi(g._slot_clip_size(0) * 4, g._slot_start_ammo(0))
	g.weapon_reserve[0] = 3
	g.drops.spawn(gun("ak47", 12, 20), g.actor.position, 910)
	await frames(60 * 4)
	assert(g.drops.items.is_empty() and g.weapon_reserve[0] == 35, "carried gun %s" % g.weapon_reserve[0])
	await picture("pickup_ammo")
	g.reserve = 0
	g.drops.spawn(gun("spas12", 2, 4), g.actor.position, 911)
	await frames(60 * 4)
	assert(g.reserve + g.ammo >= 6 and g.drops.items.is_empty(), "gun in hand")
	g.weapon_reserve[0] = most
	g.drops.spawn(gun("ak47", 12, 20), g.actor.position, 912)
	await frames(60 * 4)
	assert(g.drops.items.size() == 1 and g.weapon_reserve[0] == most and not g.drops.box.visible, "full")
	g.drops._remove(g.drops.items[0])
	print("PASS ammo")

# Dying leaves the weapon behind and the next life starts with the class again.
func life():
	var held: String = g.slot_defs[1].key
	g._start_player_death(null, "TEST", false)
	assert(g.drops.items.size() == 1 and g.drops.items[0].key == held)
	await frames(30); await picture("pickup_death")
	g._end_killcam_and_respawn()
	assert(g.slot_defs[0].key == "ak47" and g.slot_defs[1].key == "deagle" and g.attach.fitted(0) == ["gl"])
	assert(g.ammo == g._slot_clip_size(0) and g.active_weapon == 0 and g.an94_node.visible and not g.deagle_node.visible)
	for d in g.drops.items.duplicate(): g.drops._remove(d)
	print("PASS life")

func bots(all: Array):
	g.bots_enabled = true
	g.set_physics_process(false)
	var a = g.bots[0]
	var b = g.bots[1]
	stand(Vector3(0, -30, 0))
	a.kit = {} # its class could hold the same gun with other magazines
	b.kit = {}
	for def in all:
		var key: String = def.key
		a.weapon = key
		g._request_model("res://sunset/cast/world/%s_world.glb" % key)
		g._collect_models(true)
		g._sync_bot_gun(a)
		assert(g.REPLAY_WEAPONS[a.replay_gun].key == key and a.ammo == int(C.get_mw2_stats(key).clip_size), key)
		a.body.position = Vector3(16.5, 2.02, -1.5); b.body.position = Vector3(16.5, 2.02, -7.5)
		a.alive = true; b.alive = true; b.hp = 100; a.target_bot = b; a.spread_deg = 0.0
		b.body.collision_layer = g.ENEMY_MASK
		await frames(2)
		a.kills = 0
		var pulls := 0
		while b.alive and pulls < 40:
			var trigger: Array = g._bot_trigger(a)
			assert(trigger[0] >= 1 and trigger[1] > 0.0)
			g.kc_pending_shots.clear()
			g._bot_fire_raycast(a, 0)
			pulls += 1
			if g.FLIGHT_SCENES.has(key):
				for i in 400:
					g._update_projectiles(1.0 / 60)
					if g.projectiles.is_empty() and g.embedded_bolts.is_empty(): break
				for node in g.projectiles: node.node.queue_free()
				g.projectiles.clear()
		assert(not b.alive, "%s never hit" % key)
		assert(pulls <= 9, "%s needs %d shots" % [key, pulls])
		assert(not g.drops.items.is_empty())
		if key in ["an94", "ak47", "rpg7", "deagle", "barrett"]: print("BOT ", key, " shots ", pulls, " reload ", g._bot_reload_time(a))
		for d in g.drops.items.duplicate(): g.drops._remove(d)
		b.ragdoll_active = false
	# The empty hands are filled again in the next life.
	g._sync_bot_gun(b)
	var before: String = b.weapon
	g._damage_bot(b, 0)
	b.alive = true; b.hp = 1
	g._damage_bot(b, 50)
	assert(g.drops.items[0].key == before and not g.party_equipped[b.slot].attach.visible)
	b.alive = true
	g._collect_models(true)
	g._sync_bot_gun(b)
	assert(g.party_equipped[b.slot].attach.visible and g.REPLAY_WEAPONS[b.replay_gun].key == b.weapon)
	print("PASS bots")
