extends SceneTree

const Model = preload("res://stage_model.gd")
const Run = preload("res://endless_run.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	_pierce()
	_returning()
	_impact()
	_retreat()
	_mark()
	_mobile_ring()
	if failures == 0:
		print("PASS six endless branches: upgrade locks, alternate positioning, two ranks, timing and one-shot effects")
	quit(0 if failures == 0 else 1)

func _build(instrument: int, branch: int, second_rank := true) -> Run:
	var run := Run.new(instrument)
	run.begin(false)
	run._spawn_at = INF
	run.state = Model.State.CHOOSE
	run.experience = run.needed() + (run.needed() + 3 if second_rank else 0)
	var initial_experience := run.experience
	_check(run.needs_branch(instrument) and not run.choose(instrument) and run.experience == initial_experience,
		"An unopened branch only consumes experience on confirmation")
	_check(run.choose_branch(instrument, branch) and run.ranks[instrument] == 1
		and not run.choose_branch(instrument, 1 - branch), "First rank locks only the selected route")
	if second_rank:
		_check(run.choose(instrument) and run.ranks[instrument] == 2 and run.experience == 0, "Reach second rank exactly once")
	_check(run.state == Model.State.FIGHT and run.branches[instrument] == branch,
		"Branch choice resumes the same fight")
	return run

func _pierce() -> void:
	var run := _build(0, 0)
	var foes: Array[Model.Monster] = []
	for across in [50.0, 172.0, 280.0, 455.0]:
		foes.append(_enemy(run, Vector2(across, 0)))
	var flank := _enemy(run, Vector2(355, 39))
	var wave := run.cast(Vector2.RIGHT)
	var reach := wave.range_px
	_ticks(run, 55)
	_check(is_equal_approx(wave.range_px, reach + 120.0) and wave.hits.has(foes[3].id), "Second direct hit extends the original line once")
	_check(flank.health < 50 and not Model.reaches(wave, flank.position, flank.radius), "Third hit continues with a wider cut")
	_check(run.notes == 1 and _secondary_count(run) <= 1, "A wide cut adds neither a new press nor a recurring shot")
	var basic := _build(0, 0, false)
	for across in [50.0, 172.0, 280.0]:
		_enemy(basic, Vector2(across, 0))
	var safe := _enemy(basic, Vector2(355, 39))
	basic.cast(Vector2.RIGHT)
	_ticks(basic, 55)
	_check(safe.health == 50, "First rank keeps the line narrow")

func _returning() -> void:
	for rank_two in [false, true]:
		var run := _build(0, 1, rank_two)
		var repeat := _enemy(run, Vector2(290, 0))
		repeat.inertia = 0.0
		var outbound := run.cast(Vector2.RIGHT)
		var turn := run.position + Vector2(0, 123)
		_ticks(run, floori(outbound.range_px / outbound.speed / Model.STEP))
		run.position = turn
		_ticks(run, 2)
		var returning := _wave(run, Run.Wave.RETURN_IN)
		_check(returning != null, "Moving after the outbound shot produces one return")
		if returning == null:
			continue
		_check((returning.origin + returning.direction * returning.range_px).distance_to(turn) < 0.01,
			"Return targets the position at the turn")
		# Keep the same enemy in the return lane, then move away after the turn.
		repeat.position = returning.origin + returning.direction * 95.0
		var fresh := _enemy(run, returning.origin + returning.direction * 265.0 - run.position)
		run.position += Vector2(0, 58)
		_ticks(run, 60)
		var expected := outbound.damage * (1.0 if rank_two else 0.60)
		_check(is_equal_approx(repeat.health, 50.0 - outbound.damage - expected)
			and is_equal_approx(fresh.health, 50.0 - outbound.damage * 0.60),
			"The return hits each target once and rank two only rewards the repeat target")
		_check(run.notes == 1 and run.clean_notes == 1 and run.shots.is_empty(), "Return waves finish without a new beat or a loop")

func _impact() -> void:
	var run := _build(1, 0)
	var front := _enemy(run, Vector2(38, 0))
	_enemy(run, Vector2(57, 0))
	var last := _enemy(run, Vector2(76, 0))
	var flank := _enemy(run, Vector2(84, 59))
	var primary := run.cast(Vector2.RIGHT) as Run.EndlessShot
	_check(is_equal_approx(primary.chain.transfer, 0.95), "The impact branch uses the upgrade push transfer")
	_ticks(run, 4)
	var initial := run.events.filter(func(event: Dictionary) -> bool: return event.kind == "hit" and event.direct)
	_check(not initial.is_empty() and initial[0].monster_id == front.id
		and is_equal_approx(initial[0].force, run.instrument(1).force * 1.53 * 1.25),
		"The nearest direct hit takes the larger launch")
	_ticks(run, 28)
	_check(primary.chain.count >= 2 and (primary.chain as Run.ImpactChain).burst_origin != Vector2.INF,
		"Two contacts from the same chain mark the burst")
	_check(flank.health < 50 and last.health < 50 and run.notes == 1, "The burst catches a foe off the fan without a second press")

func _retreat() -> void:
	var run := _build(1, 1)
	var start := run.position
	var foe := _enemy(run, Vector2(-25, 0))
	var cast := run.cast_moving(Vector2.RIGHT, 0.0, Vector2.LEFT)
	_check(cast.origin == start and run.retreat_protected, "A timed cast while moving away opens the retreat guard")
	_ticks(run, 5)
	_check(run.position.x < start.x and run.stamina == 5 and not run.retreat_protected,
		"Retreat moves the player and blocks a single contact")
	foe.position = run.position + Vector2(0, 90)
	_enemy(run, Vector2(-12, 0))
	_ticks(run, 2)
	_check(run.stamina == 4, "A different contact during the same retreat still costs stamina")
	var empty := _build(1, 1, false)
	empty.cast_moving(Vector2.RIGHT, 0.0, Vector2.ZERO)
	_check(is_zero_approx(empty.retreat_left), "Standing still keeps the player in place")
	empty.time = 1.0
	empty.phase += 0.19
	empty.cast_moving(Vector2.RIGHT, 0.0, Vector2.LEFT)
	_check(is_zero_approx(empty.retreat_left), "Retreat needs an accurate beat")
	var boundary := _build(1, 1)
	boundary.position.x = 22
	_enemy(boundary, Vector2(12, 0))
	boundary.cast_moving(Vector2.RIGHT, 0.0, Vector2.LEFT)
	_ticks(boundary, 2)
	_check(is_zero_approx(boundary.retreat_left) and boundary.stamina == 4, "An immobile edge retreat supplies no guard")

func _mark() -> void:
	for rank_two in [false, true]:
		var run := _build(2, 0, rank_two)
		var start := run.position
		run.cast(Vector2.RIGHT)
		_check(run.bell_mark != null and run.bell_mark.remaining == (2 if rank_two else 1), "Timed bells schedule the right number of beats")
		run.position += Vector2(0, -240)
		var deadline := run.bell_mark.beat_at
		run.state = Model.State.CHOOSE
		run.tick(4.0)
		_check(run.bell_mark.beat_at == deadline and run.phase < deadline, "The bell mark freezes on the upgrade screen")
		run.state = Model.State.FIGHT
		_ticks(run, ceili(Model.BEAT / Model.STEP))
		_check(_wave(run, Run.Wave.SECONDARY).origin == start, "The next beat rings at the original location")
		_ticks(run, ceili(Model.BEAT / Model.STEP))
		_check(run.events.filter(func(event: Dictionary) -> bool: return event.kind == "echo").size() == (2 if rank_two else 1)
			and run.bell_mark == null and run.notes == 1, "Only the scheduled beats ring and count as one manual press")
	var replacement := _build(2, 0)
	replacement.cast(Vector2.RIGHT)
	_ticks(replacement, ceili(1.05 / Model.STEP))
	replacement.position += Vector2(0, 240)
	replacement.cast(Vector2.RIGHT)
	_check(replacement.bell_mark.source.origin == replacement.position and replacement.bell_mark.remaining == 2,
		"A new mark replaces the one with a future pulse")

func _mobile_ring() -> void:
	for rank_two in [false, true]:
		var run := _build(2, 1, rank_two)
		_ticks(run, 76, Vector2.DOWN)
		_check(run.bell_charge >= Run.WALK_CHARGE, "Walking with mobile bells charges the ring")
		var slowed := _enemy(run, Vector2(26, 0))
		_enemy(run, Vector2(-38, 14))
		_enemy(run, Vector2(-25, -34))
		var end_flank := _enemy(run, Vector2(125, 100))
		var mobile := run.cast(Vector2.RIGHT) as Run.EndlessShot
		var start := mobile.origin
		_check(mobile.wave == Run.Wave.WALK and run.bell_charge == 0.0, "A manual cast spends a full walking charge")
		_ticks(run, 90, Vector2.DOWN)
		_check(mobile.origin.y > start.y + 95.0 and mobile.hits.has(slowed.id)
			and is_equal_approx(slowed.health, 50.0 - mobile.damage), "The ring follows and directly hits a foe once")
		_check((end_flank.health < 50.0) == rank_two, "Second rank catches new arrivals with its last pulse")
		_check(run.notes == 1, "Mobile pulses do not add rhythm inputs")

func _wave(run: Run, form: int) -> Run.EndlessShot:
	for shot: Run.EndlessShot in run.shots:
		if shot.wave == form:
			return shot
	return null

func _secondary_count(run: Run) -> int:
	return run.shots.filter(func(shot: Run.EndlessShot) -> bool: return shot.wave == Run.Wave.SECONDARY).size()

func _ticks(run: Run, steps: int, move := Vector2.ZERO) -> void:
	for step in range(steps):
		run.tick(Model.STEP, move)

func _enemy(run: Run, offset: Vector2) -> Model.Monster:
	var monster := run.spawn(run.position + offset, 0)
	monster.speed = 0.0
	monster.health = 50.0
	return monster

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
