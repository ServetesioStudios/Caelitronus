class_name BlockEffectData
extends EffectData

@export var cantidad: int = 1


func aplicar(fuente: CombatEntity, _objetivo: CombatEntity) -> void:
	fuente.ganar_bloqueo(cantidad)
