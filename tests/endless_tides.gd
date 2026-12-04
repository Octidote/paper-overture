extends SceneTree

const Model = preload("res://stage_model.gd")
const Run = preload("res://endless_run.gd")
const Stage = preload("res://stage.gd")
const Scene = preload("res://stage.tscn")
const Audio = preload("res://impact_audio.gd")

var failures := 0
var capture_dir := "res://build"

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_dir = argument.trim_prefix("--capture-dir=")
	call_deferred("_verify")

func _verify() -> void:
	var args := OS.get_cmdline_user_args()
	var capture_only := "--capture-map" in args
	if not capture_only:
		_schedule()
		_chain_damage()
		_shields()
		_badgers()
		for instrument in range(3):
			_lantern_clear(instrument)
			_survival_route(instrument)
	if capture_only or "--capture" in args:
		await _capture()
	if failures == 0:
		if capture_only:
			print("PASS endless tides map capture: town, mixed crowd and lantern burst")
		else:
			print("PASS endless tides: schedule, six enemy types, collision damage, 3 clears and 3 normal five-minute routes")
	quit(0 if failures == 0 else 1)

func _isolated(instrument := 1) -> Run:
	var run := Run.new(instrument)
	run.begin(false)
	run._spawn_at = INF
	return run

func _schedule() -> void:
	var run := Run.new()
	run._random.seed = 482
	for index in range(3):
		run.monsters.clear()
		run.survival = 90.0 + index * 30.0
		run._spawn_group()
		_check(run.monsters.size() == 6 and run.monsters.any(func(enemy: Model.Monster) -> bool: return enemy.kind == index + 3),
			"Each new kind gets a small introduction")
	var order: Array[int] = []
	for index in range(4):
		for offset: float in [0.0, 2.5, 5.0]:
			run.monsters.clear()
			run.survival = 180.0 + 10.0 * index + offset
			run._spawn_group()
			_check(run.monsters.size() == (12 if offset == 0.0 else 6), "A tide spawns its main formation and two flanks")
			if offset == 0.0:
				order.append(run.tide)
				_check(run.monsters.any(func(enemy: Model.Monster) -> bool: return enemy.kind >= Run.Kind.LANTERN),
					"A main formation contains its special enemy")
			else:
				for enemy in run.monsters:
					_check(enemy.health == Run.HEALTH[enemy.kind], "Late regular enemies keep their base health")
		_check(run._spawn_at == 190.0 + index * 10.0, "Five seconds between the last reinforcement and next tide")
	_check(order == [Run.Tide.LANTERNS, Run.Tide.SHIELDS, Run.Tide.CHARGE, Run.Tide.MIXED], "Main tide rotation is deterministic")
	run.position = Vector2(22, 22)
	run.monsters.clear()
	for index in range(9):
		run.survival = run._spawn_at
		run._spawn_group()
	_check(run.monsters.size() == Run.MAX_ENEMIES and run.monsters.all(
		func(enemy: Model.Monster) -> bool: return Run.WORLD.has_point(enemy.position)),
		"Spawning a formation from a map corner remains bounded")

func _chain_damage() -> void:
	var run := _isolated()
	run.damage_scale = 3.0
	var leader := run.spawn(run.position + Vector2(55, 0), Run.Kind.PAPER)
	var target := run.spawn(leader.position + Vector2(29, 0), Run.Kind.HEAVY)
	var shot := run.cast(Vector2.RIGHT)
	run._push(leader, Vector2.RIGHT, 500.0, shot.chain, Color.WHITE, shot)
	run._resolve_chain_hits()
	run._resolve_chain_hits()
	_check(is_equal_approx(target.health, 0.5) and run.best_chain == 1,
		"Chain damage is 75 percent of its original attack, exactly once per chain member")
	_check(is_equal_approx(leader.vanish_at - run.time, 0.35), "The defeated leader keeps its collision window")
	run.position = leader.position
	target.position += Vector2(150, 0)
	run._finish_units()
	_check(run.stamina == Run.MAX_STAMINA, "A flying defeated enemy cannot damage the player")

