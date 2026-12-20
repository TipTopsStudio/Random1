extends SceneTree
const C = preload("res://sunset/loadout.gd")
const P = preload("res://sunset/party_modes.gd")
const Round = preload("res://sunset/online_round.gd")

func _initialize(): run.call_deferred()

func run():
	var menu=load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	menu._show_screen(menu.Screen.CUSTOM_GAME)
	var lobby=menu.custom_panel
	lobby.tabs[0].pressed.emit()
	assert(lobby.modes.size()==7)
	lobby.modes[3].pressed.emit()
	assert(C.game_mode=="sticks" and not lobby.fields.score.get_parent().visible)
	if DisplayServer.get_name()!="headless":
		for i in 20: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/party-menu.png")
	menu.free()
	for mode in ["sticks","gun"]:
		C.game_mode=mode
		C.bot_count=2
		var g=load("res://sunset/play.tscn").instantiate()
		root.add_child(g)
		current_scene=g
		g._begin_prematch()
		assert(g.prematch_class_picked and not g.picker.visible)
		g.prematch_timer=0.01
		for tick in 110:
			g.player_hp=100
			await process_frame
		g.set_physics_process(false)
		assert(g.team_spawns==null and not g.ffa_spawns.is_empty() and g.bots.size()==2)
		assert(C.has_perk("marathon") and C.has_perk("lightweight") and not C.has_perk("steady_aim"))
		assert(g.tactical_ammo==0 and not g.change_button.visible)
		var b=g.bots[0]
		if mode=="sticks":
			assert(298.0<g.match_time_left and g.match_time_left<=300 and g.lethal_ammo==1)
			g.equip_active_slot="lethal"
			g.equip_phase="hold"
			g._update_crosshair(0.01,0)
			assert(g.throwing_reticle and g.knife_reticle.visible and not g.crosshair_ticks[0].visible)
			g.equip_active_slot=""
			g.equip_phase=""
			g._update_crosshair(0.01,0)
			assert(not g.knife_reticle.visible and g.crosshair_ticks[0].visible)
			assert(g.slot_defs[0].key=="crossbow" and g.slot_defs[1].key=="bknife")
			g._sync_bot_gun(b)
			g._spawn_special_projectile("crossbow",b,Vector3.UP*60,Vector3.FORWARD)
			g._update_projectiles(0.01)
			for key in ["crossbow","bknife"]:
				g._spawn_special_projectile(key)
				print(key," ",g.projectiles.back().vel.length())
			g._damage_bot(b,200,false,null,Vector3.ZERO,4.2,Vector3.ZERO,false,"crossbow")
			assert(g.player_score==10)
			var target=g.bots[1]
			target.points=230
			g._damage_bot(target,200,false,null,Vector3.ZERO,4.2,Vector3.ZERO,false,"throwingknife")
			assert(g.player_score==15 and target.points==0 and g.player_kills==2)
			g.player_score=500
			g._check_result(0.01)
			assert(g.match_winner=="")
			g.match_time_left=0
			g._check_result(0.01)
			assert(g.match_winner=="you")
		else:
			assert(g.lethal_ammo==0)
			g._select_weapon_slot(1)
			assert(not g.swapping)
			b.points=4
			g._party_kill(null,b,"melee")
			assert(b.points==3 and g.player_score==0)
			for n in P.LADDER.size():
				var key=P.gun(n)
				print("stage ",n+1," ",g.slot_defs[0].key," ammo ",g.ammo)
				assert(g.slot_defs[0].key==key and g.ammo>0)
				b.alive=true
				b.hp=100
				var special=g.FLIGHT_SCENES.has(key)
				g.cam.global_transform=Transform3D(Basis.IDENTITY,Vector3.UP*60)
				g._fire()
				assert(g.ammo==g._current_mag_size()-1)
				g._damage_bot(b,500,false,null,Vector3.ZERO,4.2,Vector3.ZERO,not special,key if special else "")
				assert(g.player_score==n+1)
				g._sync_stage()
				await process_frame
			assert(g.match_winner=="you")
		assert(g.current_killstreak==0)
		g.free()
		assert(C.primary_weapon==C.custom_classes[C.active_class_idx].primary)
		print("PASS local ",mode)
		var room={"ids":[1,2],"mode":mode,"private":true,"level":0}
		var r=Round.new(room,{1:{"ws":WebSocketPeer.new(),"nickname":"One"},2:{"ws":WebSocketPeer.new(),"nickname":"Two"}},0)
		r.phase="play"
		r.receive(1,"loaded",0)
		r.until=r.match_ms
		if mode=="sticks":
			assert(r.until==300000)
			r.rows[1][4]=150
			r.receive(1,JSON.stringify([2,r.rows[0][6],1,r.rows[1][6],200,0,P.THROW]),10)
			r.tick(200)
			assert(r.phase=="play" and r.rows[0][4]==5 and r.rows[1][4]==0)
			r.tick(300000)
		else:
			r.rows[1][4]=2
			r.receive(1,JSON.stringify([2,r.rows[0][6],1,r.rows[1][6],100,0,-1]),10)
			assert(r.rows[1][4]==1 and r.rows[0][4]==0)
			assert(P.scores("gun",18,2,"rpg7")==Vector2i(18,2))
			for key in P.LADDER:
				r.rows[1][1]=100
				r.hit(0,1,200,false,50,r.WEAPONS.find(C.get_weapon_def(key)))
		assert(r.phase=="end" and r.winner==1)
		print("PASS relay ",mode)
	quit()
