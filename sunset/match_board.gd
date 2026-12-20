extends Control

# Draw in a fixed design space so large lobbies and narrow windows both fit.
var game
var final_title := ""
var replay_name := ""
var progress := 0.0
var face: Font
const Badge = preload("res://sunset/rank_badge.gd")
const Progress = preload("res://sunset/progress.gd")
const GOLD := Color("ffc361")
const BLUE := Color("81d9ff")
const RED := Color("ff9877")
const MUTED := Color("e3e4e0")

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	face = preload("res://sunset/interface.gd").make_theme().default_font

func _process(_delta):
	if visible:
		queue_redraw()

func label(x, y, value, pixels, tint = Color.WHITE, width = -1, align = HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(face,Vector2(x,y+1),str(value),align,width,pixels,Color("000000a0"))
	draw_string(face, Vector2(x,y), str(value), align, width, pixels, tint)

func bar(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)

func _draw():
	if game == null:
		return
	if final_title != "":
		var ratio := minf(1.152, size.x / 1000.0)
		draw_set_transform(Vector2(size.x * 0.5,0),0,Vector2.ONE * ratio)
		bar(-500,0,1000,74,Color("12131465"))
		label(-500,34,final_title,30,GOLD,1000,HORIZONTAL_ALIGNMENT_CENTER)
		label(-500,59,replay_name,15,Color.WHITE,1000,HORIZONTAL_ALIGNMENT_CENTER)
		bar(-500,72,1000 * progress,2,GOLD)
		return
	var ffa: bool = game.game_mode in game.LoadoutConfig.Party.SOLO
	var dom: bool = game.game_mode == "dom"
	var chamber: bool = game.game_mode == "chamber"
	var teams := [0] if ffa else [1,2]
	var rows := [[0 if ffa else 1, preload("res://sunset/player_profile.gd").display(),game.player_score,game.player_kills,game.player_deaths,game.player_caps,true,Progress.rank()]]
	if game.bots_enabled:
		for b in game.bots:
			rows.append([b.team,b.bot_name,b.points,b.kills,b.deaths,b.caps,false,game.online.rank_of(b.slot) if game.online else 0])
	rows.sort_custom(func(a,b): return a[2] > b[2] if a[2] != b[2] else a[4] < b[4])
	var earning: bool = game.tally.counting
	var h := 110 + teams.size() * 49 + rows.size() * 34 + (46 if earning else 0)
	var scale_factor := minf(minf(1152.0 / 1050.0, 648.0 / (h + 64.0)), minf(size.x / 924.0, size.y / (h + 24.0)))
	bar(0,0,size.x,size.y,Color("15141268"))
	draw_set_transform((size - Vector2(900,h) * scale_factor) * 0.5,0,Vector2.ONE * scale_factor)
	bar(0,0,900,h,Color("10141759"))
	bar(0,0,900,1,Color(GOLD,0.6))
	label(20,36,game.LoadoutConfig.get_mode_display_name(game.game_mode).to_upper(),26)
	label(20,60,"NUKETOWN    /    " + game.goal_text(),14,MUTED)
	label(730,46,game.match_timer_label.text,30,GOLD,150,HORIZONTAL_ALIGNMENT_RIGHT)
	var y := 74
	for team in teams:
		var tint := GOLD if ffa else (BLUE if team == 1 else RED)
		var team_score: int = game.allies_score if team == 1 else game.axis_score
		var title: String = "PLAYERS" if ffa else game.side_name(team) + "    %d" % team_score
		bar(0,y,900,39,Color(tint,0.17))
		bar(0,y,4,39,tint)
		label(20,y+26,title,20,tint)
		var headings := ["SCORE","KILLS","DEATHS","LIVES" if chamber else ("CAPS" if dom else "K/D")]
		for j in 4:
			label(434+j*112,y+25,headings[j],14,MUTED,96,HORIZONTAL_ALIGNMENT_RIGHT)
		y += 40
		var rank := 0
		for row in rows:
			if row[0] != team:
				continue
			rank += 1
			var mine: bool = row[6]
			bar(0,y,900,32,Color("f8be5533") if mine else Color("ffffff0e" if rank % 2 else "ffffff05"))
			if mine:
				bar(0,y,4,32,GOLD)
			label(20,y+22,"%02d" % rank,15,GOLD if mine else tint)
			Badge.paint(self,Vector2(66,y+16),13,row[7])
			label(90,y+23,row[1],18)
			var values := [row[2],row[3],row[4],str(row[5]) if dom else "%.2f" % (float(row[3])/maxi(1,row[4]))]
			if chamber: values[3] = str(maxi(0,3-row[4])) if row[4]<3 else "OUT"
			for j in 4:
				label(434+j*112,y+23,values[j],18,Color.WHITE if j else tint,96,HORIZONTAL_ALIGNMENT_RIGHT)
			y += 34
		y += 9
	if earning:
		var way := Progress.player_toward()
		Badge.paint(self,Vector2(34,h-55),16,Progress.rank())
		label(66,h-58,Badge.label(Progress.rank()),16)
		label(280,h-58,"%s / %s XP" % [Progress.count(way[0]),Progress.count(way[1])],14,MUTED)
		var gained := "+%s XP" % Progress.count(game.tally.match_xp)
		if game.tally.bonus > 0: gained = "MATCH BONUS +%s    •    " % Progress.count(game.tally.bonus)+gained
		label(480,h-58,gained,16,GOLD,400,HORIZONTAL_ALIGNMENT_RIGHT)
		bar(66,h-50,814,5,Color("f7f6ef26"))
		bar(66,h-50,814*Progress.share(way),5,GOLD)
	label(20,h-13,"TAB    /    SCOREBOARD",13,MUTED)
