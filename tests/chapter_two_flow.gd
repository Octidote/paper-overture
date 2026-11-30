extends SceneTree

const Model = preload("res://stage_model.gd")
const Stage = preload("res://stage.gd")
const Escort = preload("res://escort_run.gd")
const Town = preload("res://town_street.gd")
const Gate = preload("res://town_gate.gd")
const Cutscene = preload("res://town_cutscene.gd")
const Rehearsal = preload("res://town_rehearsal.gd")
const SCENE = preload("res://stage.tscn")

var stage: Stage
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_mechanics()
	_check_added_encounters()
	_check_town_pressure()
	_check_gate_collision()
	stage = SCENE.instantiate() as Stage
	stage.settings_path = ""
	stage.progress_path = ""
	root.add_child(stage)
	# The test drives focus loss at a fixed checkpoint.
	root.focus_exited.disconnect(stage._lose_focus)
	root.focus_entered.disconnect(stage._gain_focus)
	stage.set_process(false)
	if "--sound" not in OS.get_cmdline_user_args():
		stage._toggle_sound()
	stage._start_escort(false)
	_check(stage.model.state == Model.State.PREPARE and stage.model.escort.traveler.x == 0.0, "Escort starts with a count-in")
	_check(stage.arena._town_street == null, "The town does not allocate a 3D render target at the forest entry")
	await _frame("start")
	if capture:
		await _traveler_frames()
		stage._start_escort(false)
	stage.model.escort.charms = 1
	stage.model.escort._hurt(stage.model)
	_process_ticks(260)
	_check(stage.model.state == Model.State.LOST and _button("重试第二关") != null, "Before the bridge failure offers a full restart")
	_click_button("重试第二关")
	_check(stage.model.escort.charms == 3 and stage.model.escort.traveler.x == 0.0, "Full restart restores charms at the forest entry")
	await _play(false)
	_check(_button("重玩第二关") != null, "Victory presents the escort replay")
	_check(stage._chapter_cleared == [2], "Finishing the escort marks only chapter two cleared")
	await _frame("victory")
	_click_button("重玩第二关")
	_check(stage.model.escort.traveler.x == 0.0, "Replay starts at the forest entry")
	await _play(true)
	_check(stage.model.escort.checkpoint, "The stone lantern records the bridge")
	var lost := stage.model
	# Use the current route state to check the same result path after the bridge.
	lost.state = Model.State.FIGHT
	lost.escort.traveler = Vector2(Escort.CHECKPOINT + 60.0, Escort.trail_y(Escort.CHECKPOINT + 60.0))
	lost.escort.protected_until = -1
	lost.escort.shield_until = -1
	lost.escort.charms = 1
	lost.escort._hurt(lost)
	_process_ticks(2)
	_check(_button("从桥后重试") != null, "After bridge failure offers the bridge checkpoint")
	await _frame("bridge-retry")
	_click_button("从桥后重试")
	_check(stage.model.escort.traveler.x == Escort.CHECKPOINT and stage.model.escort.charms == 3
		and stage.model.monsters.is_empty(), "Bridge retry restores the traveler and discards old threats")
	var phase := stage.model.phase
	stage._lose_focus()
	_process_ticks(15)
	_check(stage.paused and stage.model.phase == phase, "Focus loss freezes the escort")
	_click_button("继续")
	await _play(true, "checkpoint-")
	_check(stage.model.state == Model.State.WON, "Bridge retry continues all the way into the town")
	await _frame("checkpoint-victory")
	_click_button("下一关")
	await _check_town_cutscene()
	stage._pause()
	_click_button("返回主菜单")
	_click_button("结束本局")
	_check(stage.model.escort == null and stage.model.state == Model.State.READY, "Returning restores the main menu")
	stage._stop_audio()
	await create_timer(0.10).timeout
	if failures == 0:
		print("PASS escort: threats, ward, both routes and retries, town cutscene, and tea rehearsal entry")
	quit(1 if failures else 0)

