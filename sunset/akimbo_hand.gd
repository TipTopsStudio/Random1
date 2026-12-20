extends Node
# Moves the left gun of an akimbo pair. It is a whole first person model of its own, like in the game,
# and does whatever the right one does, except that each hand fires for itself.

var main: AnimationPlayer # the right hand
var hand: AnimationPlayer # the left hand
var model: Node3D
var firing := 0.0
var pumping := false # work the action once the shot is done
var on_pump := Callable()


func _ready() -> void:
	hand.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	process_priority = -9 # right after the right hand
	process_physics_priority = -9
	follow(0.0)


func shoot(pump := false) -> void:
	if hand.has_animation("fire"):
		pumping = pump and hand.has_animation("rechamber")
		firing = hand.get_animation("fire").length
		hand.play("fire", 0.02)
		hand.seek(0.0, true)


func stop() -> void:
	firing = 0.0
	pumping = false


func _process(delta: float) -> void:
	if main.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE:
		follow(delta)


func _physics_process(delta: float) -> void:
	if main.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE:
		follow(delta)


func follow(delta: float) -> void:
	var clip := str(main.current_animation) if main.is_playing() else str(main.assigned_animation)
	if clip in ["fire", "ads_fire", "rechamber", "ads_up", "ads_down", "", "RESET"] or not hand.has_animation(clip):
		clip = "idle"
	if clip != "idle":
		stop()
	if firing > 0.0:
		firing -= delta
		hand.advance(delta)
		if firing <= 0.0 and pumping:
			pumping = false
			firing = hand.get_animation("rechamber").length
			hand.play("rechamber", 0.04)
			if on_pump.is_valid():
				on_pump.call()
		return
	if hand.assigned_animation != clip:
		hand.play(clip, 0.08)
	if not hand.is_playing():
		return # at the end of a clip, waiting for the right hand
	hand.advance(delta * (main.get_playing_speed() if main.is_playing() else 0.0))
	# Reloads, draws and sprints keep step with the right hand.
	if clip != "idle" and clip == str(main.current_animation) and absf(hand.current_animation_position - main.current_animation_position) > 0.02:
		hand.seek(minf(main.current_animation_position, hand.current_animation_length), true)