func _shields() -> void:
	var run := _isolated()
	var shield := run.spawn(run.position + Vector2(124, 0), Run.Kind.SHIELD) as Run.PaperEnemy
	var follower := run.spawn(shield.position + Vector2(30, 18), Run.Kind.PAPER) as Run.PaperEnemy
	follower.formation_leader = shield
	follower.formation_offset = follower.position - shield.position
	var shot := run.cast(Vector2.RIGHT)
	run._push(shield, Vector2.RIGHT, shot.force, shot.chain, Color.WHITE, shot)
	run._push(follower, Vector2.RIGHT, shot.force, shot.chain, Color.WHITE, shot)
	_check(shield.shield_intact and is_equal_approx(shield.health, 3.30)
		and shield.velocity.length() < shot.force * 0.31, "The shield softens a frontal hit")
	_check(is_equal_approx(follower.health, -0.10), "A follower takes a reduced frontal hit")
	run._push(shield, Vector2.LEFT, shot.force, shot.chain, Color.WHITE, shot)
	_check(not shield.shield_intact and _event_count(run, "endless_shield_break") == 1, "A rear shot breaks the shield")
	var next := run.spawn(run.position + Vector2(124, 65), Run.Kind.SHIELD) as Run.PaperEnemy
	run._push(next, Vector2.RIGHT, 460.0, shot.chain, Color.WHITE)
	_check(not next.shield_intact, "A flying enemy breaks a frontal shield")

func _badgers() -> void:
	var run := _isolated()
	var badger := run.spawn(run.position + Vector2(158, 0), Run.Kind.BADGER) as Run.PaperEnemy
	var reserve := run.spawn(run.position + Vector2(165, -58), Run.Kind.BADGER) as Run.PaperEnemy
	_step(run, 1)
	var endpoint := badger.rush_to
	_check(badger.rush == Run.Rush.WARN and reserve.rush == Run.Rush.HUNT, "Only one badger warns at a time")
	run.state = Model.State.CHOOSE
	run.tick(2.0)
	_check(badger.rush == Run.Rush.WARN and badger.rush_to == endpoint, "Upgrade pause freezes both deadline and path")
	run.state = Model.State.FIGHT
	_step(run, 115, Vector2.UP)
	_check(badger.rush_to == endpoint and run.stamina == Run.MAX_STAMINA, "A locked charge can be dodged laterally")
	for instrument in range(3):
		var counter := _isolated(instrument)
		var threat := counter.spawn(counter.position + Vector2(103, 0), Run.Kind.BADGER) as Run.PaperEnemy
		_step(counter, 1)
		if instrument == 1:
			counter.phase += 0.20
		var shot := counter.cast(Vector2.RIGHT)
		_step(counter, 19)
		_check(shot != null and threat.rush == Run.Rush.RECOVER and _event_count(counter, "endless_charge_stop") == 1,
			"Suona or a timed attack from either other instrument intercepts the rush")
	var edge := _isolated(0)
	edge.position = Vector2(22, 500)
	var corner := edge.spawn(edge.position + Vector2(151, 0), Run.Kind.BADGER) as Run.PaperEnemy
	_step(edge, 1)
	_check(corner.rush_to.x == 14.0, "The charge line clips at the map boundary")
	_step(edge, 116, Vector2.DOWN)
	_check(Run.WORLD.has_point(corner.position), "Resolving the clipped charge leaves the badger on the map")

