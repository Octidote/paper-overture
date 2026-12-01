extends SceneTree

const Model = preload("res://stage_model.gd")
const Endless = preload("res://endless_run.gd")

var failures := 0

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func opening_chain() -> void:
	var current := Model.new()
	current.begin(false)
	for _step in range(60):
		current.tick(Model.STEP, Vector2(-1, -1))
	var opening := current.cast(Vector2.from_angle(-3.375))
	check(opening != null and opening.on_beat, "Opening shot missed the expected beat.")
	for _step in range(220):
		current.tick(Model.STEP)
	check(current.best_chain == 2 and current.clears == 3, "Opening chain did not remove three monsters.")

func _probe(index: int, at: Vector2) -> bool:
	var game := Model.new()
	game.begin(false)
	game.equipped = index
	game.position = Vector2(400, 270)
	var shot := game.cast(Vector2.RIGHT, 0.20)
	shot.travel = shot.range_px
	var paper := Model.Monster.new()
	paper.position = at
	return Model.contains(shot, paper)

func story_instrument_balance() -> void:
	var story := Model.new(true)
	story.begin(false)
	story.position = Vector2(400, 270)
	story.equipped = 2
	var bell := story.cast(Vector2.UP, 0.20)
	bell.travel = bell.range_px
	check(is_equal_approx(bell.range_px, 170.0) and is_equal_approx(bell.speed, 1050.0),
		"Story bells use the tuned reach and wave speed")
	check(Model.reaches(bell, story.position + Vector2(170, 0), 0.0)
		and Model.reaches(bell, story.position + Vector2(-164, 0), 0.0)
		and not Model.reaches(bell, story.position + Vector2(0, 170.5), 0.0), "The bell boundary is radial")

	story.equipped = 0
	check(story.cast(Vector2.RIGHT, 0.409) == null, "Switching does not bypass the shared 0.21 second gap")
	var pipa := story.cast(Vector2.RIGHT, 0.41)
	pipa.travel = pipa.range_px
	check(is_equal_approx(pipa.width, 22.0) and is_equal_approx(pipa.range_px, 365.0)
		and is_equal_approx(pipa.force, 480.0), "The story pipa is wider at its existing range and force")
	check(Model.reaches(pipa, story.position + Vector2(250, 22), 0.0)
		and not Model.reaches(pipa, story.position + Vector2(250, 22.5), 0.0), "The pipa line ends at its configured half width")

	story.equipped = 1
	var suona := story.cast(Vector2.RIGHT, 0.74)
	check(is_equal_approx(suona.range_px, 222.0) and is_equal_approx(suona.force, 720.0)
		and is_equal_approx(story.cooldown(1), 0.48), "The suona retains its strong push and cooldown")
	story.equipped = 2
	check(story.cast(Vector2.UP, 1.099) == null and story.cast(Vector2.UP, 1.10) != null,
		"Switching back preserves the bell's 0.90 second cooldown")
	story.levels[2] = 1
	check(is_equal_approx(story.cooldown(2), 0.77), "The first bell upgrade remains at 0.77 seconds")

	var endless := Endless.new()
	check(is_equal_approx(endless.instrument(0).width, 19.0) and is_equal_approx(endless.instrument(2).reach, 145.0)
		and is_equal_approx(endless.instrument(2).wave_speed, 930.0) and is_equal_approx(endless.cooldown(2), 1.04),
		"Opening a story run never changes the endless profile")

