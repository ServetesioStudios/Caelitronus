
extends GdUnitTestSuite


# ============================================================
# ENEMIGO AUXILIAR PARA TESTING
# ============================================================

class EnemigoDePrueba extends Enemy:

	var tipo_programado: IntentData.Tipo = IntentData.Tipo.DEFENDER
	var valor_programado: int = 5

	var intenciones_generadas: int = 0
	var ataques_realizados: int = 0

	func decidir_intencion() -> void:
		intencion_actual = IntentData.new()
		intencion_actual.tipo = tipo_programado
		intencion_actual.valor = valor_programado

		intenciones_generadas += 1

	func actualizar_intencion_ui() -> void:
		pass

	func al_atacar() -> void:
		ataques_realizados += 1


# ============================================================
# CONFIGURACIÓN
# ============================================================

var manager: CombatManager
var jugador: Player
var enemigo: EnemigoDePrueba

var eventos: Array[String] = []


func before_test() -> void:
	manager = auto_free(CombatManager.new())
	add_child(manager)

	jugador = auto_free(Player.new())
	jugador.max_hp = 100
	jugador.hp = 100
	jugador.esquive = 0
	jugador.bloqueo = 0

	enemigo = _crear_enemigo("A")

	eventos.clear()

	manager.turno_jugador_iniciado.connect(
		func():
			eventos.append("jugador")
	)

	manager.turno_enemigo_iniciado.connect(
		func():
			eventos.append("enemigo")
	)

	manager.enemigo_actuo.connect(
		func(entidad: Enemy):
			eventos.append("actua:" + entidad.nombre)
	)

	manager.accion_enemigo_realizada.connect(
		func(entidad: Enemy, _descripcion: String):
			eventos.append("accion:" + entidad.nombre)
	)


# ============================================================
# FUNCIONES AUXILIARES
# ============================================================

func _crear_enemigo(nombre: String) -> EnemigoDePrueba:
	var entidad: EnemigoDePrueba = auto_free(
		EnemigoDePrueba.new()
	)

	entidad.nombre = nombre
	entidad.max_hp = 100
	entidad.hp = 100
	entidad.daño = 20
	entidad.bloqueo = 0

	return entidad


func _esperar_fin_turno() -> bool:
	var limite := Time.get_ticks_msec() + 4000

	while manager.estado == CombatManager.Estado.TURNO_ENEMIGO:
		if Time.get_ticks_msec() >= limite:
			return false

		await get_tree().process_frame

	return true


# ============================================================
# INICIO DEL COMBATE
# ============================================================

func test_iniciar_combate() -> void:
	assert_int(manager.estado).is_equal(
		CombatManager.Estado.INICIO
	)

	manager.iniciar_combate(jugador, [enemigo])

	assert_int(manager.estado).is_equal(
		CombatManager.Estado.TURNO_JUGADOR
	)

	assert_object(manager.player).is_same(jugador)
	assert_array(manager.enemigos).has_size(1)

	assert_object(enemigo.intencion_actual).is_not_null()
	assert_int(enemigo.intenciones_generadas).is_equal(1)

	assert_array(eventos).is_equal([
		"jugador"
	])


func test_es_turno_jugador() -> void:
	manager.iniciar_combate(jugador, [enemigo])

	assert_bool(manager.es_turno_jugador()).is_true()

	manager.estado = CombatManager.Estado.TURNO_ENEMIGO

	assert_bool(manager.es_turno_jugador()).is_false()

	manager.estado = CombatManager.Estado.TURNO_JUGADOR
	jugador.hp = 0

	assert_bool(manager.es_turno_jugador()).is_false()


# ============================================================
# INTENCIONES
# ============================================================

func test_intencion_ataque_dentro_del_rango() -> void:
	enemigo.tipo_programado = IntentData.Tipo.ATACAR
	enemigo.valor_programado = 20
	enemigo.bonus_daño = 1.5

	manager.iniciar_combate(jugador, [enemigo])

	assert_int(enemigo.intencion_actual.tipo).is_equal(
		IntentData.Tipo.ATACAR
	)

	var daño_anunciado: int = enemigo.intencion_actual.valor

	assert_bool(daño_anunciado >= 24).is_true()
	assert_bool(daño_anunciado <= 30).is_true()


# ============================================================
# CICLO DE TURNOS
# ============================================================

func test_ataque_enemigo_y_retorno_al_jugador() -> void:
	enemigo.tipo_programado = IntentData.Tipo.ATACAR
	enemigo.valor_programado = 20

	manager.iniciar_combate(jugador, [enemigo])

	# Fijar el daño anunciado para eliminar la aleatoriedad.
	enemigo.intencion_actual.valor = 20

	manager.finalizar_turno_jugador()

	assert_int(manager.estado).is_equal(
		CombatManager.Estado.TURNO_ENEMIGO
	)

	assert_bool(manager.es_turno_jugador()).is_false()

	assert_bool(await _esperar_fin_turno()).is_true()

	assert_int(jugador.hp).is_equal(80)
	assert_int(enemigo.ataques_realizados).is_equal(1)
	assert_int(enemigo.intenciones_generadas).is_equal(2)

	assert_bool(manager.es_turno_jugador()).is_true()

	assert_array(eventos).is_equal([
		"jugador",
		"enemigo",
		"actua:A",
		"accion:A",
		"jugador"
	])