func _lantern_clear(instrument: int) -> void:
	var run := _isolated(instrument)
	run.phase = Model.PREP + ceili(200.0 / Model.BEAT) * Model.BEAT
	run.time = run.phase
	run.survival = run.phase - Model.PREP
	run.level = 8
	var origin := run.position
	var lantern := run.spawn(origin + Vector2(60, 0), Run.Kind.LANTERN) as Run.PaperEnemy
	lantern.speed = 0.0
	var shot := run.cast(Vector2.RIGHT)
	var drift := shot.force * (1.0 - exp(-2.95 * Run.LANTERN_FUSE)) / 2.95
	var center := lantern.position + Vector2(drift + 32.0, 0)
	for offset in [Vector2(-13, -70), Vector2(14, -87), Vector2(64, -63), Vector2(17, 78),
			Vector2(55, 71), Vector2(-4, 89)]:
		run.spawn(center + offset, Run.Kind.PAPER).speed = 0.0
	var shield := run.spawn(center + Vector2(83, 24), Run.Kind.SHIELD) as Run.PaperEnemy
	shield.speed = 0.0
	var extra := run.spawn(center + Vector2(55, -82), Run.Kind.LANTERN) as Run.PaperEnemy
	extra.speed = 0.0
	_step(run, 17)
	_check(lantern.fuse_at < INF and extra.fuse_at == INF, "A well-timed hit primes only its lantern")
	var deadline := lantern.fuse_at
	run.state = Model.State.CHOOSE
	run.tick(2.0)
	_check(lantern.fuse_at == deadline and _event_count(run, "endless_lantern_burst") == 0, "The fuse freezes during upgrades")
	run.state = Model.State.FIGHT
	_step(run, 111)
	_check(_event_count(run, "endless_lantern_burst") == 1 and not shield.shield_intact and extra.fuse_at == INF,
		"The burst breaks the shield without recursively lighting nearby lanterns")
	_check(run.clears >= 6 and run.notes == 1, "One timed cast clears the lantern and at least five other enemies")
	print("Lantern clear ", run.instrument(instrument).title, ": ", run.clears - 1, " enemies in addition to the lantern")

func _survival_route(instrument: int) -> void:
	var run := Run.new(instrument)
	run._random.seed = 482
	run.begin()
	var course := [Vector2(2080, 1200), Vector2(2120, 1580), Vector2(1780, 1670),
		Vector2(1460, 1460), Vector2(1470, 1090), Vector2(1770, 1000)]
	var waypoint := 0
	var footwork := Vector2.ZERO
	var themes: Dictionary = {}
	var peak := 0
	var wounds := 0
	var bursts := 0
	for tick in range(ceili(305.0 / Model.STEP)):
		if run.state == Model.State.LOST or run.survival >= 300.0:
			break
		if run.state == Model.State.CHOOSE:
			if run.needs_branch(instrument):
				run.choose_branch(instrument, 0)
			else:
				run.choose(instrument)
		if tick % 8 == 0:
			if run.position.distance_to(course[waypoint]) < 36.0:
				waypoint = (waypoint + 1) % course.size()
			footwork = _dodge(run, course[waypoint])
			_aim_and_cast(run, footwork)
		run.tick(Model.STEP, footwork)
		for event in run.events:
			match event.kind:
				"endless_tide": themes[event.tide] = true
				"endless_hurt": wounds += 1
				"endless_lantern_burst": bursts += 1
		run.events.clear()
		peak = maxi(peak, run.monsters.size())
	_check(run.survival >= 300.0 and run.stamina > 0 and run.ranks[instrument] == 2
		and themes.size() == 4 and bursts > 0 and peak <= Run.MAX_ENEMIES,
		"The chosen instrument reaches five minutes and uses the real tide's lanterns with damage enabled")
	print("Normal route ", run.instrument(instrument).title, ": ", snappedf(run.survival, 0.1), " s, ",
		run.level, " levels, ", wounds, " hits taken, ", run.clears, " clears, ", bursts, " lantern bursts, peak ", peak)

func _dodge(run: Run, fallback: Vector2) -> Vector2:
	var target := fallback
	var best_drop := 235.0
	for drop in run.drops:
		var distance := drop.position.distance_to(run.position)
		if distance >= 28.0 and distance < best_drop:
			target = drop.position
			best_drop = distance
	var best_score := -INF
	var choice := Vector2.ZERO
	var desired := run.position.direction_to(target)
	for index in range(13):
		var heading := Vector2.ZERO if index == 12 else Vector2.from_angle(TAU * index / 12.0)
		var destination := run.position + heading * 107.0
		var score := desired.dot(heading) * 65.0
		for enemy in run.monsters:
			if enemy.health <= 0.0 or enemy.position.distance_squared_to(run.position) > 245.0 * 245.0:
				continue
			var gap := destination.distance_to(enemy.position)
			var close := Geometry2D.get_closest_point_to_segment(enemy.position, run.position, destination)
			score -= pow(maxf(0.0, 115.0 - gap), 2.0) * 0.058
			score -= pow(maxf(0.0, 50.0 - close.distance_to(enemy.position)), 2.0) * 0.17
		if run.active_badger != null:
			var charge := run.active_badger
			var line := Geometry2D.get_closest_point_to_segment(destination, charge.position, charge.rush_to)
			score -= pow(maxf(0.0, 63.0 - destination.distance_to(line)), 2.0) * 0.4
		if score > best_score:
			choice = heading
			best_score = score
	return choice

