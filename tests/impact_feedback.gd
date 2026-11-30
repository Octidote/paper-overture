extends SceneTree

const Model = preload("res://stage_model.gd")
const Stage = preload("res://stage.tscn")
const Arena = preload("res://arena.gd")
const Audio = preload("res://impact_audio.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene = Stage.instantiate()
	scene.settings_path = ""
	root.add_child(scene)
	scene.set_process(false)
	scene._start_story_battle()
	var game: Model = scene.model
	game.begin(false)
	game.position = Vector2(300, 400)
	game.combo = 2
	var first := game.spawn(Vector2(342, 400), 0)
	var second := game.spawn(Vector2(343, 408), 2)
	var sound: Audio = scene.impact_audio
	scene._reset_clock()
	scene._attack(Vector2.RIGHT)
	_check(sound._last_rank == Audio.Hit.NONE, "Casting plays only the instrument before contact")
	for index in range(8):
		scene._process(Model.STEP)
		await process_frame
	var first_reaction: Dictionary = scene.arena._hit_reactions.get(first.id, {})
	var second_reaction: Dictionary = scene.arena._hit_reactions.get(second.id, {})
	_check(first_reaction.get("first_ensemble", false), "First contact carries the ensemble accent")
	_check(second_reaction.get("ensemble", false) and not second_reaction.get("first_ensemble", true), "Later ensemble contacts lack the first accent")
	_check(first_reaction.get("direction") == Vector2.RIGHT and first_reaction.get("instrument") == 1, "Contact carries the projected reaction axis and instrument")
	_check(sound._last_rank == Audio.Hit.ENSEMBLE and sound._contact.stream == Audio.BEAT, "Simultaneous contacts choose the strongest sound")
	_check(Arena._paper_bend(0.01) < 0.0 and Arena._paper_bend(0.06) > 0.0 and is_zero_approx(Arena._paper_bend(0.12)), "Paper squeezes, stretches and recovers")
	var lived: float = first_reaction.get("age", -1.0)
	var live_time := game.time
	await create_timer(0.03).timeout
	scene._pause()
	scene._process(0.10)
	_check(game.time == live_time and first_reaction.get("age") == lived, "Pause freezes the impact animation")
	_check(not sound._contact.playing and not sound._chain.playing and not sound._drop.playing, "Pause stops feedback audio")
	scene._pause()
	scene._toggle_sound()
	game.events.append({"kind": "chain", "position": game.position, "chain": Model.Chain.new(), "count": 2})
	scene._process(Model.STEP)
	_check(sound._last_chain < 0.0 and not sound._chain.playing, "A muted chain remains silent")
	scene.arena.clear_effects()

	scene.arena.push_event({"kind": "out", "position": Vector2(480, 524), "direction": Vector2.DOWN, "enemy": 0})
	scene.arena.push_event({"kind": "out", "position": Vector2(481, 524), "direction": Vector2.DOWN, "enemy": 2})
	_check(is_zero_approx(scene.arena.update_effects(0.21)), "No landing sound before the monster reaches the box")
	_check(is_equal_approx(scene.arena.update_effects(0.02), 1.0), "Coincident landings choose the heavier one")
	_check(is_zero_approx(scene.arena.update_effects(0.02)), "Each landing is emitted once")
	sound.play_frame([{"kind": "chain", "count": 1}], 0.0, 0.10)
	var first_pitch := sound._chain.pitch_scale
	await create_timer(0.10).timeout
	sound.play_frame([{"kind": "chain", "count": 3}], 0.0, 0.10)
	_check(sound._chain.pitch_scale > first_pitch, "Later links pitch upwards")
	await create_timer(0.10).timeout
	sound.play_frame([{"kind": "hit", "direct": true, "first_ensemble": false, "echo": true,
		"on_beat": false, "ensemble": false, "force": 210.0}], 0.0, 0.10)
	_check(sound._last_rank == Audio.Hit.ECHO and sound._contact.volume_db < -10.0, "Bell echo chooses a quiet contact")
	await create_timer(0.10).timeout
	scene._stop_audio()
	scene.queue_free()
	await process_frame
	await create_timer(0.12).timeout
	if failures == 0:
		print("PASS contact priority, paper deformation, pause, mute, landing, chain pitch and echo")
	quit(1 if failures else 0)

func _check(condition: bool, reason: String) -> void:
	if not condition:
		failures += 1
		push_error(reason)
