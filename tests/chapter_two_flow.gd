extends SceneTree

const Model = preload("res://stage_model.gd")
const Stage = preload("res://stage.gd")
const Escort = preload("res://escort_run.gd")
const Town = preload("res://town_street.gd")
const Gate = preload("res://town_gate.gd")
const Cutscene = preload("res://town_cutscene.gd")
const Rehearsal = preload("res://town_rehearsal.gd")
const SCENE = preload("res://stage.tscn")
const Paper = preload("res://paper_enemies.gd")

var stage: Stage
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()
var capture_dir := "res://build"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_dir = argument.trim_prefix("--capture-dir=")
	_mechanics()
	_check_encounters()
	_check_gate_escape()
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
	_click_button("剧情模式")
	stage._pick_chapter(1)
	_click_button("开始关卡")
	_check(stage.model.state == Model.State.PREPARE and stage.model.escort.traveler.x == 0.0, "Escort starts with a count-in")
	_check(stage.arena._town_street == null, "The town does not allocate a 3D render target at the forest entry")
	await _frame("start")
	if capture:
		await _traveler_frames()
		stage._start_escort(false)
	_process_ticks(ceili(Model.PREP / Model.STEP) + 1)
	stage.model.escort.charms = 1
	_hit_for_test(stage.model)
	_process_ticks(32)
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
	stage._arena_state_changed()
	_hit_for_test(lost)
	_process_ticks(1)
	var fail_time := lost.time
	_check(lost.state == Model.State.LOST and stage.arena.holds_escort_result() and not stage.cover.visible,
		"The last charm freezes combat before showing the result")
	await _frame("last-charm")
	var contact_age: float = stage.arena._escort_hurt.age
	stage._lose_focus()
	_process_ticks(36)
	_check(stage.arena._escort_hurt.age == contact_age and lost.time == fail_time and not stage.cover.visible,
		"Focus loss freezes the final impact and the pending result")
	stage._gain_focus()
	_process_ticks(15)
	_check(not stage.cover.visible and lost.time == fail_time, "The final impact gets its full moment with combat frozen")
	_process_ticks(16)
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
	await _play(true, "checkpoint-", true)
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
	var badger := _bridge_warning(game)
	game.position = escort.traveler - Vector2(63, 0)
	_process_ticks(1)
	_check(not escort.blocked.is_empty(), "Wait for the stationary traveler capture")
	await _frame("bridge-warning")
	_strike_rush(game, badger, Vector2.DOWN)
	_process_ticks(3)
	_check(escort.charms == 2 and stage.arena.escort_hurt_strength() > 0.0 and "2/3" in stage.lamp_label.text
		and stage.escort_hurt_audio.playing == not stage.muted, "The same tick updates the charm count and gives the hurt cue")
	await _frame("bridge-hurt")
	_process_ticks(28)
	escort.protected_until = -1.0
	escort.shield(game)
	_process_ticks(1)
	await _frame("ward")
	_strike_rush(game, badger, Vector2.DOWN)
	_process_ticks(3)
	_check(escort.charms == 2 and stage.arena.escort_hurt_strength() == 0.0
		and stage.escort_block_audio.playing == not stage.muted, "A blocked charge plays its own cue without staggering the traveler")
	await _frame("bridge-block")
	escort.traveler = Vector2(Escort.GATE - 225.0, Escort.trail_y(Escort.GATE - 225.0))
	game.position = escort.traveler - Vector2(64, 0)
	var lantern := escort._arrive(game, Escort.Kind.LANTERN, 1.0)
	lantern.unit.position = escort.traveler + Vector2(21, -10)
	escort._arrive(game, Escort.Kind.SHIELD, -1.0)
	escort.finish(game)
	_process_ticks(3)
	_check(stage.feedback == "护符碎裂", "A checkpoint cue cannot bury a same-step charm loss")
	await _frame("gate-hurt")

func _hit_for_test(game: Model) -> void:
	game.escort._hurt(game, game.escort.traveler - Vector2(20, 0), Vector2.RIGHT, Escort.Kind.SHIELD)

