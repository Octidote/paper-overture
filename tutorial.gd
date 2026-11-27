extends RefCounted

const Model = preload("res://stage_model.gd")
const MARKER := Vector2(355, 330)
const MARKER_RADIUS := 25.0
const RESET_DELAY := 0.82
const STEP_TITLES := ["走位", "出招", "踩拍", "琵琶", "编钟"]
const STEPS := [
	"用 WASD 或方向键走进台面圆圈。",
	"瞄准纸怪，左键吹唢呐，把它推出台沿。",
	"铜珠亮起时出招，打中纸怪。",
	"按 1 或点琵琶木牌，让一道音浪穿过两只纸怪。",
	"按 3 或点编钟木牌，一次敲中左右两只纸怪。",
]

enum Step { MOVE, AIM, BEAT, PIPA, BELLS }

var step := Step.MOVE
var target_ids: Array[int] = []
var _hits_by_shot: Dictionary[int, int] = {}
var _aimed_target := false
var _advance_at := INF
var _retry_at := INF

static func battle_waves() -> Array[Resource]:
	var waves: Array[Resource] = []
	for index in range(2):
		var wave: Resource = Model.RULES.waves[index].duplicate()
		var cutoff := 15.5 if index == 0 else 22.2
		var spawns := PackedVector4Array()
		for entry in wave.spawns:
			if entry.w > cutoff + 0.001:
				break
			spawns.append(entry)
		wave.spawns = spawns
		waves.append(wave)
	return waves

func begin(game: Model) -> void:
	game.start_practice()

func observe(game: Model) -> void:
	if _advance_at < INF:
		return
	if step == Step.MOVE:
		if game.position.distance_to(MARKER) <= MARKER_RADIUS:
			_advance_at = game.time + 0.18
		return
	for event in game.events:
		if event.kind not in ["hit", "out"] or not target_ids.has(event.monster_id):
			continue
		if event.kind == "out":
			if step == Step.AIM and _aimed_target:
				_advance_at = game.time + 0.64
				return
			_retry_at = game.time + 0.64
			continue
		if _retry_at == INF:
			_retry_at = game.time + RESET_DELAY
		if not event.direct:
			continue
		match step:
			Step.AIM:
				if event.instrument == 1:
					_aimed_target = true
					# A correctly aimed target may need time or a second push to cross the rim.
					_retry_at = game.time + 1.20
			Step.BEAT:
				if event.on_beat:
					_advance_at = game.time + 0.28
					return
			Step.PIPA, Step.BELLS:
				var instrument := 0 if step == Step.PIPA else 2
				if event.instrument != instrument:
					continue
				var shot_id: int = event.shot_id
				var count: int = _hits_by_shot.get(shot_id, 0) + 1
				_hits_by_shot[shot_id] = count
				if count == 2:
					_advance_at = game.time + 0.28
					return

func update(game: Model) -> bool:
	if game.time >= _advance_at:
		if step == Step.BELLS:
			return true
		step = (step + 1) as Step
		_advance_at = INF
		_place_player(game)
		_restore_targets(game)
	elif game.time >= _retry_at:
		_restore_targets(game)
	return false

func _place_player(game: Model) -> void:
	match step:
		Step.AIM, Step.BEAT:
			game.position = MARKER
			game.equipped = 1
		Step.PIPA:
			game.position = Vector2(360, 320)
		Step.BELLS:
			game.position = Vector2(480, 412)

func _restore_targets(game: Model) -> void:
	game.monsters.clear()
	game.shots.clear()
	game.ready_at.fill(game.time)
	game.last_fire = -1.0
	target_ids.clear()
	_hits_by_shot.clear()
	_aimed_target = false
	_retry_at = INF
	var positions: Array[Vector2] = []
	match step:
		Step.AIM: positions.assign([Vector2(218, 330)])
		Step.BEAT: positions.assign([Vector2(218, 330)])
		Step.PIPA: positions.assign([Vector2(132, 320), Vector2(72, 320)])
		Step.BELLS: positions.assign([Vector2(382, 421), Vector2(578, 421)])
	for at in positions:
		var monster := game.spawn(at, 0)
		monster.speed = 0.0
		target_ids.append(monster.id)
