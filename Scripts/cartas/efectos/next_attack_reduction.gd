class_name NextAttackReductionEffectData
extends EffectData

@export_group("Protección")
@export var cantidad_escudo: int = 15
@export var reduccion_ataque: int = 3


func aplicar(fuente: CombatEntity, _objetivo: CombatEntity) -> void:
	if not is_instance_valid(fuente):
		return

	fuente.ganar_bloqueo(cantidad_escudo)
	fuente.reduccion_proximo_ataque = reduccion_ataque
