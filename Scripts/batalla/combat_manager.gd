class_name CombatManager
extends Node

var player: Player

signal turno_jugador_iniciado
signal turno_enemigo_iniciado
signal enemigo_actuo(enemigo: Enemy)
signal combate_terminado(victoria: bool)
signal accion_enemigo_realizada(enemigo: Enemy, descripcion: String)

enum Estado { INICIO, TURNO_JUGADOR, TURNO_ENEMIGO, VICTORIA, DERROTA }
var estado: Estado = Estado.INICIO
var enemigos: Array[Enemy] = []


func iniciar_combate(p: CombatEntity, e: Array[Enemy]) -> void:
	player = p
	enemigos = e

	for enemigo in enemigos:
		if is_instance_valid(enemigo) and enemigo.hp > 0:
			_actualizar_intencion(enemigo)

	_iniciar_turno_jugador()


func es_turno_jugador() -> bool:
	return (
		estado == Estado.TURNO_JUGADOR
		and is_instance_valid(player)
		and player.hp > 0
	)


func _iniciar_turno_jugador() -> void:
	if estado == Estado.VICTORIA or estado == Estado.DERROTA:
		return

	if not is_instance_valid(player):
		push_error("CombatManager: jugador inválido al iniciar turno.")
		return

	estado = Estado.TURNO_JUGADOR

	# Conservar el registro de daño del turno anterior.
	var recibio_daño_turno_anterior: bool = player.recibio_daño

	# Registrar por separado el daño de los estados actuales.
	player.recibio_daño = false
	player.procesar_estados()

	if _verificar_fin_combate():
		return

	# Resolver el escudo después de procesar los estados.
	_resolver_escudo_condicional(
		recibio_daño_turno_anterior or player.recibio_daño
	)

	turno_jugador_iniciado.emit()


func finalizar_turno_jugador() -> void:
	if estado != Estado.TURNO_JUGADOR:
		return

	_iniciar_turno_enemigo()


func _iniciar_turno_enemigo() -> void:
	estado = Estado.TURNO_ENEMIGO
	turno_enemigo_iniciado.emit()
	await _ejecutar_turno_enemigo()


func _ejecutar_turno_enemigo() -> void:
	for enemigo in enemigos:
		if estado != Estado.TURNO_ENEMIGO:
			return

		if not is_instance_valid(enemigo) or enemigo.hp <= 0:
			continue

		enemigo.procesar_estados()

		if _verificar_fin_combate():
			return

		if enemigo.hp <= 0:
			continue

		await _ejecutar_accion_enemigo(enemigo)

		if not is_inside_tree() or estado != Estado.TURNO_ENEMIGO:
			return

		if _verificar_fin_combate():
			return

		if is_instance_valid(enemigo) and enemigo.hp > 0:
			_actualizar_intencion(enemigo)

	if estado != Estado.TURNO_ENEMIGO:
		return

	if not _verificar_fin_combate():
		_iniciar_turno_jugador()



func _actualizar_intencion(enemigo: Enemy) -> void:
	enemigo.decidir_intencion()

	if enemigo.intencion_actual.tipo == IntentData.Tipo.ATACAR:
		var daño_maximo: int = max(
			int(enemigo.intencion_actual.valor * enemigo.bonus_daño),
			1
		)

		var daño_minimo: int = max(
			int(ceil(daño_maximo * 0.8)),
			1
		)

		enemigo.intencion_actual.valor = randi_range(
			daño_minimo,
			daño_maximo
		)

	elif enemigo.intencion_actual.tipo == IntentData.Tipo.DEFENDER:
		enemigo.intencion_actual.valor = enemigo.calcular_bloqueo(
			enemigo.intencion_actual.valor
		)

	enemigo.actualizar_intencion_ui()


func _ejecutar_accion_enemigo(enemigo: Enemy) -> void:
	enemigo_actuo.emit(enemigo)
	var descripcion := ""

	match enemigo.intencion_actual.tipo:
		IntentData.Tipo.ATACAR:
			if is_instance_valid(player) and player.hp > 0:

				var daño: int = enemigo.intencion_actual.valor
				var fue_esquivado: bool = false
				var fue_inmune: bool = false

				if player.inmune:
					daño = 0
					fue_inmune = true
				elif randi_range(0, 99) < player.esquive_efectivo():
					daño = 0
					fue_esquivado = true

				if daño > 0:
					player.recibir_daño(daño, false, true)
					descripcion = "%s ataca e inflige %d de daño" % [enemigo.nombre, daño]

					if enemigo.robo_vida:
						var vida_robada = int(daño * enemigo.porcentaje_robo_vida)
						enemigo.hp = min(enemigo.hp + vida_robada, enemigo.max_hp)
						enemigo.actualizar_barra_vida()
						descripcion += " y roba %d de vida" % vida_robada

				elif fue_inmune:
					descripcion = "%s atacó, pero el objetivo es inmune" % enemigo.nombre

				elif fue_esquivado:
					descripcion = "%s atacó, pero fue esquivado" % enemigo.nombre

				enemigo.al_atacar()

		IntentData.Tipo.DEFENDER:
			enemigo.bloqueo += enemigo.intencion_actual.valor
			enemigo.actualizar_escudo()
			descripcion = "%s se defiende y gana %d de bloqueo" % [enemigo.nombre, enemigo.intencion_actual.valor]

		IntentData.Tipo.HABILIDAD:
			enemigo.activar_habilidad()
			descripcion = "%s usa %s" % [enemigo.nombre, enemigo.habilidad_nombre]
			enemigo.aplicar_efecto_habilidad_a_objetivo(player)

	accion_enemigo_realizada.emit(enemigo, descripcion)
	await get_tree().create_timer(0.6).timeout


func verificar_fin_combate() -> bool:
	return _verificar_fin_combate()


func _verificar_fin_combate() -> bool:
	if estado == Estado.VICTORIA or estado == Estado.DERROTA:
		return true

	if is_instance_valid(player) and player.hp <= 0:
		estado = Estado.DERROTA
		combate_terminado.emit(false)
		return true

	var alguno_vivo := false

	for enemigo in enemigos:
		if is_instance_valid(enemigo) and enemigo.hp > 0:
			alguno_vivo = true
			break

	if not alguno_vivo:
		estado = Estado.VICTORIA
		combate_terminado.emit(true)
		return true

	return false


func _resolver_escudo_condicional(recibio_daño: bool) -> void:
	if not is_instance_valid(player):
		return

	if player.hp <= 0:
		return

	if player.bonus_escudo_pendiente > 0:
		if not recibio_daño:
			player.ganar_bloqueo(
				player.bonus_escudo_pendiente
			)

	player.bonus_escudo_pendiente = 0
