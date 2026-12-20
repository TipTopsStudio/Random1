extends "res://tests/attachment_match.gd"
# Every handgun attachment where it belongs, in the second weapon slot: aiming, firing, reloading, the tactical knife and a pair.
# godot [--headless] --script tests/handguns.gd -- [gun ...] [pictures]
const Net = preload("res://sunset/online_play.gd")
const HANDGUNS := ["deagle", "coltanaconda", "p99", "cz75", "m1911", "beretta393", "fmg9"]

func hold(weapon: String, wanted: Array):
	C.secondary_weapon = weapon
	C.secondary_attachments = wanted
	g.active_weapon = 1
	g._rebuild_guns()
	g.active_weapon = 1
	g.perspective(false)
	g.view_anim = g.deagle_anim
	g.weapon_ammo[1] = g._slot_clip_size(1); g.weapon_reserve[1] = g._slot_start_ammo(1)
	g.ammo = g.weapon_ammo[1]; g.reserve = g.weapon_reserve[1]
	g.vm_loco = "idle"; g.swapping = false; g.reloading = false
	g.view_anim.play("idle")
	g._sync_third_person_weapon()
	await settle(0.3)

func stab(name := "") -> float: # named ones are pictured, which slows them down
	g.player_melee_cooldown = 0.0
	g._start_player_melee()
	assert(g.player_melee_active)
	var from := Time.get_ticks_msec(); var n := 0
	while g.player_melee_active:
		await process_frame
		if name and shots and Time.get_ticks_msec() - from > n * 110 + 60:
			await picture("hg_%s_melee%d" % [name, n]); n += 1
		assert(Time.get_ticks_msec() - from < 3000, "melee never ends")
	return (Time.get_ticks_msec() - from) / 1000.0

