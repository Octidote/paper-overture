extends RefCounted

enum Kind { PAPER, BIRD, HEAVY, LANTERN, SHIELD, BADGER }
enum Rush { HUNT, WARN, CHARGE, RECOVER }

const HEALTH := [1.0, 2.0, 5.0, 3.0, 4.0, 4.0]
const LANTERN_FUSE := 0.35
const LANTERN_RADIUS := 145.0
const LANTERN_WAVE_SPEED := 1850.0
const LANTERN_DAMAGE := 4.0
const LANTERN_FORCE := 720.0
const RUSH_WARNING := 0.55
const RUSH_SPEED := 570.0
const RUSH_RECOVERY := 0.50
const RUSH_WIND_DOWN := 3.0
const SHIELD_FORCE := 0.30
const SHIELD_DAMAGE := 0.35
const CARRY_SPEED := 185.0
const CARRY_TIME := 0.35

static func front_hit(heading: Vector2, facing: Vector2) -> bool:
	return -heading.normalized().dot(facing) >= 0.5

static func lights_lantern(shot, chain) -> bool:
	return (chain != null if shot == null else shot.on_beat and not shot.lantern_burst)

static func stops_rush(shot) -> bool:
	return shot != null and (shot.on_beat or (shot.instrument == 1 and not shot.echo))
