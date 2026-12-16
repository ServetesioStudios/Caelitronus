extends "res://Scripts/batalla/combat_controller.gd"

var transiciones: Array[int] = []


func _transicionar_resultado(
	resultado: GameManager.ResultadoEncuentro) -> void:

	transiciones.append(resultado)
