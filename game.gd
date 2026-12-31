extends "res://world.gd"

func _ready() -> void:
	super._ready()
	add_child(preload("res://audio.gd").new())