func _strike_rush(game: Model, badger: Escort.Threat, direction: Vector2) -> void:
	var foot := game.escort.traveler
	badger.rush = Escort.Rush.CHARGE
	badger.struck = false
	badger.previous = foot - direction * 46.0
	badger.unit.position = foot + direction * 14.0
	badger.target = foot + direction * 100.0
	badger.until = game.time + 1.0
	game.escort.finish(game)

func _escort_model() -> Model:
	var game := Model.new(true)
	game.start_escort(false)
	game.begin(false)
	game.escort._next = Escort.ENCOUNTERS.size()
	return game

func _bridge_warning(game: Model) -> Escort.Threat:
	var escort := game.escort
	escort._next = Escort.ENCOUNTERS.size()
	escort.traveler = Vector2(1910, Escort.trail_y(1910))
	var threat := escort._arrive(game, Escort.Kind.BADGER, -1.0)
	var line := escort.traveler + Vector2(Escort.RUSH_CLEARANCE + 0.25, 0)
	threat.start = line + Vector2(0, -47)
	threat.target = line + Vector2(0, 47)
	threat.facing = threat.start.direction_to(threat.target)
	threat.unit.position = threat.start
	threat.rush = Escort.Rush.WARN
	threat.until = game.time + Paper.RUSH_WARNING
	escort.active_badger = threat
	return threat

func _mechanics() -> void:
	var game := Model.new()
	game.start_escort(false)
	_check(game.cast(Vector2.RIGHT) == null, "The count-in blocks attacks")
	_check_lantern_and_shield()
	_check_rush()

	var ward := _escort_model()
	ward.equipped = 2
	ward.position = ward.escort.traveler - Vector2(165, 0)
	ward.cast(Vector2.RIGHT)
	_model_ticks(ward, 7)
	_check(ward.escort.shield_until < ward.time, "Playing the bell does not guard before its wave arrives")
	for index in range(24):
		if ward.escort.shield_until > ward.time:
			break
		_model_ticks(ward, 1)
	_check(is_equal_approx(ward.escort.shield_until - ward.time, 1.5 * Model.BEAT),
		"Ward expires one and a half beats after wave contact")
	_model_ticks(ward, ceili(Model.BEAT / Model.STEP) + 1)
	_check(ward.escort.shield_until > ward.time, "The guard still covers after one beat")
	_hit_for_test(ward)
	_check(ward.escort.charms == 3 and ward.escort.shields_used == 1 and ward.escort.shield_until < ward.time, "The ward absorbs exactly one attack")
	_hit_for_test(ward)
	_hit_for_test(ward)
	_check(ward.escort.charms == 2, "Post-impact protection prevents immediate double loss")

	var expired := _escort_model()
	expired.equipped = 2
	expired.position = expired.escort.traveler
	var ordinary := expired.cast(Vector2.RIGHT, 0.20)
	_model_ticks(expired, 25)
	_check(ordinary != null and not ordinary.on_beat and expired.escort.shield_until < expired.time,
		"An off-beat bell cast does not guard the traveler")
	_model_ticks(expired, 2 * ceili(Model.BEAT / Model.STEP) - 25 + 5)
	expired.position = expired.escort.traveler
	expired.cast(Vector2.RIGHT)
	_model_ticks(expired, 1)
	_check(expired.escort.shield_until > expired.time, "The later on-beat cast applies a fresh ward")
	_model_ticks(expired, ceili(1.5 * Model.BEAT / Model.STEP) + 1)
	_hit_for_test(expired)
	_check(expired.escort.charms == 2 and expired.escort.shields_used == 0, "An expired ward no longer absorbs an attack")
	_check_contact_events()