func _check_town_cutscene() -> void:
	var shot := stage.town_cutscene
	var game := stage.model
	var initial_notes := game.notes
	var initial_instrument := game.equipped
	_check(stage.chapter_view == Stage.ChapterView.TOWN and shot.shot == Cutscene.Shot.ARRIVAL,
		"The mouse opens the town cutscene from the victory playbill")
	var missing := ""
	for line in Cutscene.LINES:
		for text: String in line:
			for character in text:
				if not Cutscene.SUBTITLE_FONT.has_char(character.unicode_at(0)):
					missing += character
	_check(missing.is_empty(), "The offline subtitle font covers every glyph: " + missing)
	_town_time(0.32)
	await _frame("town-arrival")
	_click(Vector2(600, 440))
	_key(KEY_ENTER)
	_key(KEY_1)
	_check(shot.shot == Cutscene.Shot.ARRIVAL and game.notes == initial_notes and game.equipped == initial_instrument
		and stage.rehearsal == null and not stage._live(), "Arrival blocks gameplay and early dialogue input")
	_town_time(0.59)
	await _frame("town-arch")
	_until_town_shot(Cutscene.Shot.UNPACK)
	_town_time(0.215)
	await _frame("town-still")
	_town_time(Cutscene.CHEST_CUE + 0.022)
	_check(stage.chapter_audio.stream == Stage.TOWN_CHEST_AUDIO and stage.chapter_audio.playing != stage.muted,
		"The stone contact is marked by one chest cue")
	_town_time(Cutscene.CHEST_CUE + 0.095)
	await _frame("town-landed")
	_town_time(Cutscene.CLAPPER_CUE - 0.035)
	_check(shot.age < Cutscene.CLAPPER_CUE and stage.chapter_audio.stream == Stage.TOWN_CHEST_AUDIO,
		"The clapper cue waits for the visual accent")
	_town_time(Cutscene.CLAPPER_CUE + 0.055)
	_check(stage.chapter_audio.stream == Stage.TOWN_CLAPPER_AUDIO and stage.chapter_audio.playing != stage.muted,
		"The gold accent sounds one clapper sample, with silence respected")
	var cue_age := shot.age
	stage._lose_focus()
	await _frame("town-clap")
	_process_ticks(18)
	_click(Vector2(610, 382))
	_check(shot.age == cue_age and (stage.muted or stage.chapter_audio.stream_paused),
		"Focus loss freezes the cue, animation and input")
	stage._gain_focus()
	_check(not stage.chapter_audio.stream_paused, "Focus gain resumes the clapper sample")
	_until_town_shot(Cutscene.Shot.TRAVELER_LINE)
	_key(KEY_ENTER)
	_check(shot.shot == Cutscene.Shot.TRAVELER_LINE, "New dialogue cannot be advanced by queued presses")
	_process_ticks(36)
	await _frame("town-traveler-line")
	_click(Vector2(600, 440))
	_click(Vector2(600, 440))
	_key(KEY_ENTER)
	_check(shot.shot == Cutscene.Shot.TEA_REVEAL, "Rapid input is blocked during the window light reveal")
	_town_time(0.18)
	await _frame("town-window-light")
	_until_town_shot(Cutscene.Shot.MUSICIAN_LINE)
	_process_ticks(36)
	await _frame("town-musician-line")
	_key(KEY_KP_ENTER)
	_town_time(Cutscene.STREET_CUT + 0.026)
	await _frame("town-lattice")
	_check(stage.rehearsal != null and stage.rehearsal.time == 0.0 and not stage._live()
		and stage.arena.transform.is_equal_approx(Transform2D.IDENTITY),
		"The town is staged at its gameplay framing under the lattice and its clock is frozen")
	_click(Vector2(600, 440))
	_town_time(Cutscene.STREET_REST)
	await _frame("town-settle")
	while stage.chapter_view == Stage.ChapterView.TOWN and shot.age < Cutscene.HANDOFF_END + Model.STEP:
		_process_ticks(1)
	var normal := _rehearsal_entry()
	_check(not normal.is_empty() and not stage.chapter_audio.playing and not shot.visible,
		"Normal handoff enters the tea street and clears the cutscene")
	await _frame("town-street")

	for skip: Vector2i in [Vector2i(Cutscene.Shot.ARRIVAL, 15), Vector2i(Cutscene.Shot.UNPACK, 22),
			Vector2i(Cutscene.Shot.TRAVELER_LINE, 32), Vector2i(Cutscene.Shot.TEA_REVEAL, 16),
			Vector2i(Cutscene.Shot.MUSICIAN_LINE, 32), Vector2i(Cutscene.Shot.HANDOFF, 10),
			Vector2i(Cutscene.Shot.HANDOFF, 72)]:
		stage._start_escort(false)
		stage.model.state = Model.State.WON
		stage._arena_state_changed()
		await process_frame
		_key(KEY_ENTER)
		_check(stage.chapter_view == Stage.ChapterView.TOWN, "Keyboard activates the focused next chapter button")
		if skip.x >= Cutscene.Shot.TEA_REVEAL:
			_until_town_shot(Cutscene.Shot.TRAVELER_LINE)
			_process_ticks(35)
			_key(KEY_ENTER)
		if skip.x == Cutscene.Shot.HANDOFF:
			_until_town_shot(Cutscene.Shot.MUSICIAN_LINE)
			_process_ticks(35)
			_key(KEY_ENTER)
		else:
			_until_town_shot(skip.x)
		_process_ticks(skip.y)
		_check(shot.shot == skip.x, "Esc is exercised from the requested shot")
		if skip.x == Cutscene.Shot.HANDOFF and shot.age >= Cutscene.STREET_CUT:
			_check(stage.rehearsal != null and not stage._live(), "Late skip starts with the town staged")
		_key(KEY_ESCAPE)
		_check(_rehearsal_entry() == normal and not stage.chapter_audio.playing,
			"Skipping preserves the same initial town state")
	stage._start_rehearsal()
	_check(_rehearsal_entry() == normal, "Direct entry uses the same initial town state")
	for index in range(240):
		if stage.rehearsal.can_interact():
			break
		var direction := stage.rehearsal.position.direction_to(Rehearsal.VENUES[Rehearsal.Venue.TEA])
		stage.rehearsal.tick(Model.STEP, direction)
	_key(KEY_ENTER)
	_check(stage.rehearsal.state == Rehearsal.State.DEMO
		and stage.rehearsal.picks.is_empty(), "The cinematic clapper does not consume the tea demo")
	await _frame("town-tea-demo")

