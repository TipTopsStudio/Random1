extends SceneTree
const Career=preload("res://sunset/career.gd")
const Online=preload("res://sunset/online_play.gd")
const Round=preload("res://sunset/online_round.gd")
func _initialize(): run.call_deferred()
func run():
	Career.path="user://test_stats_%d.cfg"%OS.get_process_id()
	var menu=load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene=menu
	root.size=Vector2i(1152,648)
	menu.main_panel.buttons[4].pressed.emit()
	var b=menu.barracks
	b.stats_tab.pressed.emit()
	assert(b.stats.visible and not b.body.visible)
	var setup=[0,["A","B"],"tdm",0,100]
	var game={"game_mode":"","score_limit":0,"bots_enabled":false,"match_time_left":0.0}
	Online.pending=[WebSocketPeer.new(),setup]
	var private_client=Online.new(game)
	assert(private_client.career==null)
	Online.pending=[WebSocketPeer.new(),setup,"find_game"]
	var client=Online.new(game)
	var c=client.career
	var weapons=client.weapons
	var crossbow=weapons.find_custom(func(w):return w.key=="crossbow")
	var rpg=weapons.find_custom(func(w):return w.key=="rpg7")
	var pose=[0,0,0,0,0,0,0,0,155]
	var row=[pose,100,0,0,0,0,0,true]
	var frame=["warmup",15000,[row],[],[],[],0]
	c.observe(frame,0,1,weapons)
	frame[0]="end"
	c.observe(frame,0,1,weapons)
	assert(not FileAccess.file_exists(Career.path))
	frame[0]="play"
	frame[1]=600000
	c.observe(frame,0,1,weapons)
	frame[1]=125000
	frame[5]=[[2,0,1,0,false,0],[2,0,1,0,false,crossbow],[2,1,0,0,false,0],[2,0,1,0,false,-1]]
	c.observe(frame,0,1,weapons)
	frame[5]=[[2,0,1,0,false,rpg],[2,0,1,0,false,0],[2,0,1,0,false,0]]
	frame[0]="end"
	frame[6]=1
	row[2]=6
	row[3]=1
	c.observe(frame,0,1,weapons)
	c.observe(frame,0,1,weapons)
	var cfg=Career.read()
	assert(cfg.get_value("career","wins")==1 and cfg.get_value("career","matches")==1)
	assert(cfg.get_value("career","ms")==475000)
	assert(cfg.get_value("an94","deaths")==1 and cfg.get_value("an94","kills")==3)
	assert(cfg.get_value("crossbow","kills")==1 and cfg.get_value("rpg7","kills")==1)
	assert(Career.ratio(6,0)=="6.00")
	var next=Career.new()
	next.add("deagle","kills",2)
	next.complete(2,1,false)
	assert(Career.leaders(Career.read()).size()==3)
	var room={"ids":[1,2],"mode":"tdm","level":0}
	var peers={1:{"nickname":"A","ws":WebSocketPeer.new()},2:{"nickname":"B","ws":WebSocketPeer.new()}}
	var relay=Round.new(room,peers,0)
	relay.phase="play"
	relay.loaded[1]=true
	relay.receive(1,JSON.stringify([2,0,1,0,100,0,2+crossbow]),2000)
	assert(relay.events.back()[5]==crossbow)
	b.stats_tab.pressed.emit()
	for i in 15:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/career.png")
	# Reset takes two presses, and leaving the page forgets the first.
	b.reset_button.pressed.emit()
	assert(b.sure and Career.read().get_value("career","matches")==2)
	for i in 5:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/career_reset.png")
	b.edit.pressed.emit()
	b.stats_tab.pressed.emit()
	b.reset_button.pressed.emit()
	assert(Career.read().get_value("career","matches")==2)
	b.reset_button.pressed.emit()
	assert(Career.read().get_sections().is_empty() and b.reset_button.disabled and not b.sure)
	next=Career.new()
	next.add("deagle","kills",2)
	next.complete(2,1,true)
	assert(Career.read().get_value("career","matches")==1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Career.path+".bak"))
	b.edit.pressed.emit()
	assert(b.input.has_focus() and not b.stats.visible)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Career.path))
	print("PASS career stats, private exclusion, weapon credit, saves, tabs")
	quit()