func _check_contact_events() -> void:
	for shielded in [false, true]:
		var game := _escort_model()
		var escort := game.escort
		var badger := escort._arrive(game, Escort.Kind.BADGER, -1.0)
		if shielded:
			escort.shield(game)
		_strike_rush(game, badger, Vector2.DOWN)
		var impact := game.events.back() as Dictionary
		_check(impact.get("kind") == ("escort_block" if shielded else "escort_hurt")
			and impact.get("contact") == escort.traveler and impact.get("direction") == Vector2.DOWN
			and impact.get("attacker") == Escort.Kind.BADGER and impact.get("charms_after") == (3 if shielded else 2),
			"The same swept contact reports source direction and either a brace or a charm lost")
		if not shielded:
			var event_count := game.events.size()
			_strike_rush(game, badger, Vector2.UP)
			_check(game.events.size() == event_count and escort.charms == 2, "Protection ignores repeated contact feedback")
	for attacker in [Escort.Kind.LANTERN, Escort.Kind.SHIELD]:
		var game := _escort_model()
		var escort := game.escort
		var threat := escort._arrive(game, attacker, 1.0)
		var at := escort.traveler + Vector2(18, -8)
		threat.unit.position = at
		escort.finish(game)
		var impact := game.events.back() as Dictionary
		_check(impact.get("kind") == "escort_hurt" and impact.get("contact") == at
			and impact.get("direction") == at.direction_to(escort.traveler) and impact.get("attacker") == attacker,
			"Contact from a lantern or shield uses its actual position")

func _check_lantern_and_shield() -> void:
	var game := _escort_model()
	var escort := game.escort
	var lantern := escort._arrive(game, Escort.Kind.LANTERN, -1.0)
	var shield := escort._arrive(game, Escort.Kind.SHIELD, -1.0)
	lantern.unit.position = Vector2(96, 12)
	shield.unit.position = Vector2(278, 76)
	lantern.unit.speed = 0.0
	shield.unit.speed = 0.0
	game.position = Vector2(26, 12)
	game.equipped = 0
	game.cast(Vector2.RIGHT)
	_model_ticks(game, 11)
	_check(lantern.fuse_at < INF and escort.blocked.is_empty(), "A beat lights the lantern without stopping the traveler")
	escort.traveler = Vector2(258, 10)
	_model_ticks(game, 116)
	var blasts := game.events.filter(func(event: Dictionary) -> bool: return event.kind == "endless_lantern_burst")
	_check(blasts.size() == 1 and not shield.shield_intact and shield.unit.health <= 0.0,
		"The lantern bursts exactly once and destroys a full shield")
	_check(escort.charms == 3 and escort.traveler.x > 258.0, "The allied traveler can walk through the burst")

	var block := _escort_model()
	var guard := block.escort._arrive(block, Escort.Kind.SHIELD, 1.0)
	var shot := block.cast(Vector2.RIGHT)
	block._push(guard.unit, -guard.facing, shot.force, shot.chain, Color.WHITE, shot)
	_check(guard.shield_intact and is_equal_approx(guard.unit.health, 3.30), "A frontal hit is reduced by a live shield")
	block._push(guard.unit, guard.facing, shot.force, shot.chain, Color.WHITE, shot)
	_check(not guard.shield_intact, "Attacking the rear opens the shield")
	var chained := block.escort._arrive(block, Escort.Kind.SHIELD, -1.0)
	block._push(chained.unit, -chained.facing, 450.0, shot.chain, Color.WHITE)
	_check(not chained.shield_intact, "A chain hit opens the shield from the front")

	var contact := _escort_model()
	var bump := contact.escort._arrive(contact, Escort.Kind.LANTERN, 1.0)
	bump.unit.position = contact.escort.traveler + Vector2(19, 0)
	_model_ticks(contact, 4)
	_check(contact.escort.charms == 2 and contact.escort.traveler.x > 0 and contact.escort.blocked.is_empty(),
		"A live lantern costs one charm on contact while the traveler keeps walking")