func run():
	var args := Array(OS.get_cmdline_user_args())
	shots = "pictures" in args and DisplayServer.get_name() != "headless"
	root.unfocusable = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/match"))
	C.bot_count = 3; C.game_mode = "tdm"
	g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g); current_scene = g
	g._begin_prematch(); g.prematch_timer = 0.01
	await frames(60)
	g.bots_enabled = false
	for gun in HANDGUNS:
		if args.any(func(a): return a in HANDGUNS) and gun not in args: continue
		var def: Dictionary = C.get_weapon_def(gun)
		var plain: Dictionary = C.get_mw2_stats(gun).duplicate(true)
		assert(C.clean_attachments("secondary", def.name, ["fmj", "silencer"]) == ["fmj"], "one slot")
		await hold(def.name, [])
		await picture("hg_%s_plain_hip" % gun)
		await aim(true); await picture("hg_%s_plain_ads" % gun); await aim(false)
		var slow: float = await stab()
		for id in Parts.available(gun):
			await hold(def.name, [id])
			var tag := "%s_%s" % [gun, id]
			var st: Dictionary = g.slot_stats[1]
			assert(g.attach.fitted(1) == [id] and g.deagle_node.visible, tag)
			assert(g.sounds.has(st.fire_sound), tag + " sound")
			for mesh in g.deagle_node.find_children("*", "MeshInstance3D", true, false):
				if not mesh.has_meta("attachment") and mesh.is_visible_in_tree():
					assert("silencer" not in str(mesh.name).to_lower(), tag + " shows the old suppressor")
			await picture("hg_%s_hip" % tag)
			# What other players and replays are told, and what they then show.
			var code: int = g.attach.code(1)
			assert(Play.unpack(gun, code).fitted == [id], tag + " code")
			var index: int = g.REPLAY_WEAPONS.find_custom(func(w): return w.key == gun)
			var worn := {}
			for i in 200:
				Net.equip_model(g, worn, 0, g.bots[0], index, 0, g.REPLAY_WEAPONS, code)
				if worn.get(0, {}).get("index", -1) == index + code * 10000: break
				await process_frame
			assert(worn[0].pair == (id == "akimbo"), tag + " on others")
			if worn[0].pair: assert(worn[0].left.get_child_count() >= 1, tag + " left gun of others")
			if id in ["silencer", "ironsights", "reflex"] or (id == "xmags" and gun in ["cz75", "m1911"]):
				assert(worn[0].attach.find_children("*", "MeshInstance3D", true, false).any(func(m): return m.has_meta("attachment")), tag + " missing on others")
			g._ensure_killcam_viewmodel(index, false, code)
			assert(g.kc_fit.has("left") == (id == "akimbo"), tag + " replay")
			g.kc_vm.hide()
			for part in ["attach", "left"]:
				if worn[0].has(part): worn[0][part].queue_free()
			if id == "akimbo":
				assert(g.attach.paired(1) and g.ammo == int(plain.clip_size) * 2)
				if shots: g.perspective(true)
				await settle(0.3)
				g.perspective(false)
				for side in [[true, false], [false, true], [true, true]]:
					g.attach.waits = [0.0, 0.0]; g.shot_timer = 0.0; g.attach.loose = [true, true]
					var had: int = g.ammo
					g.attach.pair_triggers(side[0], side[1])
					assert(g.ammo == had - int(side[0]) - int(side[1]), "%s %s fired %d" % [tag, side, had - g.ammo])
					await settle(0.04)
					await picture("hg_%s_fire%d" % [tag, int(side[0]) + int(side[1]) * 2])
					await settle(0.4)
					var each := 3 if gun == "beretta393" else 1
					assert(g.ammo == had - each * (int(side[0]) + int(side[1])), "%s %s burst left %d of %d" % [tag, side, g.ammo, had])
				assert(g.ads_alpha == 0.0)
			else:
				await aim(true)
				await picture("hg_%s_ads" % tag)
				var had: int = g.ammo
				g.shot_timer = 0
				g._fire()
				assert(g.ammo == had - 1, tag)
				if id == "silencer": assert(st.silenced and g.muzzle_timer <= 0.0)
				await aim(false)
			if id == "xmags": assert(st.clip_size > plain.clip_size)
			if id == "fmj": assert(st.fmj)
			if id == "tactical":
				await stab(tag)
				await settle(0.2)
				var quick: float = await stab()
				assert(quick < slow * 0.85, "%s knife %.2f s, plain %.2f s" % [gun, quick, slow])
				print("%s melee %.2f s, plain %.2f s" % [gun, quick, slow])
				await settle(0.3)
				assert(g.view_anim.current_animation == "idle" and g.deagle_node.visible, gun + " after the knife: " + g.view_anim.current_animation)
				# It has to hurt.
				var bot = g.bots.filter(func(b): return b.team != 1)[0]
				if not bot.alive: # the others got it
					bot.alive = true
					bot.hp = 100
					bot.body.collision_layer = g.ENEMY_MASK
				# Spawns may face a fence: turn until there is room.
				for turn in 8:
					var ahead: Vector3 = -g.actor.global_basis.z; ahead.y = 0
					bot.body.global_position = g.actor.global_position + ahead.normalized() * 1.2
					await physics_frame
					if g._find_melee_target(2.45) != null: break
					print(gun, " no room ahead, turning. look ", g.cam.global_basis.z, " bot alive ", bot.alive)
					g.actor.rotate_y(PI / 4)
					await settle(0.1)
				g.player_melee_cooldown = 0.0
				g._start_player_melee()
				while g.player_melee_active: await process_frame
				assert(not bot.alive, "%s knife missed, target %s" % [gun, g.player_melee_lunge_target])
				await settle(0.5)
			# Reloads fill the gun from its own clips.
			g.shot_timer = 0
			g._start_reload()
			assert(g.reloading, tag + " reload")
			for i in 3:
				await settle(0.5)
				await picture("hg_%s_reload%d" % [tag, i])
			var limit := Time.get_ticks_msec() + 4000
			while g.reloading and Time.get_ticks_msec() < limit: await process_frame
			assert(g.ammo == st.clip_size, "%s after reloading %d of %d" % [tag, g.ammo, st.clip_size])
			if shots and id != "fmj":
				g.perspective(true)
				await settle(0.4)
				await side_picture("hg_%s_third" % tag)
				if id == "akimbo":
					assert(g.body_anim.current_animation == "pb_dw_botharms_idle_v1", tag + " stands like " + g.body_anim.current_animation)
					assert(g.tp_world_nodes[1].get_meta("left").is_visible_in_tree(), tag + " left gun")
				g.perspective(false)
		assert(C.get_mw2_stats(gun) == plain, gun + " stats were changed")
		print("PASS ", gun)
	print("PASS handguns")
	quit()