func rules() -> void:
	check(Model.beat_near(Model.BEAT - 0.100), "Early edge of beat window")
	check(Model.beat_near(Model.BEAT + 0.100), "Late edge of beat window")
	check(not Model.beat_near(Model.BEAT + 0.101), "Miss just after beat window")
	var game := Model.new()
	game.begin()
	check(game.cast(Vector2.RIGHT) == null, "Count-in rejects attacks")
	game.begin(false)
	check(game.cast(Vector2.RIGHT).on_beat, "First beat cast")
	check(game.cast(Vector2.RIGHT, 0.20) == null, "Cooldown blocks rapid repeat")
	check(game.cast(Vector2.RIGHT, Model.BEAT).on_beat, "Second beat cast")
	check(game.cast(Vector2.RIGHT, 2 * Model.BEAT).ensemble, "Third consecutive beat creates ensemble")
	check(not game.cast(Vector2.RIGHT, 3 * Model.BEAT + 0.18).on_beat and game.combo == 0, "Offbeat cast does not disable regular attacks")
	check(game.ensembles == 1 and game.clean_notes == 3 and game.notes == 4, "Only accepted casts count toward accuracy")
	check(_probe(0, Vector2(700, 275)) and not _probe(1, Vector2(700, 275)), "Pipa reaches farther than suona")
	check(_probe(1, Vector2(535, 320)) and not _probe(0, Vector2(535, 320)), "Suona covers a wider fan")
	check(_probe(2, Vector2(310, 270)) and not _probe(1, Vector2(310, 270)), "Bells reach behind the player")

	var upgrade := Model.new()
	upgrade.state = Model.State.CHOOSE
	check(upgrade.choose(2) and not upgrade.choose(2), "An upgrade is applied only once")
	check(is_equal_approx(upgrade.cooldown(2), 0.77), "Bells rank 1 reduces cooldown")
	upgrade.state = Model.State.CHOOSE
	upgrade.choose(2)
	upgrade.begin(false)
	upgrade.equipped = 2
	upgrade.cast(Vector2.RIGHT)
	for _step in range(25):
		upgrade.tick(Model.STEP)
	check(upgrade.shots.any(func(shot: Model.Shot) -> bool: return shot.echo), "Bells rank 2 launches an echo")
	check(upgrade.notes == 1 and upgrade.clean_notes == 1, "Echo is not a second beat")
	upgrade.state = Model.State.CHOOSE
	upgrade.choose(2)
	check(upgrade.levels[2] == 2 and upgrade.shield, "Full lamps give one layer of shield")
	upgrade.begin(false)
	upgrade.spawn(Model.LAMP, 0)
	upgrade.tick(Model.STEP)
	check(upgrade.lamps == 3 and not upgrade.shield, "Shield absorbs one lamp attack")
	upgrade.spawn(Model.LAMP, 0)
	upgrade.tick(Model.STEP)
	check(upgrade.lamps == 2, "Second attack consumes a lamp")
	upgrade.state = Model.State.CHOOSE
	upgrade.choose(2)
	check(upgrade.lamps == 3, "Full-rank card repairs one missing lamp")

	var loan := Model.new()
	loan.begin(false)
	loan.levels[1] = 2
	var gold := loan.cast(Vector2.RIGHT)
	check(is_equal_approx(gold.chain.transfer, 0.95), "Suona transfers upgraded collision force")
	check(is_equal_approx(gold.half_angle, 0.53 * 1.20), "Suona rank 2 widens the cone")
	var string_game := Model.new()
	string_game.begin(false)
	string_game.equipped = 0
	string_game.levels[0] = 2
	string_game.position = Vector2(420, 410)
	var first := string_game.spawn(Vector2(442, 410), 0)
	var second := string_game.spawn(Vector2(510, 410), 0)
	var narrow := string_game.cast(Vector2.RIGHT)
	for _step in range(7):
		string_game.tick(Model.STEP)
	check(is_equal_approx(narrow.width, 19.0 * 1.30), "Pipa rank 2 widens the waveform")
	check(narrow.hits.size() == 2 and second.velocity.length() > first.velocity.length() * 1.25, "Pipa rank 1 pushes later targets farther")

	var unattended := Model.new()
	unattended.begin()
	for _step in range(2500):
		unattended.tick(Model.STEP)
		if unattended.state == Model.State.LOST:
			break
	check(unattended.state == Model.State.LOST and unattended.lamps == 0, "Unattended paper monsters extinguish all three lamps")

func _clear_route(sequence: Array[int], preferred: int) -> Model:
	var game := Model.new()
	game.begin()
	var last_wave := 0
	var beat := 0
	while game.time < 350.0 and game.state not in [Model.State.WON, Model.State.LOST]:
		if game.state == Model.State.CHOOSE:
			game.choose(sequence[game.choices])
		if game.wave != last_wave:
			last_wave = game.wave
			beat = 0
		var target: Model.Monster = null
		var closest := INF
		for monster in game.monsters:
			var distance := monster.position.distance_to(Model.LAMP)
			if monster.velocity.length() < 92.0 and distance < closest:
				target = monster
				closest = distance
		var move := (Model.LAMP + Vector2(0, 55) - game.position) / 80.0
		if target != null:
			var desired := target.position.move_toward(Model.LAMP, 85.0)
			move = (desired - game.position) / maxf(13.0, desired.distance_to(game.position))
		if game.phase + 0.000001 >= beat * Model.BEAT:
			if target != null:
				var distance := target.position.distance_to(game.position)
				var nearby := game.monsters.filter(func(monster: Model.Monster) -> bool: return monster.position.distance_to(game.position) < 123.0).size()
				var weapon := 1 if distance < 192.0 else 0
				if preferred == 0 and game.levels[0] > 0 and distance > 97.0:
					weapon = 0
				elif preferred == 2 and game.levels[2] > 0 and distance < 111.0 and game.ready_at[2] <= game.time and (nearby >= 2 or (game.levels[2] == 2 and beat % 2 == 0)):
					weapon = 2
				if game.ready_at[weapon] > game.time:
					weapon = 0 if weapon == 1 else 1
				var direction := game.position.direction_to(target.position)
				if direction.dot(Model.LAMP.direction_to(target.position)) > 0.5:
					game.equipped = weapon
					game.cast(direction)
			beat += 1
		game.tick(Model.STEP, move)
		game.events.clear()
	return game

func _initialize() -> void:
	opening_chain()
	if "--opening" in OS.get_cmdline_user_args():
		if failures == 0:
			print("PASS opening: 2 chain collisions, 3 ejections")
		quit(1 if failures else 0)
		return
	rules()
	story_instrument_balance()
	for entry in [[0, 0, 1, 1], [1, 1, 2, 2]]:
		var sequence: Array[int] = []
		sequence.assign(entry)
		var completed := _clear_route(sequence, 0 if sequence[0] == 0 else 2)
		print("Route %s: %s, %.1f seconds, %d lamps, %d ejections, %d upgrades." % [str(sequence), Model.State.keys()[completed.state], completed.time, completed.lamps, completed.clears, completed.choices])
		check(completed.state == Model.State.WON and completed.choices == 4, "Five waves and four upgrades: " + str(sequence))
		check(completed.time >= 224.0 and completed.time <= 345.0, "Pacing within expected active fight and count-in time")
	if failures == 0:
		print("PASS opening, beat windows, all instruments, upgrades, shield, loss, both complete builds")
	quit(1 if failures else 0)