func _check_rush() -> void:
	var game := _escort_model()
	var escort := game.escort
	var threat := _bridge_warning(game)
	_model_ticks(game, 16)
	var held := escort.traveler
	_check(not escort.blocked.is_empty() and threat.rush == Escort.Rush.WARN, "The traveler waits before entering a marked line")
	_model_ticks(game, 12)
	_check(escort.traveler == held, "He waits outside the line during wind-up")
	game.position = threat.start - Vector2(90, 0)
	game.equipped = 1
	var shot := game.cast(Vector2.RIGHT)
	_check(shot != null and not shot.on_beat, "This suona counter is off beat")
	_model_ticks(game, 20)
	_check(escort.active_badger == null and threat.rush == Escort.Rush.RECOVER and escort.traveler.x > held.x,
		"An offbeat suona shot interrupts and immediately opens the route")

	var dodge := _escort_model()
	var dodged := _bridge_warning(dodge)
	var reserve := dodge.escort._arrive(dodge, Escort.Kind.BADGER, 1.0)
	reserve.ready_at = 0.0
	var target := dodged.target
	dodge.position = dodge.escort.traveler + Vector2(-70, 0)
	_model_ticks(dodge, 35)
	_check(dodge.escort.active_badger == dodged and reserve.rush == Escort.Rush.HUNT, "Only one badger telegraphs at a time")
	_model_ticks(dodge, 120)
	_check(dodged.target == target and dodge.escort.traveler.x > 1910.0 and dodge.escort.charms == 3,
		"The charge follows its locked line and the traveler moves after it has passed")

	for instrument in [0, 2]:
		var counter := _escort_model()
		var active := _bridge_warning(counter)
		counter.equipped = instrument
		counter.position = active.start + Vector2(-55, 0)
		var timed := counter.cast(Vector2.RIGHT)
		_model_ticks(counter, 12)
		_check(timed != null and timed.on_beat and active.rush == Escort.Rush.RECOVER,
			"Either other instrument can stop the rush on beat")

func _check_encounters() -> void:
	var counts := {Escort.Kind.LANTERN: 0, Escort.Kind.SHIELD: 0, Escort.Kind.BADGER: 0}
	var game := _escort_model()
	var escort := game.escort
	escort._next = 0
	while escort._next < Escort.ENCOUNTERS.size():
		var trigger: float = Escort.ENCOUNTERS[escort._next][0]
		escort.traveler = Vector2(trigger, Escort.trail_y(trigger))
		escort.step(game, Model.STEP)
		for threat in escort.threats.values():
			counts[threat.kind] += 1
		escort.threats.clear()
		game.monsters.clear()
	_check(Escort.ENCOUNTERS.size() == 15 and counts.values() == [5, 5, 5], "The forest schedules only the three new kinds, five of each")
	var restart := Model.new()
	restart.start_escort(true)
	_check(Escort.ENCOUNTERS[restart.escort._next][0] == 2780.0, "Bridge retry starts with the first town-outskirts encounter")

func _check_gate_escape() -> void:
	var game := _escort_model()
	var escort := game.escort
	escort.traveler = Vector2(Escort.GATE - 3.0, Escort.trail_y(Escort.GATE - 3.0))
	var pursuer := escort._arrive(game, Escort.Kind.BADGER, -1.0)
	pursuer.unit.position = escort.traveler - Vector2(185, 20)
	pursuer.ready_at = INF
	_model_ticks(game, 10)
	_check(game.state == Model.State.WON and escort.threats.has(pursuer.unit.id),
		"Entering the gate wins with an active pursuer still behind")