func _until_town_shot(wanted: Cutscene.Shot) -> void:
	for index in range(480):
		if stage.town_cutscene.shot == wanted:
			return
		_process_ticks(1)
	_check(false, "Town cutscene reached the expected shot")

func _town_time(time: float) -> void:
	var cutscene := stage.town_cutscene
	var current := cutscene.shot
	while cutscene.shot == current and cutscene.age < time and not stage.chapter_suspended:
		_process_ticks(1)

func _rehearsal_entry() -> Array:
	var run := stage.rehearsal
	if run == null or not stage._live():
		return []
	_check(run.position == Rehearsal.START and run.state == Rehearsal.State.STREET
		and run.stop == Rehearsal.Venue.TEA and not run.recruited and not run.tea_demo_seen
		and stage.arena.transform.is_equal_approx(Transform2D.IDENTITY),
		"The third chapter starts at the gate with the traveler and the tea demo available")
	return [run.position, run.companions.duplicate(), run.clock, run.time, run.stop, run.recruited, run.tea_demo_seen]

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event, true)

func _traveler_frames() -> void:
	var game := stage.model
	var escort := game.escort
	_process_ticks(260)
	game.position = escort.traveler - Vector2(63, 0)
	await _frame("side-by-side")
	escort._arrive(game, Escort.Kind.APE, -1.0)
	for index in range(420):
		if not escort.blocked.is_empty():
			break
		_process_ticks(1)
	game.position = escort.traveler - Vector2(63, 0)
	_check(not escort.blocked.is_empty(), "Wait for the stationary traveler capture")
	await _frame("waiting")
	escort._hurt(game)
	for index in range(8):
		_process_ticks(1)
		if int(game.time * 21.0) % 2 == 0:
			break
	await _frame("hurt")
	escort.shield(game)
	_process_ticks(6)
	await _frame("ward")

