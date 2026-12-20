extends SceneTree
# Create a Class: attachment slots, the picker, its rules, and saving.
const C = preload("res://sunset/loadout.gd")
const Parts = preload("res://sunset/attachments.gd")

func _initialize():
	run.call_deferred()

func run():
	root.unfocusable=true
	var menu=load("res://sunset/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene=menu
	for dimensions in [Vector2i(1024,768),Vector2i(1152,648),Vector2i(2560,1080)]:
		root.size=dimensions
		root.content_scale_factor=1.25 if dimensions.x==1024 else 1.0
		C.primary_weapon="AN-94"
		C.primary_attachments=[]
		menu._open_lobby_class()
		for i in 15: await process_frame
		var slots=menu.attachment_slots
		check(slots.primary.size()==2 and slots.secondary.size()==1,"slot counts")
		for id in ["primary","secondary"]:
			var card=menu.primary_card if id=="primary" else menu.secondary_card
			check(card.size.y<=200.5,"card height unchanged")
			for slot in slots[id]:
				check(card.get_global_rect().encloses(slot.get_global_rect()),"slot inside card")
				check(not slot.get_global_rect().intersects(menu.slot_pictures[id].get_global_rect()),"slot clear of picture")
		C.secondary_weapon="RPG-7"; C.secondary_attachments=[]
		menu._refresh_attachments()
		await click(slots.secondary[0])
		check(menu.class_panel.visible and not menu.weapon_panel.visible,"the RPG has none, so nothing opens")
		check(shown(slots.secondary[0])=="NONE FOR THIS WEAPON","secondary text")
		C.secondary_weapon="Desert Eagle"
		menu._refresh_attachments()
		await click(slots.secondary[0])
		check(menu.attachment_panel.visible and menu.attachment_panel.buttons.size()==5,"handgun picker")
		await picture("handgun",dimensions)
		await click(menu.attachment_panel.buttons.tactical)
		check(C.secondary_attachments==["tactical"] and shown(slots.secondary[0])=="TACTICAL KNIFE","knife fitted")
		await click(slots.secondary[0])
		await click(menu.attachment_panel.buttons.akimbo)
		check(C.secondary_attachments==["akimbo"] and C.custom_classes[C.active_class_idx].secondary_attachments==["akimbo"],"one slot: the pair replaces the knife")
		# Fit two, then try what does not go together.
		await click(slots.primary[0])
		var panel=menu.attachment_panel
		check(panel.visible and not menu.class_panel.visible and panel.buttons.size()==9,"picker opens")
		for button in panel.buttons.values():
			check(panel.sheet.right.get_global_rect().grow(1).encloses(button.get_global_rect()),"entry on screen")
		await click(panel.buttons.reflex)
		check(menu.class_panel.visible and C.primary_attachments==["reflex"] and shown(slots.primary[0])=="RED DOT SIGHT","red dot fitted")
		await click(slots.primary[1])
		check(panel.buttons.acog.disabled and panel.buttons.holo.disabled and not panel.buttons.gl.disabled,"one optic only")
		await picture("picker",dimensions)
		await click(panel.buttons.acog)
		check(panel.visible and C.primary_attachments==["reflex"],"blocked entry does nothing")
		await click(panel.buttons.gl)
		check(C.primary_attachments==["reflex","gl"] and C.custom_classes[C.active_class_idx].primary_attachments==["reflex","gl"],"launcher fitted and stored")
		await process_frame
		for slot in slots.primary:
			var name: Label=slot.get_meta("name")
			check(name.size.y>=12 and name.get_line_count()<=2 and slot.get_global_rect().encloses(name.get_global_rect()),"name readable")
		check(menu.primary_card.size.y<=200.5 and slots.primary[0].size.y<=46,"slots keep their height")
		await picture("slots",dimensions)
		# Swap the first, then take the second off.
		await click(slots.primary[0])
		check(panel.buttons.selectfire.disabled,"launcher and select fire share the key")
		await click(panel.buttons.silencer)
		check(C.primary_attachments==["silencer","gl"],"slots keep their place")
		await click(slots.primary[1])
		await click(panel.remove)
		check(C.primary_attachments==["silencer"] and shown(slots.primary[1])=="EMPTY","removed")
		await click(slots.primary[0])
		await key(KEY_ESCAPE)
		check(menu.class_panel.visible and root.gui_get_focus_owner()==slots.primary[0],"escape goes back to the slot")
		await key(KEY_ENTER)
		check(panel.visible,"enter opens the slot")
		await key(KEY_ESCAPE)
		# The Model 1887 sits in the secondary slot, which takes one.
		menu.editing_slot="secondary"
		menu._on_select_weapon("Model 1887")
		await click(slots.secondary[0])
		check(panel.visible and panel.buttons.size()==4,"secondary picker opens")
		await picture("secondary",dimensions)
		await click(panel.buttons.akimbo)
		check(C.secondary_attachments==["akimbo"] and shown(slots.secondary[0])=="AKIMBO","akimbo fitted to the secondary")
		menu.editing_slot="secondary"
		menu._on_select_weapon("Desert Eagle")
		check(C.secondary_attachments.is_empty(),"other secondary clears it")
		# Another weapon drops them.
		menu.editing_slot="primary"
		menu._on_select_weapon("UMP45")
		check(C.primary_attachments.is_empty(),"other weapon clears attachments")
		await click(menu.slot_pictures.primary)
		check(menu.weapon_panel.visible,"card click still opens weapons")
	rules()
	saving()
	if failures==0: print("PASS attachment slots")
	quit(1 if failures else 0)

# Every weapon offers exactly what was asked for, with a picture, a name and all its clips.
func rules():
	var want := {
		"bo2": ["reflex","acog","grip","selectfire","holo","silencer","fmj","xmags","gl"],
		"mw2": ["reflex","acog","shotgun","holo","silencer","fmj","xmags","gl","thermal"],
		"mw3": ["reflex","acog","shotgun","holo","hybrid","silencer","fmj","xmags","gl","thermal"],
		"bo1": ["reflex","acog","shotgun","elbit","silencer","fmj","xmags","gl","flamer"],
		"ghosts": ["reflex","acog","grip","holo","burst","semi","fmj","xmags","gl","thermal"]}
	var rifles := C.PRIMARY_WEAPONS.filter(func(w): return w.cat=="ASSAULT RIFLE")
	var want_smg := {
		"mw2": ["reflex","acog","rapid","holo","silencer","fmj","xmags","akimbo","thermal"],
		"mw3": ["reflex","acog","rapid","holo","silencer","fmj","xmags","hamr","thermal"],
		"bo2": ["reflex","holo","grip","selectfire","rapid","silencer","fmj","xmags","longbarrel"],
		"bo1": ["reflex","acog","rapid","elbit","silencer","fmj","xmags"]}
	var smgs := C.PRIMARY_WEAPONS.filter(func(w): return w.cat=="SUBMACHINE GUN")
	var want_shotgun := {
		"model1887": ["fmj","xmags","longbarrel","akimbo"],
		"striker": ["reflex","fmj","xmags","silencer","longbarrel"],
		"spas12": ["fmj","xmags","silencer","longbarrel"],
		"r870": ["reflex","fmj","xmags","silencer","longbarrel"],
		"ksg": ["reflex","fmj","xmags","silencer","longbarrel"]}
	var shotguns := want_shotgun.keys().map(func(key): return C.get_weapon_def(key))
	var want_lmg := {"mw2": ["reflex","acog","holo","thermal","grip","silencer","fmj","xmags"],
		"bo1": ["reflex","acog","elbit","infrared","silencer","fmj","xmags"],
		"bo2": ["reflex","acog","holo","hybrid","grip","silencer","fmj","xmags"]}
	want_lmg.mw3 = want_lmg.mw2
	var lmgs := C.PRIMARY_WEAPONS.filter(func(def): return def.cat=="LIGHT MACHINE GUN" and Parts.GUNS.has(def.key))
	var want_sniper := {"mw2": ["acog","thermal","silencer","fmj","xmags"], "mw3": ["acog","thermal","silencer","fmj","xmags"],
		"bo1": ["acog","infrared","silencer","fmj","xmags"], "bo2": ["acog","vzoom","silencer","fmj","xmags"]}
	var snipers := C.PRIMARY_WEAPONS.filter(func(def): return def.cat=="SNIPER RIFLE")
	var want_handgun := {"deagle": ["silencer","fmj","tactical","xmags","akimbo"], "coltanaconda": ["silencer","fmj","tactical","akimbo"],
		"p99": ["silencer","fmj","tactical","xmags","akimbo"], "cz75": ["ironsights","silencer","fmj","xmags","akimbo"], "m1911": ["ironsights","silencer","fmj","xmags","akimbo"],
		"beretta393": ["reflex","fmj","silencer","xmags","akimbo"], "fmg9": ["reflex","fmj","silencer","xmags","akimbo"]}
	var handguns := C.SECONDARY_WEAPONS.filter(func(def): return def.cat in ["HANDGUN","MACHINE PISTOL"])
	check(handguns.size()==7 and smgs.size()==12 and lmgs.size()==7 and snipers.size()==8 and rifles.size()+smgs.size()+shotguns.size()+lmgs.size()+snipers.size()+handguns.size()==Parts.GUNS.size(),"every weapon with attachments")
	for def in rifles+smgs+shotguns+lmgs+snipers+handguns:
		if def in handguns: want={def.game: want_handgun[def.key]}
		if def in snipers: want=want_sniper
		if def in lmgs: want=want_lmg
		if def in smgs: want=want_smg
		if def in shotguns: want={def.game: want_shotgun[def.key]}
		var gun: String=def.key
		var ids := Parts.available(gun)
		check(ids.size()==want[def.game].size() and want[def.game].all(func(id): return id in ids),gun+" list")
		var kit: Node=load(Parts.KIT % gun).instantiate()
		var clips: AnimationPlayer=kit.find_child("AnimationPlayer",true,false)
		for id in ids:
			check(Parts.icon(gun,id)!=null and not Parts.label(gun,id).is_empty() and not Parts.about(gun,id).is_empty(),"%s %s picture and text" % [gun,id])
			var item: Dictionary=Parts.GUNS[gun].attachments[id]
			for set in [item.clips,item.get("alt",{}).get("clips",{})]:
				for clip in set: check(clips.has_animation(set[clip]),"%s %s %s is missing" % [gun,id,set[clip]])
		kit.free()
	check(Parts.clean("an94",["reflex","acog","gl","fmj"])==["reflex","gl"],"clean drops what clashes")
	check(Parts.clean("an94",[4,"nope",null,"fmj"])==["fmj"] and Parts.clean("rpg7",["fmj"]).is_empty() and Parts.clean("deagle",["tactical","akimbo"])==["tactical"] and Parts.clean("ump45",["akimbo","acog","rapid"])==["rapid","akimbo"] and Parts.clean("pdw57",["silencer","longbarrel"])==["silencer"] and Parts.clean("an94","fmj").is_empty(),"clean survives bad saves")

func saving():
	var path := C.tuning_path
	C.tuning_path="user://attachment_test.cfg"
	C.primary_weapon="ACR 6.8"
	C.primary_attachments=["shotgun","silencer"]
	C.save_active_class()
	C.save_tuning()
	C.custom_classes[C.active_class_idx].primary_attachments=[]
	C.tuning_loaded=false
	C.load_tuning()
	check(C.custom_classes[C.active_class_idx].primary_attachments==["shotgun","silencer"],"saved and loaded")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://attachment_test.cfg"))
	C.tuning_path=path

var failures := 0
func check(ok: bool, what: String):
	if not ok:
		failures+=1
		printerr("FAIL ",what)

func shown(slot: Control) -> String:
	return slot.get_meta("name").text

func picture(name: String, dimensions: Vector2i):
	if DisplayServer.get_name()=="headless": return
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/attachment_%s_%d.png" % [name,dimensions.x])

func key(code: int):
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		root.push_input(e,true)
		await process_frame

func click(target: Control):
	await process_frame
	await process_frame
	var at: Vector2=target.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position=at
	root.push_input(motion,true)
	await process_frame
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=at
		e.pressed=down
		root.push_input(e,true)
		await process_frame
