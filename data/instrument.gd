extends Resource

@export var title: String
@export var role: String
@export var tint: Color
@export_enum("line", "cone", "ring") var form: String = "line"
@export var reach: float
@export var wave_speed: float
@export var force: float
@export var cooldown: float
@export var width: float
@export var angle: float
@export var upgrade_titles: PackedStringArray
@export var upgrade_descriptions: PackedStringArray
@export var upgrade_values: PackedFloat32Array