func _mechanics() -> void:
	var game := Model.new()
	game.start_escort(false)
	_check(game.cast(Vector2.RIGHT) == null, "The count-in blocks attacks")
	game.begin(false)
	var escort := game.escort
	escort._arrive(game, Escort.Kind.APE, -1.0)
	_model_ticks(game, 350)
	_check(escort.knot_owner != 0 and not escort.blocked.is_empty(), "Ape knots stop the traveler")
	var held := escort.traveler
	_model_ticks(game, 18)
	_check(escort.traveler.is_equal_approx(held), "The blocked traveler waits")
	game.position = escort.knot - Vector2(185, 0)
	game.equipped = 0
	game.cast(Vector2.RIGHT)
	_model_ticks(game, 45)
	_check(escort.knot_owner == 0 and escort.traveler.x > held.x and escort.blocked.is_empty(), "A long-range pipa shot cuts the knot and restarts travel")
	var bridge_ape: Escort.Threat = escort.threats.values()[0]
	_check(is_equal_approx(bridge_ape.rebind_delay, 1.60), "The bridge ape keeps its previous rebind timing")
	_model_ticks(game, 250)
	_check(escort.knot_owner != 0, "A nearby ape can rebind once")

	var ward := Model.new()
	ward.start_escort(false)
	ward.begin(false)
	ward.equipped = 2
	ward.position = ward.escort.traveler - Vector2(36, 0)
	ward.cast(Vector2.RIGHT)
	_model_ticks(ward, 7)
	_check(ward.escort.shield_until > ward.time, "An on-beat bell ring creates a ward")
	ward.escort._hurt(ward)
	_check(ward.escort.charms == 3 and ward.escort.shields_used == 1 and ward.escort.shield_until < ward.time, "The ward absorbs exactly one attack")
	ward.escort._hurt(ward)
	ward.escort._hurt(ward)
	_check(ward.escort.charms == 2, "Post-impact protection prevents immediate double loss")

	var rush := Model.new()
	rush.start_escort(false)
	rush.begin(false)
	rush.escort._arrive(rush, Escort.Kind.BADGER, -1.0)
	_model_ticks(rush, 79)
	var threat: Escort.Threat = rush.escort.threats.values()[0]
	_check(threat.motion == Escort.Motion.WARN, "The badger warns before the rush")
	rush.equipped = 0
	rush.position = threat.unit.position + Vector2(-98, 35)
	rush.cast(rush.position.direction_to(threat.unit.position), 0.05)
	_model_ticks(rush, 20)
	_check(threat.motion == Escort.Motion.WARN, "An offbeat pipa shot cannot interrupt a braced badger")
	rush.equipped = 1
	rush.cast(rush.position.direction_to(threat.unit.position), 0.10)
	_model_ticks(rush, 27)
	_check(threat.motion == Escort.Motion.FLEE, "Suona interrupts the badger")

	var crossing := Model.new()
	crossing.start_escort(false)
	crossing.begin(false)
	crossing.escort._arrive(crossing, Escort.Kind.BADGER, -1.0)
	for index in range(245):
		if not crossing.escort.blocked.is_empty():
			break
		crossing.tick(Model.STEP)
	_check(crossing.escort.blocked.begins_with("前方有纸獾"), "The traveler pauses before stepping onto a marked charge line")
	var waiting_at := crossing.escort.traveler.x
	_model_ticks(crossing, 115)
	_check(crossing.escort.blocked.is_empty() and crossing.escort.traveler.x > waiting_at and crossing.escort.charms == 3,
		"The traveler waits safely, then resumes after the charge")
	var ambush := Model.new()
	ambush.start_escort(false)
	ambush.begin(false)
	ambush.escort._arrive(ambush, Escort.Kind.CROW, -1.0)
	_model_ticks(ambush, 320)
	_check(ambush.escort.charms == 2, "An uninterrupted crow dive costs a real charm")

