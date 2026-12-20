extends SceneTree
# Run after changing Nuketown geometry, navigation settings or operator animation sources:
# godot --headless --script tools/bake_match_data.gd -- --bake-match-data
func _initialize():
	run.call_deferred()

func run():
	if not "--bake-match-data" in OS.get_cmdline_user_args():
		quit(1)
		return
	var game = load("res://sunset/play.tscn").instantiate()
	root.add_child(game)
	var lib := AnimationLibrary.new()
	for key in game.extra_body_clips:
		lib.add_animation(key,game.extra_body_clips[key])
	var mesh: NavigationMesh = game.nav_region.navigation_mesh
	if mesh.get_polygon_count() == 0 or lib.get_animation_list().is_empty():
		quit(1)
		return
	print("Baking ",lib.get_animation_list().size()," animations and ",mesh.get_polygon_count()," polygons")
	for pair in [[lib,"operator_clips"],[mesh,"nuketown_nav"]]:
		if ResourceSaver.save(pair[0],"res://sunset/"+pair[1]+".res",ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
	quit()