class_name ConditionalBlockEffectData
extends EffectData

@export_group("Escudo")
@export var cantidad: int = 8
@export var bonus_sin_daño: int = 3


func aplicar(fuente: CombatEntity, _objetivo: CombatEntity) -> void:
	if not is_instance_valid(fuente):
		return

	fuente.ganar_bloqueo(cantidad)
	fuente.bonus_escudo_pendiente += bonus_sin_daño