func _check_added_encounters() -> void:
	_check(Escort.ENCOUNTERS.size() == 15, "Second chapter schedules fifteen threats")
	for encounter in [[650.0, Escort.Kind.BADGER, -1.0], [2280.0, Escort.Kind.CROW, -1.0],
			[2780.0, Escort.Kind.CROW, -1.0], [3275.0, Escort.Kind.CROW, -1.0],
			[3500.0, Escort.Kind.BADGER, 1.0], [3755.0, Escort.Kind.BADGER, -1.0]]:
		var game := Model.new()
		game.start_escort(encounter[0] >= Escort.CHECKPOINT)
		game.begin(false)
		var escort := game.escort
		var slot := Escort.ENCOUNTERS.find(encounter)
		_check(slot >= 0, "The new encounter is present in the route")
		if slot < 0:
			continue
		if encounter[0] == 2780.0:
			_check(escort._next == slot, "Bridge retry starts before the new crow")
		else:
			escort._next = slot
		var x: float = encounter[0]
		escort.traveler = Vector2(x - 0.1, Escort.trail_y(x - 0.1))
		_check(escort.threats.is_empty(), "New threats wait for their route trigger")
		_model_ticks(game, 24)
		_check(escort._next == slot + 1 and escort.threats.size() == 1, "The route trigger spawns one threat")
		if escort.threats.size() == 1:
			var threat: Escort.Threat = escort.threats.values()[0]
			_check(threat.kind == encounter[1] and threat.flank == encounter[2] and not threat.chase_after_rush,
				"The new threat approaches from the configured flank and uses its regular behavior")

func _check_town_pressure() -> void:
	var game := Model.new()
	game.start_escort(true)
	game.begin(false)
	var escort := game.escort
	escort._next = Escort.ENCOUNTERS.find([3060.0, Escort.Kind.APE, 1.0])
	escort.traveler = Vector2(3060, Escort.trail_y(3060))
	_model_ticks(game, 146)
	var ape: Escort.Threat = escort.threats.get(escort.knot_owner)
	_check(ape != null and ape.kind == Escort.Kind.APE, "The town ape ties the first knot")
	if ape != null:
		escort.hit_knot(game)
		_check(is_equal_approx(ape.rebind_at, game.time + 1.25), "The town ape schedules its rebind after 1.25 seconds")
		_model_ticks(game, floori(1.25 / Model.STEP) - 1)
		_check(ape.motion == Escort.Motion.ATTACK and escort.knot_owner == 0, "The rebind waits for its full interval")
		_model_ticks(game, 5)
		_check(ape.motion == Escort.Motion.WARN and ape.replacement, "The town ape starts one rebind with a warning")
		_model_ticks(game, 85)
		_check(escort.knot_owner == ape.unit.id, "The rebind places another knot")
		escort.hit_knot(game)
		_check(is_inf(ape.rebind_at), "The town ape cannot rebind a second time")

	game = Model.new()
	game.start_escort(true)
	game.begin(false)
	escort = game.escort
	escort._next = Escort.ENCOUNTERS.size() - 2
	escort.traveler = Vector2(3900, Escort.trail_y(3900))
	for index in range(220):
		game.tick(Model.STEP)
		if escort.threats.size() == 2:
			break
	_check(escort.traveler.x >= 3960.0 and escort.traveler.x < 3961.0 and escort.threats.size() == 2,
		"The last badger spawns as the traveler crosses 3960")
	_model_ticks(game, 70)
	var crow_warning := false
	var badger_warning := false
	for threat in escort.threats.values():
		crow_warning = crow_warning or (threat.kind == Escort.Kind.CROW and threat.motion == Escort.Motion.WARN)
		badger_warning = badger_warning or (threat.kind == Escort.Kind.BADGER and threat.motion == Escort.Motion.WARN)
	_check(crow_warning and badger_warning, "Both warning shapes overlap before the final crow dives")