func _aim_and_cast(run: Run, move: Vector2) -> void:
	if run.state != Model.State.FIGHT or not Model.beat_near(run.phase) or roundi(run.phase / Model.BEAT) == run.last_good_beat:
		return
	var best := -INF
	var target: Run.PaperEnemy
	var reach: float = run.instrument(run.equipped).reach
	for enemy: Run.PaperEnemy in run.monsters:
		var distance := run.position.distance_to(enemy.position)
		if distance > reach or enemy.health <= 0.0 or enemy.fuse_at < INF:
			continue
		var score := -distance + (200.0 if enemy.kind == Run.Kind.LANTERN else 0.0)
		if enemy.shield_intact and enemy.position.direction_to(run.position).dot(enemy.facing) >= 0.5:
			score -= 110.0
		if score > best:
			best = score
			target = enemy
	if target != null:
		run.cast_moving(run.position.direction_to(target.position), 0.0, move)

func _capture() -> void:
	var stage := Scene.instantiate() as Stage
	stage.settings_path = ""
	stage.progress_path = ""
	stage.endless_record_path = ""
	root.add_child(stage)
	stage.set_process(false)
	stage._open_endless_picker()
	stage._new_round(1)
	var run := stage.endless
	run.begin(false)
	run.time = 210.0
	run.phase = Model.PREP + 210.0
	run._spawn_at = INF
	run.survival = 210.0
	var origin := run.position
	stage._process(0.0)
	await _frame("town-quiet")
	var lantern := run.spawn(origin + Vector2(165, -125), Run.Kind.LANTERN) as Run.PaperEnemy
	for offset in [Vector2(240, -82), Vector2(230, -163)]:
		run.spawn(origin + offset, Run.Kind.SHIELD)
	run.spawn(origin + Vector2(-76, -160), Run.Kind.BADGER)
	for offset in [Vector2(276, -130), Vector2(280, -75), Vector2(278, -147), Vector2(303, -99),
			Vector2(50, -126), Vector2(103, 138), Vector2(-37, 110), Vector2(81, -214)]:
		run.spawn(origin + offset, Run.Kind.PAPER)
	for index in range(36):
		var radial := Vector2.from_angle(index * 2.39996)
		run.spawn(origin + radial * (212.0 + index * 6.8), index % 3)
		if index % 4 == 0:
			run._drop(origin + radial.rotated(0.12) * (233.0 + index * 6.8), 1 + index % 3)
	run.tick(Model.STEP)
	lantern.fuse_at = run.time + Run.LANTERN_FUSE * 0.53
	stage._process(0.0)
	_check(stage.impact_audio._threat.stream == Audio.THREAT_CUES["endless_charge_warn"], "Charge warning selects its own sound")
	await _frame("mixed")
	run.stamina = 1
	stage._update_hud()
	await _frame("one-stamina")
	run.stamina = Run.MAX_STAMINA
	stage._update_hud()
	stage._process(0.10)
	stage._process(0.10)
	_check(stage.impact_audio._break.stream == Audio.BREAK_CUES["endless_lantern_burst"], "The lantern burst selects the prominent impact sound")
	await _frame("lantern-core")
	stage._process(0.065)
	await _frame("burst")
	stage._process(0.075)
	await _frame("shield-split")
	await _capture_chain(stage, run)
	await _capture_silhouettes(stage, run)
	stage._toggle_sound()
	_check(not stage.impact_audio._threat.playing and not stage.impact_audio._break.playing, "Muting stops the new cues")
	stage._stop_audio()
	stage.soundtrack.stop()
	await create_timer(0.25).timeout
	stage.free()
	await process_frame

