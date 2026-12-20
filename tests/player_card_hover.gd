extends SceneTree
func _initialize(): run.call_deferred()
func hover(row, y=0.5):
	var move := InputEventMouseMotion.new()
	var rect=row.get_global_rect()
	move.position=rect.position+rect.size*Vector2(0.5,y)
	root.push_input(move,true)
	await create_timer(0.3).timeout # the card opens in 0.16 s
	for i in 3: await RenderingServer.frame_post_draw
func run():
	var menu=load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene=menu
	root.size=Vector2i(1152,648)
	var fs=root.get_node("FriendsService")
	var g=menu.find_panel
	menu.main_panel.buttons[0].pressed.emit()
	menu.mode_panel.cards[0].pressed.emit()
	g.update_roster({1:"Local",2:"Night Shift",3:"Bravo"},{2:"Night Shift",3:"Bravo"})
	for i in 16: await RenderingServer.frame_post_draw
	var row=g.rows[1]
	var base=row.size.y
	var top=row.position.y
	var next=g.rows[2].position.y
	await hover(g.rows[0])
	assert(g.rows[0].size.y>base and g.rows[0].get_node("Profile").nickname.text==fs._my_name())
	var right:=InputEventMouseButton.new()
	right.button_index=MOUSE_BUTTON_RIGHT
	right.pressed=true
	g.rows[0].gui_input.emit(right)
	assert(not fs.popup.visible)
	g.update_roster({1:"Bravo",2:fs._my_name()+"   (You)"},{1:"Bravo",2:""})
	await hover(g.rows[1])
	assert(g.rows[1].get_node("Profile").nickname.text==fs._my_name())
	g.rows[1].gui_input.emit(right)
	assert(not fs.popup.visible)
	await hover(g.rows[4])
	g.update_roster({1:fs._my_name(),2:"Night Shift",3:"Bravo"},{2:"Night Shift",3:"Bravo"},{},{1:1,2:347})
	await hover(g.rows[0])
	root.get_texture().get_image().save_png("res://build/own_profile.png")
	await hover(g.rows[4])
	await hover(row)
	await hover(row,0.88)
	root.get_texture().get_image().save_png("res://build/inline_profile.png")
	var profile=row.get_node("Profile")
	assert(profile.rank==347 and profile.level.visible and profile.level.text=="LEVEL 47")
	assert(profile.nickname.text=="Night Shift" and profile.nickname.position.y>base)
	assert(profile.nickname.position.y+profile.nickname.size.y<=row.size.y)
	assert(row.position.y==top and row.size.y>base and row.get_node("Profile").visible)
	assert(g.rows[2].position.y==next+row.size.y-base)
	assert(g.rows[11].get_global_rect().end.y<g.offline.get_global_rect().position.y)
	await hover(g.rows[2])
	assert(row.size.y==base and g.rows[2].size.y>base)
	await hover(g.rows[4])
	assert(g.rows[2].size.y==base and g.rows[4].size.y==base and row.self_modulate.a==1.0)
	await hover(row)
	var click:=InputEventMouseButton.new()
	click.position=row.get_global_rect().end-Vector2(20,10)
	click.button_index=MOUSE_BUTTON_RIGHT
	click.pressed=true
	root.push_input(click,true)
	await process_frame
	assert(fs.popup.visible)
	fs.popup.hide()
	g.update_roster({1:"Local"})
	await create_timer(0.3).timeout
	assert(row.size.y==base)
	var full={1:"Local"}
	for i in range(2,13): full[i]="Member "+str(i)
	g.update_roster(full,full)
	for res in [Vector2i(1024,768),Vector2i(1920,1080),Vector2i(2560,1080)]:
		root.size=res
		for i in 5: await RenderingServer.frame_post_draw
		await hover(g.rows[5])
		await hover(g.rows[11])
		assert(g.rows[11].size.y>base and g.rows[11].get_global_rect().end.y<g.offline.get_global_rect().position.y)
		print("PASS final row ",res)
	root.size=Vector2i(1152,648)
	menu._show_screen(menu.Screen.MODE_SELECT)
	menu.mode_panel.cards[6].pressed.emit()
	for i in range(13,19): full[i]="Member "+str(i)
	g.update_roster(full,full,{},{18:912})
	for i in 5: await RenderingServer.frame_post_draw
	await hover(g.rows[17])
	root.get_texture().get_image().save_png("res://build/inline_crowd.png")
	assert(g.rows[17].get_global_rect().end.y<=g.offline.get_global_rect().position.y+1)
	assert(g.rows[17].size.y>23 and g.rows[17].get_node("Profile").level.text=="LEVEL 12")
	menu._show_screen(menu.Screen.CUSTOM_GAME)
	fs.party_code="preview"
	fs.party_host=true
	fs.party_members.assign([fs._my_name(),"Night Shift Crew"])
	fs.party_ranks=[1,1080]
	menu.custom_panel.refresh()
	for i in 8: await RenderingServer.frame_post_draw
	var member=menu.custom_panel.roster.get_child(1)
	var own=menu.custom_panel.roster.get_child(0)
	await hover(own)
	assert(own.size.y>31 and own.get_node("Profile").nickname.text==fs._my_name())
	own.gui_input.emit(right)
	assert(not fs.popup.visible)
	print("PASS own profile in both lobbies, including non-host, no self actions")
	await hover(member)
	await hover(member,0.9)
	root.get_texture().get_image().save_png("res://build/inline_custom.png")
	assert(member.size.y>31 and member.get_node("Profile").rank==1080)
	await hover(menu.custom_panel.roster.get_child(3))
	assert(member.size.y==31)
	print("PASS inline profile expansion, adjacent rows, exit, right click, removal and custom")
	quit()