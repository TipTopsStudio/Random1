extends SceneTree
const Net = preload("res://sunset/online_play.gd")
const Config = preload("res://sunset/loadout.gd")

func _initialize(): run.call_deferred()

func height(skel: Skeleton3D) -> float:
	var idx := skel.find_bone("j_head")
	assert(idx >= 0)
	return (skel.global_basis * skel.get_bone_global_pose(idx).origin).y

func run():
	Config.game_mode = "ffa"
	Config.bot_count = 1
	var g = load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.set_physics_process(false)
	g.perspective(true)
	g.floor_grace = 0.1
	Net.pending = [WebSocketPeer.new(),[0,["Local","Remote"],"ffa",0,30]]
	var net := Net.new(g)
	g.online = net
	var b = g.bots[0]
	var pose := [0,0,0,0,0,0,8,0,152]
	var row := [pose,100,0,0,0,0,0,true]
	net.apply_frame(["play",500000,[row,row],[0,0,0],[],[],0])
	var dt := 1.0/60
	for initial in [g.Stance.STAND,g.Stance.CROUCH]:
		g.stance = initial
		g.ads_held = false
		pose[5] = initial
		pose[6] = 8
		for i in 35:
			g._update_stance(dt)
			g._update_body_anim(dt,false)
			net.animate(1,dt)
			g.body_anim.advance(dt)
			b.anim.advance(dt)
		var start := Vector2(height(g.player_skel),height(b.skel))
		var mid := Vector2.ZERO
		var duration := 0.90 if initial == 0 else 0.55
		g.stance = g.Stance.PRONE
		pose[5] = g.stance
		for i in 68:
			g._update_stance(dt)
			pose[8] = roundi(g.eye_height*100)
			if i == 5:
				g.ads_held = true
				pose[6] = 9
			g._update_body_anim(dt,false)
			net.animate(1,dt)
			if i==0:
				assert(is_equal_approx(g.prone_blend_left,duration) and is_equal_approx(b.prone_blend_left,duration))
			g.body_anim.advance(dt)
			b.anim.advance(dt)
			if i==roundi(duration*30): mid=Vector2(height(g.player_skel),height(b.skel))
		var end := Vector2(height(g.player_skel),height(b.skel))
		print("head heights local/remote ",start," -> ",mid," -> ",end)
		for axis in 2:
			assert(start[axis]>mid[axis]+0.05 and mid[axis]>end[axis]+0.05)
		assert(g.prone_blend_left==0 and b.prone_blend_left==0)
		assert(g.body_anim.current_animation=="pb_prone_aim_ads" and b.current_anim=="pb_prone_aim_ads")
	# Crawl packets can arrive before the descent completes. Standing up can always cancel it.
	pose[5]=g.Stance.STAND
	net.animate(1,dt)
	pose[5]=g.Stance.PRONE
	net.animate(1,dt)
	var entered: String=b.current_anim
	net.targets[1][0]=b.body.position+Vector3.FORWARD
	net.animate(1,dt)
	assert(b.current_anim==entered and b.prone_blend_left>0.8)
	pose[5]=g.Stance.STAND
	net.animate(1,dt)
	assert(b.prone_blend_left==0 and not b.current_anim.begins_with("pb_prone_"))
	pose[5]=g.Stance.DIVE
	net.animate(1,dt)
	pose[5]=g.Stance.PRONE
	net.animate(1,dt)
	assert(b.prone_blend_left==0)
	g.online=null
	g.free()
	print("PASS local and remote prone transitions")
	quit()