func _capture_chain(stage: Stage, run: Run) -> void:
	run.monsters.clear()
	run.drops.clear()
	run.shots.clear()
	run.active_badger = null
	stage.arena.clear_effects()
	var leader := run.spawn(run.position + Vector2(83, 72), Run.Kind.PAPER)
	var first := run.spawn(leader.position + Vector2(27, 0), Run.Kind.PAPER)
	var shot := run.cast(Vector2.RIGHT)
	run.shots.clear()
	run._push(leader, Vector2.RIGHT, 560.0, shot.chain, Color.WHITE, shot)
	run._resolve_chain_hits()
	stage._process(0.0)
	_check(stage.arena._chain_contacts.size() == 1, "One resolved collision leaves one contact effect")
	stage._process(0.025)
	run.spawn(first.position + Vector2(26, 4), Run.Kind.PAPER)
	run._resolve_chain_hits()
	stage._process(0.0)
	_check(stage.arena._chain_contacts.size() == 2, "Both contacts remain visible in a two-hit chain")
	var labels := stage.arena.effects.filter(func(effect: Dictionary) -> bool: return effect.kind == "chain")
	_check(labels.size() == 1 and labels[0].count == 2, "A chain uses only its latest count label")
	await _frame("chain")
	if stage.arena._chain_contacts.size() != 2:
		return
	var contact := stage.arena._chain_contacts[0]
	var age: float = contact.age
	stage._pause()
	stage._process(0.10)
	_check(contact.age == age, "Pausing freezes collision paper")
	stage._pause()
	stage._lose_focus()
	stage._process(0.10)
	_check(contact.age == age, "Focus loss freezes collision paper")
	stage._gain_focus()
	stage._pause()
	run.state = Model.State.CHOOSE
	stage._process(0.0)
	stage._process(0.10)
	_check(contact.age == age, "The upgrade screen keeps collision paper frozen")
	run.state = Model.State.FIGHT
	stage._process(0.05)
	_check(contact.age > age, "Collision paper continues from the frozen frame")

func _capture_silhouettes(stage: Stage, run: Run) -> void:
	run.monsters.clear()
	run.drops.clear()
	run.shots.clear()
	run.active_badger = null
	stage.arena.clear_effects()
	for kind in range(Run.Kind.size()):
		var at := Run.START + Vector2(-303 + kind * 151, 37)
		var enemy := run.spawn(at, kind) as Run.PaperEnemy
		enemy.facing = Vector2.RIGHT
		if kind < Run.Kind.LANTERN:
			continue
		var changed := run.spawn(at + Vector2(0, 120), kind) as Run.PaperEnemy
		changed.facing = Vector2.RIGHT
		match kind:
			Run.Kind.LANTERN:
				changed.fuse_at = run.time + Run.LANTERN_FUSE * 0.45
			Run.Kind.SHIELD:
				changed.shield_intact = false
			Run.Kind.BADGER:
				changed.rush = Run.Rush.WARN
				var charging := run.spawn(at + Vector2(0, 240), kind) as Run.PaperEnemy
				charging.facing = Vector2.RIGHT
				charging.rush = Run.Rush.CHARGE
	stage._process(0.0)
	await _frame("silhouettes")

func _frame(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	var path := capture_dir.path_join("tides-%dx%d-%s.jpg" % [shot.get_width(), shot.get_height(), label])
	_check(shot.save_jpg(path, 0.93) == OK,
		"Capture " + label)

func _event_count(run: Run, kind: String) -> int:
	return run.events.filter(func(event: Dictionary) -> bool: return event.kind == kind).size()

func _step(run: Run, steps: int, move := Vector2.ZERO) -> void:
	for index in range(steps):
		run.tick(Model.STEP, move)

func _check(condition: bool, reason: String) -> void:
	if not condition:
		failures += 1
		push_error(reason)
