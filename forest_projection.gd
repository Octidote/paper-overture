extends "res://stage_projection.gd"

const Escort = preload("res://escort_run.gd")
const VIEW_AT := Vector2(540, 401)
const STRETCH := Vector2(1.0, 0.78)
var center := Vector2.ZERO

func _init() -> void:
	field = Escort.FIELD

func follow(traveler: Vector2) -> void:
	center = traveler + Vector2(116.0, 0.0)

func to_screen(world: Vector2) -> Vector2:
	return VIEW_AT + (world - center) * STRETCH

func to_world(screen: Vector2) -> Vector2:
	return center + (screen - VIEW_AT) / STRETCH

func scale_at(world: Vector2) -> float:
	return lerpf(0.91, 1.12, clampf((world.y - center.y + 194.0) / 410.0, 0.0, 1.0))
