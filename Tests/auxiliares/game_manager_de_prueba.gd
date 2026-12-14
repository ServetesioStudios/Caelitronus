extends "res://Scripts/managers/game_manager.gd"

var directorio_prueba: String


func _init() -> void:
	directorio_prueba = "user://tests_persistencia/%s_%s" % [
		Time.get_ticks_usec(),
		ResourceUID.create_id()
	]


func _ready() -> void:
	pass


func _ruta_guardado_jugador() -> String:
	return directorio_prueba.path_join("save.tres")


func _ruta_guardado_expedicion() -> String:
	return directorio_prueba.path_join("expedicion.tres")