func _play(defensive: bool, capture_prefix := "", mixed := false) -> void:
	var game := stage.model
	var escort := game.escort
	var used: Array[int] = []
	var guarded := false
	var rush_frame := false
	var mix_frame := false
	var gate_frame := false
	var crossing_frame := false
	var approach_frame := false
	var doorway_frame := false
	for index in range(14000):
		if game.state in [Model.State.WON, Model.State.LOST]:
			break
		var intent := _decide(escort, defensive, mixed)
		var point: Vector2 = intent.point
		var destination: Vector2 = intent.destination
		var instrument: int = intent.instrument
		if stage._live():
			game.position = escort.walkable(game.position.move_toward(destination, Model.PLAYER_SPEED * Model.STEP), game.position)
		var distance := game.position.distance_to(point)
		if instrument >= 0 and game.state == Model.State.FIGHT:
			stage._equip(instrument)
			var in_reach := distance < float(game.instrument(instrument).reach) - 16.0
			var beat_ok := instrument == 1 or (Model.beat_near(game.phase) and roundi(game.phase / Model.BEAT) != game.last_good_beat)
			if in_reach and beat_ok and game.time >= game.ready_at[instrument] and game.time >= game.last_fire + 0.222:
				var before := game.notes
				_shoot(point)
				if game.notes > before and instrument not in used:
					used.append(instrument)
		if capture and not rush_frame and escort.active_badger != null and Escort._on_bridge(escort.traveler.x):
			var warning := escort.active_badger
			if Escort._on_bridge(warning.start.x) and Escort._on_bridge(warning.target.x) \
					and absf(warning.start.y - Escort.trail_y(warning.start.x)) <= 56.0 \
					and absf(warning.target.y - Escort.trail_y(warning.target.x)) <= 56.0:
				rush_frame = true
				await _frame(capture_prefix + "rush-line")
		if capture and not mix_frame and escort.threats.values().any(func(t: Escort.Threat) -> bool: return t.kind == Escort.Kind.LANTERN) 				and escort.threats.values().any(func(t: Escort.Threat) -> bool: return t.kind == Escort.Kind.SHIELD):
			mix_frame = true
			await _frame(capture_prefix + "mixed")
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
		guarded = guarded or escort.shield_until > game.time
		if index % 300 == 0:
			await process_frame
	_check(game.state == Model.State.WON and escort.traveler.x == Escort.GATE, "The escort reaches the town")
	_check(escort._next == Escort.ENCOUNTERS.size(), "All scheduled threats have appeared by the gate")
	_check(not defensive or 2 in used, "The close escort route uses the bells")
	_check(not mixed or (used.size() == 3 and escort.interrupted > 0 and guarded),
		"The checkpoint route uses all three tools, stops a charge and guards the traveler")
	print("ESCORT ", "mixed from bridge" if mixed else "close guard" if defensive else "forward pipa", ": ",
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

func _decide(escort: Escort, defensive: bool, mixed: bool) -> Dictionary:
	var traveler := escort.traveler
	var desired := traveler + (Vector2(-24, 26) if defensive else Vector2(92, 14))
	var target := Vector2.ZERO
	var instrument := -1
	var score := INF
	for threat in escort.threats.values():
		if threat.unit.health <= 0.0 or threat.fuse_at < INF or threat.depart_at < INF:
			continue
		var at: Vector2 = threat.unit.position
		var priority := at.distance_to(traveler) - (75.0 if threat == escort.active_badger else 0.0)
		if at.x < traveler.x - 185.0 or priority > score:
			continue
		if defensive and not mixed and at.distance_to(traveler) > 148.0 and threat != escort.active_badger:
			continue
		target = at
		score = priority
		if mixed and threat.kind == Escort.Kind.BADGER:
			instrument = 1 if threat == escort.active_badger else -1
		elif mixed and at.distance_to(traveler) > 137.0:
			instrument = 0
			if threat.shield_intact:
				desired = at + threat.facing.orthogonal() * 86.0 * -threat.flank
		elif defensive:
			instrument = 2 if at.distance_to(desired) <= 129.0 or threat != escort.active_badger else 1
		elif threat.kind == Escort.Kind.BADGER:
			instrument = 1
		else:
			instrument = 0
			if threat.shield_intact:
				desired = at + threat.facing.orthogonal() * 86.0 * -threat.flank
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
		var output := capture_dir.path_join("escort-%dx%d-%s.jpg" % [image.get_width(), image.get_height(), name])
		_check(image.save_jpg(output, 0.94) == OK, "Save capture " + name)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