func _play(defensive: bool, capture_prefix := "") -> void:
	var game := stage.model
	var escort := game.escort
	var used_bells := false
	var cut := false
	var bridge_frame := false
	var crow_frame := false
	var gate_frame := false
	var crossing_frame := false
	var approach_frame := false
	var doorway_frame := false
	for index in range(14000):
		if game.state in [Model.State.WON, Model.State.LOST]:
			break
		var intent := _decide(escort, defensive)
		var point: Vector2 = intent.point
		var destination: Vector2 = intent.destination
		var instrument: int = intent.instrument
		if stage._live():
			game.position = escort.walkable(game.position.move_toward(destination, Model.PLAYER_SPEED * Model.STEP), game.position)
		var distance := game.position.distance_to(point)
		if instrument >= 0 and game.state == Model.State.FIGHT:
			stage._equip(instrument)
			var in_reach := distance < float(game.instrument(instrument).reach) - 16.0
			var beat_ok := instrument != 2 or (Model.beat_near(game.phase) and roundi(game.phase / Model.BEAT) != game.last_good_beat)
			if in_reach and beat_ok and game.time >= game.ready_at[instrument] and game.time >= game.last_fire + 0.222:
				var before := game.notes
				_shoot(point)
				if game.notes > before and instrument == 2:
					used_bells = true
		if escort.knot_owner != 0:
			cut = true
			if not bridge_frame:
				bridge_frame = true
				_check(stage.lesson_sign.visible and stage.lesson_instruction.text.contains("绳结"),
					"An active knot still shows the escort's actionable warning")
				await _frame(capture_prefix + "knot")
		if not crow_frame:
			for threat in escort.threats.values():
				if threat.kind == Escort.Kind.CROW and threat.motion == Escort.Motion.WARN:
					crow_frame = true
					await _frame(capture_prefix + "crow")
					break
		if not gate_frame and escort.traveler.x >= Escort.GATE - 100.0:
			gate_frame = true
			_check_town_projection()
			await _frame(capture_prefix + "gate")
		if capture and not crossing_frame and escort.traveler.x >= 1900.0 and escort.traveler.x < Escort.BRIDGE_END:
			crossing_frame = true
			await _frame(capture_prefix + "crossing")
		if capture and not approach_frame and escort.traveler.x >= Escort.GATE - 370.0:
			approach_frame = true
			await _frame(capture_prefix + "approach")
		if capture and not doorway_frame and escort.traveler.x >= Escort.GATE - 14.0:
			doorway_frame = true
			await _frame(capture_prefix + "doorway")
		_process_ticks(1)
		if index % 300 == 0:
			await process_frame
	_check(cut and game.state == Model.State.WON and escort.traveler.x == Escort.GATE, "The escort reaches the town after dealing with knots")
	_check(escort._next == Escort.ENCOUNTERS.size(), "All scheduled threats have appeared by the gate")
	_check(not defensive or used_bells, "The close escort route uses the bells")
	if not defensive:
		_check(escort.threats.values().any(func(threat: Escort.Threat) -> bool: return threat.motion == Escort.Motion.CHASE),
			"Reaching the town wins while the final badger is still chasing")
	print("ESCORT ", "close guard" if defensive else "forward pipa", ": ",
		snappedf(game.phase - Model.PREP, 0.1), " seconds, ", escort.charms, " charms, ", escort.interrupted, " interrupted, ", escort.threats.size(), " remaining")