func test_defensa_enemiga_y_retorno_al_jugador() -> void:
	enemigo.tipo_programado = IntentData.Tipo.DEFENDER
	enemigo.valor_programado = 5
	enemigo.bloqueo = 2

	manager.iniciar_combate(jugador, [enemigo])
	manager.finalizar_turno_jugador()

	assert_bool(await _esperar_fin_turno()).is_true()

	assert_int(enemigo.bloqueo).is_equal(7)
	assert_int(jugador.hp).is_equal(100)
	assert_int(enemigo.ataques_realizados).is_equal(0)
	assert_int(enemigo.intenciones_generadas).is_equal(2)

	assert_bool(manager.es_turno_jugador()).is_true()

	assert_array(eventos).is_equal([
		"jugador",
		"enemigo",
		"actua:A",
		"accion:A",
		"jugador"
	])


func test_no_permitir_turnos_enemigos_duplicados() -> void:
	enemigo.tipo_programado = IntentData.Tipo.ATACAR

	manager.iniciar_combate(jugador, [enemigo])
	enemigo.intencion_actual.valor = 20

	# Simular varias solicitudes de finalizar turno.
	manager.finalizar_turno_jugador()
	manager.finalizar_turno_jugador()
	manager.finalizar_turno_jugador()

	assert_bool(await _esperar_fin_turno()).is_true()

	assert_int(jugador.hp).is_equal(80)
	assert_int(enemigo.ataques_realizados).is_equal(1)

	assert_array(eventos).is_equal([
		"jugador",
		"enemigo",
		"actua:A",
		"accion:A",
		"jugador"
	])


# ============================================================
# COORDINACIÓN DE ENEMIGOS
# ============================================================

func test_ejecutar_enemigos_en_orden() -> void:
	var segundo_enemigo := _crear_enemigo("B")

	enemigo.tipo_programado = IntentData.Tipo.ATACAR
	segundo_enemigo.tipo_programado = IntentData.Tipo.DEFENDER
	segundo_enemigo.valor_programado = 5

	manager.iniciar_combate(
		jugador,
		[enemigo, segundo_enemigo]
	)

	enemigo.intencion_actual.valor = 20

	manager.finalizar_turno_jugador()

	assert_bool(await _esperar_fin_turno()).is_true()

	assert_int(jugador.hp).is_equal(80)
	assert_int(segundo_enemigo.bloqueo).is_equal(5)
	assert_int(enemigo.ataques_realizados).is_equal(1)

	assert_bool(manager.es_turno_jugador()).is_true()

	assert_array(eventos).is_equal([
		"jugador",
		"enemigo",
		"actua:A",
		"accion:A",
		"actua:B",
		"accion:B",
		"jugador"
	])


func test_omitir_enemigo_derrotado() -> void:
	var enemigo_derrotado := _crear_enemigo("Derrotado")
	enemigo_derrotado.hp = 0

	manager.iniciar_combate(
		jugador,
		[enemigo_derrotado, enemigo]
	)

	manager.finalizar_turno_jugador()

	assert_bool(await _esperar_fin_turno()).is_true()

	assert_int(
		enemigo_derrotado.intenciones_generadas
	).is_equal(0)

	assert_int(
		enemigo_derrotado.ataques_realizados
	).is_equal(0)

	assert_array(eventos).is_equal([
		"jugador",
		"enemigo",
		"actua:A",
		"accion:A",
		"jugador"
	])


# ============================================================
# PROTECCIONES
# ============================================================

func test_finalizar_turno_fuera_del_turno_jugador() -> void:
	manager.iniciar_combate(jugador, [enemigo])
	eventos.clear()

	var estados_no_permitidos := [
		CombatManager.Estado.INICIO,
		CombatManager.Estado.VICTORIA,
		CombatManager.Estado.DERROTA
	]

	for estado in estados_no_permitidos:
		manager.estado = estado
		manager.finalizar_turno_jugador()

		assert_int(manager.estado).is_equal(estado)

	assert_array(eventos).is_empty()
	assert_int(jugador.hp).is_equal(100)
	assert_int(enemigo.ataques_realizados).is_equal(0)



func test_defensa_enemiga_con_bonus_defensa() -> void:
	enemigo.tipo_programado = IntentData.Tipo.DEFENDER
	enemigo.valor_programado = 10
	enemigo.bonus_defensa = 1.5

	manager.iniciar_combate(jugador, [enemigo])

	assert_int(enemigo.intencion_actual.valor).is_equal(15)

	manager.finalizar_turno_jugador()

	assert_bool(await _esperar_fin_turno()).is_true()

	assert_int(enemigo.bloqueo).is_equal(15)
	assert_int(jugador.hp).is_equal(100)


func test_defensa_respeta_intencion_anunciada() -> void:
	enemigo.tipo_programado = IntentData.Tipo.DEFENDER
	enemigo.valor_programado = 10
	enemigo.bonus_defensa = 1.5

	manager.iniciar_combate(jugador, [enemigo])

	assert_int(enemigo.intencion_actual.valor).is_equal(15)

	# Simular la expiración de la bonificación
	# después de generar la intención.
	enemigo.bonus_defensa = 1.0

	manager.finalizar_turno_jugador()

	assert_bool(await _esperar_fin_turno()).is_true()

	assert_int(enemigo.bloqueo).is_equal(15)

	# La siguiente intención ya no tiene bonificación.
	assert_int(enemigo.intencion_actual.valor).is_equal(10)
