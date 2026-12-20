extends SceneTree
const Config=preload("res://sunset/loadout.gd")
func _initialize(): run.call_deferred()
func run():
	Config.game_mode="ffa"
	Config.bot_count=1
	var g=load("res://sunset/play.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	g.score_limit=1
	var rec=g.highlight
	var a=g.actor
	var start=Engine.get_process_frames()
	g._spawn_bullet_hole(Vector3(0,1,0),Vector3.UP,null)
	assert(g.bullet_holes.size()==1)
	var mark=weakref(g.bullet_holes[0])
	for i in 410:
		g.player_hp=100
		await process_frame
	var video=rec.running
	g._damage_bot(g.bots[0],500)
	var at=Engine.get_process_frames()
	for i in 5:await process_frame
	print("finish ",g.match_winner," ",Engine.time_scale," left ",g.finish_left)
	assert(Engine.time_scale==1.0)
	# The live finish still accepts look input and runs physics.
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var motion = InputEventMouseMotion.new()
		motion.relative = Vector2(50,0)
		var yaw = a.rotation.y
		g._unhandled_input(motion)
		assert(not is_equal_approx(a.rotation.y,yaw))
	var y = a.position.y
	a.velocity.y = 3.5
	var health = g.player_hp
	g.player_hp = 0
	assert(g.player_hp == health)
	for i in 10:await process_frame
	assert(a.position.y > y and g.player_kills == 1)
	while g.finale.is_empty(): await process_frame
	var replay=Engine.get_process_frames()
	print("lead frames ",replay-at," clip ",g.clip_duration," spans ",g._span(g.finale.frames))
	assert(abs(replay-at-120)<5 and Engine.time_scale==1.0)
	if video:assert(g.clip_duration>7.1)
	var dur=g.clip_duration if video else g._span(g.finale.frames)
	assert(rec.final_rate(3.0,7.0)==1.0 and rec.final_rate(5.5,7.0)==0.5)
	assert(rec.final_rate(0.2,1.0)==1.0)
	var saw_fade=false
	while g.results_left<0:
		if g.final_fade.color.a>0.1 and g.final_fade.color.a<0.9: saw_fade=true
		if Engine.get_process_frames()-start==850:assert(mark.get_ref()!=null)
		if Engine.get_process_frames()-start==920:assert(mark.get_ref()==null)
		await process_frame
	var results=Engine.get_process_frames()
	print("replay frames ",results-replay," progress ",g.board.progress)
	assert(saw_fade and g.final_fade.color.a>0.95)
	var extra=minf(2.25,dur*0.5)-0.24
	assert(abs((results-replay)/60.-dur-extra-(0.85 if video else 1.45))<0.12)
	assert(g.board.visible and g.board.final_title=="")
	for i in 30:await process_frame
	assert(g.final_fade.color.a==0.0)
	await scene_changed
	print("results frames ",Engine.get_process_frames()-results," lobby ",current_scene.custom_panel.visible)
	assert(abs(Engine.get_process_frames()-results-300)<5 and current_scene.custom_panel.visible)
	print("PASS timing, marks and lobby")
	quit()