func _check_gate_collision() -> void:
	var game := Model.new()
	game.start_escort(false)
	game.escort.traveler = Escort.gate_origin()
	for side: float in [-1.0, 1.0]:
		for offset: float in [Gate.PILLAR_X, Gate.WING_X]:
			var front := _gate_world(Vector2(side * offset, 75))
			var rear := _gate_world(Vector2(side * offset, -75))
			var stop_front := game.escort.walkable(rear, front)
			var stop_rear := game.escort.walkable(front, rear)
			_check(Gate.local_point(stop_front, Town.origin()).y > 33.0 and Gate.local_point(stop_rear, Town.origin()).y < -33.0,
				"Swept motion cannot cross posts or wings in either direction")
			var forward := _gate_world(Vector2(side * (offset - 5.0), -74))
			var glancing := Gate.local_point(game.escort.walkable(forward, stop_front), Town.origin())
			_check(absf(glancing.x - side * (offset - 5.0)) < 0.02 and glancing.y > 33.0,
				"Diagonal movement slides along the base")
	var doorway := _gate_world(Vector2(0, -75))
	_check(game.escort.walkable(doorway, _gate_world(Vector2(0, 75))).is_equal_approx(doorway), "The central doorway is walkable")
	var badger := game.spawn(_gate_world(Vector2(Gate.PILLAR_X, 62)), Escort.Kind.BADGER)
	var stopped := game.escort.threat_motion(badger, _gate_world(Vector2(Gate.PILLAR_X, -60)))
	_check(Gate.local_point(stopped, Town.origin()).y > 32.0, "A ground threat is blocked by the pillar")

func _gate_world(local: Vector2) -> Vector2:
	return Town.origin() + local.rotated(-Gate.YAW)

func _check_town_projection() -> void:
	var town := stage.arena._town_street
	_check(town != null and town.transparent_bg and town.footprints.size() > 8, "The street uses a transparent mesh layer with grounded structures")
	if town == null:
		return
	for at: Vector2 in [Town.origin(), Town.origin() + Vector2(232, -114), Town.origin() + Vector2(361, 255)]:
		var ground := at - Town.origin()
		var projected := town._camera.unproject_position(Vector3(ground.x, 0, ground.y))
		_check(projected.distance_to(stage.arena.projection.to_screen(at)) < 0.5, "Town camera and forest projection agree at ground level")
		_check(projected.distance_to(town._foreground_camera.unproject_position(Vector3(ground.x, 0, ground.y))) < 0.5,
			"The foreground gate mask uses the same camera projection")

func _decide(escort: Escort, defensive: bool) -> Dictionary:
	var traveler := escort.traveler
	var desired := traveler + (Vector2(-28, 32) if defensive else Vector2(87, 21))
	var target := Vector2.ZERO
	var instrument := -1
	for threat in escort.threats.values():
		if threat.chase_after_rush or threat.motion == Escort.Motion.FLEE or threat.kind == Escort.Kind.APE:
			continue
		if threat.kind == Escort.Kind.CROW:
			if threat.unit.position.distance_to(desired) > 132.0 and defensive:
				continue
			target = threat.unit.position
			instrument = 2 if defensive else 0
			break
		if threat.kind == Escort.Kind.BADGER and escort.knot_owner == 0:
			target = threat.unit.position
			instrument = 1
	if instrument < 0 and escort.knot_owner != 0:
		instrument = 0
		target = escort.knot
		if not defensive:
			desired = escort.knot - Vector2(104, 0)
	return {"point": target, "destination": desired, "instrument": instrument}

func _model_ticks(game: Model, count: int) -> void:
	for index in range(count):
		game.tick(Model.STEP)

func _process_ticks(count: int) -> void:
	for index in range(count):
		stage._process(Model.STEP)

func _shoot(at: Vector2) -> void:
	stage._reset_clock()
	var point := stage.arena.projection.to_screen(at)
	for threat in stage.model.escort.threats.values():
		if threat.kind == Escort.Kind.CROW and threat.unit.position.is_equal_approx(at):
			point = stage.arena._forest.crow_at(threat, stage.model.time)
			break
	_click(stage.arena.get_global_transform_with_canvas() * point)

func _button(text: String) -> Button:
	for child in stage.cover_copy.get_children():
		if child is Button and child.text == text:
			return child
	return null

func _click_button(text: String) -> void:
	var button := _button(text)
	_check(button != null, "Expected button " + text)
	if button != null:
		_click(button.get_global_transform_with_canvas() * (button.size * 0.5))

func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)

func _frame(name: String) -> void:
	await process_frame
	if capture:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var output := "res://build/escort-%dx%d-%s.jpg" % [image.get_width(), image.get_height(), name]
		_check(image.save_jpg(output, 0.94) == OK, "Save capture " + name)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
