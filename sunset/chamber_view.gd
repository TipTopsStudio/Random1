extends RefCounted

# Replicate only in-game camera and animation samples. No screen capture or input forwarding.
var target
var snap := true

static func sample(g, life: int) -> Array:
	var knife: bool = g.player_melee_phase == "knife" and g.knife_vm_node != null
	var node: Node3D = g.knife_vm_node if knife else g.an94_node
	var anim: AnimationPlayer = g.knife_vm_anim if knife else g.view_anim
	var p: Vector3 = g.cam.global_position
	var r: Vector3 = g.cam.global_rotation
	var clip := anim.get_animation_list().find(anim.current_animation) if anim else -1
	var t := roundi(anim.current_animation_position*1000) if clip >= 0 else 0
	return [15,life,roundi(p.x*1000),roundi(p.y*1000),roundi(p.z*1000),
		roundi(r.x*10000),roundi(r.y*10000),roundi(r.z*10000),roundi(g.cam.fov*100),
		roundi(g.ads_alpha*1000),roundi(g.crosshair_spread*100),int(knife),clip,t,
		roundi(node.position.x*10000),roundi(node.position.y*10000),roundi(node.position.z*10000),
		roundi(node.rotation.x*10000),roundi(node.rotation.y*10000),roundi(node.rotation.z*10000),
		roundi(g.hitmarker_timer*1000)]

func cycle(g, step: int):
	var idx: int = g.bots.find(target)
	if target and (target.alive or target.ragdoll_active): target.body.show()
	target = null
	for n in g.bots.size():
		idx = posmod(idx+step,g.bots.size())
		var b = g.bots[idx]
		if b.alive:
			target = b
			break
	snap = true

func stop(g):
	if target and (target.alive or target.ragdoll_active): target.body.show()
	target = null
	g.an94_node.hide()
	if g.knife_vm_node: g.knife_vm_node.hide()

func follow(g, delta: float):
	if not target or not target.alive: cycle(g,1)
	if not target:
		g.an94_node.hide()
		if g.knife_vm_node: g.knife_vm_node.hide()
		g.equip_hud_label.text = "WAITING FOR RESPAWN"
		return
	var b = target
	b.body.hide()
	var data: Array = []
	if g.online:
		var row: Array = g.online.latest[g.online.peers[b.slot]]
		if row.size() >= 10: data = row[9]
	var eye: Vector3 = b.body.position + Vector3.UP * (1.02 if b.crouch else 1.45)
	var rot := Vector3(b.aim_pitch,b.body.rotation.y,0)
	var zoom := 50.0 if b.ads else 70.0
	var ads := float(b.ads)
	var spread := 6.0
	var knife: bool = b.melee_timer > 0
	var remote := data.size()==19
	if remote:
		eye = Vector3(data[0],data[1],data[2])*0.001
		rot = Vector3(data[3],data[4],data[5])*0.0001
		zoom = clampf(data[6]*0.01,1,150)
		ads = clampf(data[7]*0.001,0,1)
		spread = clampf(data[8]*0.01,0,60)
		knife = data[9] == 1
		g.hitmarker_timer = clampf(data[18]*0.001,0,0.22)
	var blend := 1.0 if snap or not remote else 1.0-exp(-70.0*delta)
	g.cam.global_transform = g.cam.global_transform.interpolate_with(Transform3D(Basis.from_euler(rot),eye),blend)
	g.cam.fov = zoom
	g.ads_alpha = ads
	if knife: g._ensure_knife_vm()
	g.an94_node.visible = not knife
	if g.knife_vm_node: g.knife_vm_node.visible = knife
	var vm: Node3D = g.knife_vm_node if knife else g.an94_node
	var ap: AnimationPlayer = g.knife_vm_anim if knife else g.view_anim
	if vm and ap and remote:
		vm.position = Vector3(data[12],data[13],data[14]).limit_length(20000)*0.0001
		vm.rotation = Vector3(data[15],data[16],data[17])*0.0001
		var clips := ap.get_animation_list()
		var index := int(data[10])
		if index >= 0 and index < clips.size():
			if ap.assigned_animation != clips[index]: ap.play(clips[index],0)
			ap.pause()
			ap.seek(clampf(data[11]*0.001,0,ap.current_animation_length),true,true)
	elif vm and ap:
		vm.position = Vector3.ZERO
		vm.rotation = Vector3(0,PI*0.5,0)
		var clip := "slice" if knife else ("fire" if b.muzzle_timer>0 else "idle")
		if ap.has_animation(clip) and ap.current_animation != clip: ap.play(clip,0.04)
	snap = false
	g.crosshair_spread = spread
	g._update_crosshair(0,0)
	g.crosshair.visible = not knife
	g.crosshair.modulate.a = clampf(1.0-ads*1.4,0,1)
	g._update_hud(delta)
	g.hurt_overlay.hide()
	g.mantle_prompt.hide()
	g.ammo_count.text = str(b.ammo)
	for i in g.ammo_pips.size():
		g.ammo_pips[i].visible = i < b.ammo
		g.ammo_pips[i].modulate = Color.WHITE
	g.match_timer_label.text = "1 LIFE" if b.deaths==2 else str(maxi(0,3-b.deaths))+" LIVES"
	g.score_left.text = "%s    %d" % [b.bot_name,b.points]
	g.score_caption.text = "SPECTATING   /   "+b.bot_name.to_upper()+"     [LMB / RMB]   SWITCH"
	g.equip_hud_label.text = "MELEE TO EARN A ROUND" if b.ammo == 0 else ""
