extends "res://Scripts/managers/game_manager.gd"

var directorio_prueba: String

# SIMULACIÓN DE FALLOS DE GUARDADO
var fallar_guardado_jugador: bool = false
var fallar_guardado_expedicion: bool = false

var intentos_guardado_jugador: int = 0
var intentos_guardado_expedicion: int = 0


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


func guardar_partida() -> bool:
	intentos_guardado_jugador += 1

	if fallar_guardado_jugador:
		return false

	return super.guardar_partida()


func guardar_expedicion() -> bool:
	intentos_guardado_expedicion += 1

	if fallar_guardado_expedicion:
		return false

	return super.guardar_expedicion()
