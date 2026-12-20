extends SceneTree
func _initialize(): run.call_deferred()

func run():
	var args=OS.get_cmdline_user_args()
	if args.has("server"):
		root.add_child(preload("res://sunset/lobby_relay.gd").new())
		await create_timer(95.0).timeout
		quit()
		return
	var menu=load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene=menu
	# "kit" gives every seat another weapon with two attachments.
	var kits := [["DSR 50",["vzoom","silencer"]],["UMP45",["rapid","akimbo"]],["LSAT",["hybrid","grip"]],["Barrett .50cal",["acog","silencer"]],["Honey Badger",["thermal","gl"]],["P90",["hamr","silencer"]]]
	if args.has("kit"):
		for cc in menu.LoadoutConfig.custom_classes:
			cc.primary=kits[int(args[0])][0]
			cc.primary_attachments=menu.LoadoutConfig.clean_attachments("primary",cc.primary,kits[int(args[0])][1])
			assert(cc.primary_attachments.size()==2)
			cc.secondary=["Desert Eagle",".44 Magnum","P99","M93 Raffica","M1911","FMG9"][int(args[0])]
			cc.secondary_attachments=menu.LoadoutConfig.clean_attachments("secondary",cc.secondary,["akimbo"])
	var lobby=menu.find_panel
	lobby.endpoint=args[1]
	lobby.Profile.saved_name="Tester"+args[0]
	menu.main_panel.buttons[0].pressed.emit()
	var pick := Array(args).filter(func(a): return a.begins_with("mode="))
	menu.mode_panel.cards[menu.LoadoutConfig.Party.FIND.find(pick[0].substr(5) if pick else "tdm")].pressed.emit()
	var started=Time.get_ticks_msec()
	while current_scene==menu:
		if Time.get_ticks_msec()-started>25000:
			print("FAIL lobby ",lobby.count.text,lobby.offline.text)
			quit(1)
			return
		await process_frame
	while not current_scene: await process_frame
	var g=current_scene
	var net=g.online
	print("LOADED seat ",net.me," mode ",g.game_mode," count ",net.names.size())
	g._pick_prematch_class(net.me%5)
	while net.phase!="play":
		if Time.get_ticks_msec()-started>80000 or net.phase=="end":
			print("FAIL phase ",net.phase)
			quit(1)
			return
		await process_frame
	await create_timer(0.4).timeout
	print("LIVE ",net.me," ",g.actor.position," targets ",net.targets.size())
	if net.targets.size()!=5 or g.bots.size()!=5:
		quit(1)
		return
	if net.me==1:
		g.actor.position=net.peer(0).body.position+Vector3(0,0,1.8)
		g.actor.velocity=Vector3.ZERO
	await create_timer(1.0).timeout
	if args.has("kit"):
		assert(g.attach.fitted(0).size()==2)
		for seat in 6:
			if seat==net.me: continue
			var b=net.peer(seat)
			var seen: Dictionary=net.Attach.unpack(net.weapons[b.replay_gun].key,b.replay_bits>>16&1023)
			assert(seen.fitted.size()==2,"seat %d shows %s" % [seat,seen.fitted])
			assert(net.equipped[seat].attach.get_child_count()>=(1 if net.weapons[b.replay_gun].key=="an94" else 2))
			if "akimbo" in seen.fitted: assert(net.equipped[seat].pair and net.equipped[seat].left.get_child_count()>0)
		print("KIT every seat sees the others' attachments")
	if net.me==0:
		g._shatter_window(0)
		g._damage_car(0,300.0)
		g._spawn_equipment_projectile("tactical")
		for shot in 6:
			await physics_frame
			if not net.peer(1).alive: break
			g.cam.look_at(net.peer(1).body.position+Vector3.UP*1.2)
			g.ads_alpha=1
			g._fire()
			await create_timer(0.14).timeout
	await create_timer(1.5 if net.me==0 else 2.1).timeout
	print("CHECK ",net.latest[0].slice(1),net.latest[1].slice(1)," glass ",g.windows_list[0].broken," car ",g.cars_list[0].hp," score ",net.phase)
	if not g.windows_list[0].broken or net.latest[0][2]!=1 or net.latest[1][1]!=0 or g.player_dead!=(net.me==1):
		quit(1)
		return
	await create_timer(3.0).timeout
	if net.latest[1][6]!=1 or g.player_dead or net.latest[1][1]!=100:
		quit(1)
		return
	print("PASS seat ",net.me," mode ",g.game_mode," respawned ",net.latest[1][0])
	if args.has("kit"):
		# The fallen rifle lies in the same place for everyone, attachments included.
		var gun_of=func(seat): return g.slot_defs[0].key if seat==net.me else net.weapons[net.peer(seat).replay_gun].key
		var lost: String=gun_of.call(1)
		var given: String=gun_of.call(2)
		var fallen=g.drops.items.filter(func(d): return d.id/1000==1)
		assert(fallen.size()==1 and fallen[0].key==lost and fallen[0].parts.size()==2,str(g.drops.items))
		print("DROP ",fallen[0].id," ",fallen[0].node.position.snappedf(0.01))
		if net.me==2:
			await create_timer(2.0).timeout # slower seats look first
			g.actor.position=fallen[0].node.position+Vector3(0.3,0.1,0.3)
			g.actor.velocity=Vector3.ZERO
			for i in 1500:
				await physics_frame
				if g.drops.near and g.drops.grab() and g.slot_defs[0].key==lost: break
		await create_timer(5.0 if net.me!=2 else 3.0).timeout
		assert(g.drops.items.all(func(d): return d.id/1000!=1),"the taken rifle is still here")
		var left=g.drops.items.filter(func(d): return d.id/1000==22)
		assert(left.size()==1 and left[0].key==given and left[0].parts.size()==2,str(g.drops.items))
		print("SWAPPED ",left[0].mag," / ",left[0].reserve," at ",left[0].node.position.snappedf(0.01))
		if net.me==2: assert(g.slot_defs[0].key==lost and g.attach.fitted(0).size()==2)
		else: assert(gun_of.call(2)==lost)
		print("PASS seat ",net.me," pickups")
	await create_timer(1.3).timeout
	quit()
