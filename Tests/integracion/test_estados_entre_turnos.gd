
extends GdUnitTestSuite

const TRONO_INQUEBRANTABLE = preload(
	"res://Data/cartas/normales/verde/defensa_verde_masEscudoSiNoTomaDano.tres"
)


# ============================================================
# ENEMIGO AUXILIAR PARA TESTING
# ============================================================

class EnemigoDePrueba extends Enemy:

	var tipo_programado: IntentData.Tipo = IntentData.Tipo.DEFENDER
	var valor_programado: int = 5

	func decidir_intencion() -> void:
		intencion_actual = IntentData.new()
		intencion_actual.tipo = tipo_programado
		intencion_actual.valor = valor_programado

	func actualizar_intencion_ui() -> void:
		pass


# ============================================================
# CONFIGURACIÓN
# ============================================================

var manager: CombatManager
var resolver: CardEffectResolver
var deck_manager: DeckManager

var jugador: Player
var enemigo: EnemigoDePrueba

var eventos: Array[String] = []
var resultados: Array[bool] = []

var vida_al_iniciar_turno: Array[int] = []
var vida_enemigo_al_actuar: Array[int] = []


func before_test() -> void:
	manager = auto_free(CombatManager.new())
	add_child(manager)

	deck_manager = auto_free(DeckManager.new())
	resolver = auto_free(CardEffectResolver.new())

	resolver.configurar(deck_manager)

	jugador = auto_free(Player.new())
	jugador.max_hp = 100
	jugador.hp = 100
	jugador.esquive = 0
	jugador.bloqueo = 0

	enemigo = _crear_enemigo("A")

	eventos.clear()
	resultados.clear()

	vida_al_iniciar_turno.clear()
	vida_enemigo_al_actuar.clear()

	manager.turno_jugador_iniciado.connect(
		func():
			eventos.append("jugador")
			vida_al_iniciar_turno.append(jugador.hp)
	)

	manager.turno_enemigo_iniciado.connect(
		func():
			eventos.append("enemigo")
	)

	manager.enemigo_actuo.connect(
		func(entidad: Enemy):
			eventos.append("actua:" + entidad.nombre)
			vida_enemigo_al_actuar.append(entidad.hp)
	)

	manager.combate_terminado.connect(
		func(victoria: bool):
			resultados.append(victoria)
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

	return entidad


func _iniciar_combate() -> void:
	manager.iniciar_combate(jugador, [enemigo])


func _programar_ataque(cantidad: int) -> void:
	enemigo.tipo_programado = IntentData.Tipo.ATACAR
	enemigo.valor_programado = cantidad


func _finalizar_turno() -> void:
	manager.finalizar_turno_jugador()

	var limite := Time.get_ticks_msec() + 4000

	while manager.estado == CombatManager.Estado.TURNO_ENEMIGO:
		if Time.get_ticks_msec() >= limite:
			break

		await get_tree().process_frame

	assert_bool(
		manager.estado != CombatManager.Estado.TURNO_ENEMIGO
	).is_true()


func _jugar_trono() -> void:
	var completado: bool = await resolver.ejecutar_carta(
		TRONO_INQUEBRANTABLE, jugador, jugador
	)

	assert_bool(completado).is_true()


# ============================================================
# PROCESAMIENTO DE ESTADOS
# ============================================================

func test_estados_jugador_antes_de_iniciar_turno() -> void:
	jugador.bloqueo = 2

	jugador.aplicar_estado(
		CombatEntity.TipoEstado.SANGRADO, 5
	)

	jugador.aplicar_estado(
		CombatEntity.TipoEstado.VENENO, 3
	)

	_iniciar_combate()

	assert_int(jugador.hp).is_equal(94)
	assert_int(jugador.bloqueo).is_equal(0)

	assert_int(
		jugador.estados[CombatEntity.TipoEstado.SANGRADO]
	).is_equal(4)

	assert_int(
		jugador.estados[CombatEntity.TipoEstado.VENENO]
	).is_equal(2)

	# El jugador recibe el control después del daño.
	assert_array(vida_al_iniciar_turno).is_equal([94])


func test_estados_enemigo_antes_de_actuar() -> void:
	enemigo.bloqueo = 2

	enemigo.aplicar_estado(
		CombatEntity.TipoEstado.SANGRADO, 5
	)

	enemigo.aplicar_estado(
		CombatEntity.TipoEstado.VENENO, 3
	)

	_iniciar_combate()

	# Todavía no comenzó el turno enemigo.
	assert_int(enemigo.hp).is_equal(100)

	await _finalizar_turno()

	assert_int(enemigo.hp).is_equal(94)

	assert_int(
		enemigo.estados[CombatEntity.TipoEstado.SANGRADO]
	).is_equal(4)

	assert_int(
		enemigo.estados[CombatEntity.TipoEstado.VENENO]
	).is_equal(2)

	assert_array(vida_enemigo_al_actuar).is_equal([94])

	# La defensa se ejecuta después de procesar los estados.
	assert_int(enemigo.bloqueo).is_equal(5)


func test_estados_jugador_al_recuperar_turno() -> void:
	_iniciar_combate()

	jugador.aplicar_estado(
		CombatEntity.TipoEstado.VENENO, 5
	)

	assert_int(jugador.hp).is_equal(100)

	await _finalizar_turno()

	assert_int(jugador.hp).is_equal(95)

	assert_int(
		jugador.estados[CombatEntity.TipoEstado.VENENO]
	).is_equal(4)

	assert_array(vida_al_iniciar_turno).is_equal([
		100, 95
	])

	assert_bool(manager.es_turno_jugador()).is_true()


# ============================================================
# BONIFICACIONES TEMPORALES
# ============================================================

func test_duracion_esquive_de_ambas_entidades() -> void:
	_iniciar_combate()

	jugador.esquive_buff_valor = 15
	jugador.esquive_buff_turnos = 2

	enemigo.esquive_buff_valor = 10
	enemigo.esquive_buff_turnos = 2

	await _finalizar_turno()

	assert_int(jugador.esquive_buff_turnos).is_equal(1)
	assert_int(jugador.esquive_buff_valor).is_equal(15)

	assert_int(enemigo.esquive_buff_turnos).is_equal(1)
	assert_int(enemigo.esquive_buff_valor).is_equal(10)

	await _finalizar_turno()

	assert_int(jugador.esquive_buff_turnos).is_equal(0)
	assert_int(jugador.esquive_buff_valor).is_equal(0)

	assert_int(enemigo.esquive_buff_turnos).is_equal(0)
	assert_int(enemigo.esquive_buff_valor).is_equal(0)


func test_conservar_bloqueo_entre_turnos() -> void:
	jugador.bloqueo = 10
	enemigo.bloqueo = 7

	_iniciar_combate()

	await _finalizar_turno()

	assert_int(jugador.bloqueo).is_equal(10)

	# El enemigo conserva su bloqueo y gana 5 adicionales.
	assert_int(enemigo.bloqueo).is_equal(12)


func test_veneno_no_consume_reduccion_de_ataque() -> void:
	_iniciar_combate()

	jugador.reduccion_proximo_ataque = 3

	jugador.aplicar_estado(
		CombatEntity.TipoEstado.VENENO, 5
	)

	await _finalizar_turno()

	assert_int(jugador.hp).is_equal(95)
	assert_int(jugador.reduccion_proximo_ataque).is_equal(3)

	# Programar un ataque para el siguiente turno enemigo.
	_programar_ataque(20)

	enemigo.intencion_actual.tipo = IntentData.Tipo.ATACAR
	enemigo.intencion_actual.valor = 20

	await _finalizar_turno()

	# 95 - 17 de ataque - 4 de veneno.
	assert_int(jugador.hp).is_equal(74)
	assert_int(jugador.reduccion_proximo_ataque).is_equal(0)


# ============================================================
# TRONO INQUEBRANTABLE
# ============================================================

func test_trono_otorga_bonus_si_enemigo_se_defiende() -> void:
	_iniciar_combate()

	await _jugar_trono()

	assert_int(jugador.bloqueo).is_equal(8)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(3)

	await _finalizar_turno()

	assert_int(jugador.bloqueo).is_equal(11)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(0)
	assert_int(jugador.hp).is_equal(100)

	# La bonificación no se otorga nuevamente.
	await _finalizar_turno()

	assert_int(jugador.bloqueo).is_equal(11)


func test_trono_pierde_bonus_con_ataque_bloqueado() -> void:
	_programar_ataque(5)
	_iniciar_combate()

	enemigo.intencion_actual.valor = 5

	await _jugar_trono()
	await _finalizar_turno()

	# No pierde vida, pero recibió un ataque.
	assert_int(jugador.hp).is_equal(100)
	assert_int(jugador.bloqueo).is_equal(3)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(0)


func test_trono_pierde_bonus_con_daño_a_la_vida() -> void:
	_programar_ataque(12)
	_iniciar_combate()

	enemigo.intencion_actual.valor = 12

	await _jugar_trono()
	await _finalizar_turno()

	assert_int(jugador.hp).is_equal(96)
	assert_int(jugador.bloqueo).is_equal(0)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(0)


func test_trono_otorga_bonus_con_ataque_esquivado() -> void:
	jugador.esquive = 100

	_programar_ataque(20)
	_iniciar_combate()

	enemigo.intencion_actual.valor = 20

	await _jugar_trono()
	await _finalizar_turno()

	assert_int(jugador.hp).is_equal(100)
	assert_int(jugador.bloqueo).is_equal(11)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(0)


func test_trono_otorga_bonus_con_inmunidad() -> void:
	jugador.inmune = true

	_programar_ataque(20)
	_iniciar_combate()

	enemigo.intencion_actual.valor = 20

	await _jugar_trono()
	await _finalizar_turno()

	assert_int(jugador.hp).is_equal(100)
	assert_int(jugador.bloqueo).is_equal(11)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(0)


func test_trono_acumula_bonificaciones() -> void:
	_iniciar_combate()

	await _jugar_trono()
	await _jugar_trono()

	assert_int(jugador.bloqueo).is_equal(16)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(6)

	await _finalizar_turno()

	assert_int(jugador.bloqueo).is_equal(22)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(0)


func test_trono_pierde_bonus_por_veneno() -> void:
	_iniciar_combate()

	await _jugar_trono()

	jugador.aplicar_estado(
		CombatEntity.TipoEstado.VENENO, 10
	)

	await _finalizar_turno()

	# 10 de veneno - 8 de bloqueo = 2 de daño a la vida.
	assert_int(jugador.bloqueo).is_equal(0)
	assert_int(jugador.hp).is_equal(98)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(0)

	assert_array(vida_al_iniciar_turno).is_equal([
		100, 98
	])


func test_trono_pierde_bonus_por_sangrado() -> void:
	_iniciar_combate()

	await _jugar_trono()

	jugador.aplicar_estado(
		CombatEntity.TipoEstado.SANGRADO, 5
	)

	await _finalizar_turno()

	assert_int(jugador.hp).is_equal(95)
	assert_int(jugador.bloqueo).is_equal(8)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(0)


func test_trono_pierde_bonus_por_daño_previo_del_turno() -> void:
	jugador.aplicar_estado(
		CombatEntity.TipoEstado.SANGRADO, 1
	)

	_iniciar_combate()

	assert_int(jugador.hp).is_equal(99)

	await _jugar_trono()
	await _finalizar_turno()

	assert_int(jugador.hp).is_equal(99)
	assert_int(jugador.bloqueo).is_equal(8)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(0)


func test_trono_otorga_bonus_si_reduccion_anula_ataque() -> void:
	_programar_ataque(3)
	_iniciar_combate()

	enemigo.intencion_actual.valor = 3
	jugador.reduccion_proximo_ataque = 5

	await _jugar_trono()
	await _finalizar_turno()

	assert_int(jugador.hp).is_equal(100)
	assert_int(jugador.bloqueo).is_equal(11)
	assert_int(jugador.reduccion_proximo_ataque).is_equal(0)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(0)


func test_trono_no_arrastra_daño_de_turnos_anteriores() -> void:
	_programar_ataque(5)
	_iniciar_combate()

	enemigo.intencion_actual.valor = 5

	await _finalizar_turno()

	assert_int(jugador.hp).is_equal(95)

	enemigo.tipo_programado = IntentData.Tipo.DEFENDER
	enemigo.intencion_actual.tipo = IntentData.Tipo.DEFENDER
	enemigo.intencion_actual.valor = 5

	await _jugar_trono()
	await _finalizar_turno()

	assert_int(jugador.hp).is_equal(95)
	assert_int(jugador.bloqueo).is_equal(11)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(0)


# ============================================================
# DAÑO LETAL POR ESTADOS
# ============================================================

func test_jugador_muere_antes_de_iniciar_turno() -> void:
	jugador.hp = 4

	jugador.aplicar_estado(
		CombatEntity.TipoEstado.SANGRADO, 4
	)

	_iniciar_combate()

	assert_int(jugador.hp).is_equal(0)

	assert_int(manager.estado).is_equal(
		CombatManager.Estado.DERROTA
	)

	assert_array(resultados).is_equal([false])

	# Nunca debe emitirse turno_jugador_iniciado.
	assert_array(eventos).is_empty()
	assert_array(vida_al_iniciar_turno).is_empty()


func test_enemigo_muere_por_veneno_antes_de_actuar() -> void:
	enemigo.hp = 3

	enemigo.aplicar_estado(
		CombatEntity.TipoEstado.VENENO, 3
	)

	_iniciar_combate()

	await _finalizar_turno()

	assert_int(manager.estado).is_equal(
		CombatManager.Estado.VICTORIA
	)

	assert_array(resultados).is_equal([true])

	# El enemigo no debe ejecutar ninguna acción.
	assert_array(eventos).is_equal([
		"jugador",
		"enemigo"
	])

	assert_array(vida_enemigo_al_actuar).is_empty()
	assert_int(jugador.hp).is_equal(100)


func test_jugador_muere_al_recuperar_turno() -> void:
	jugador.hp = 4

	_iniciar_combate()

	jugador.aplicar_estado(
		CombatEntity.TipoEstado.VENENO, 5
	)

	await _finalizar_turno()

	assert_int(jugador.hp).is_equal(0)

	assert_int(manager.estado).is_equal(
		CombatManager.Estado.DERROTA
	)

	assert_array(resultados).is_equal([false])

	# El segundo turno del jugador nunca comienza.
	assert_array(vida_al_iniciar_turno).is_equal([4])

	assert_array(eventos).is_equal([
		"jugador",
		"enemigo",
		"actua:A"
	])


func test_omitir_enemigo_que_muere_por_estados() -> void:
	var segundo_enemigo := _crear_enemigo("B")

	enemigo.hp = 3

	enemigo.aplicar_estado(
		CombatEntity.TipoEstado.SANGRADO, 3
	)

	manager.iniciar_combate(
		jugador,
		[enemigo, segundo_enemigo]
	)

	await _finalizar_turno()

	assert_int(segundo_enemigo.hp).is_equal(100)
	assert_int(segundo_enemigo.bloqueo).is_equal(5)

	assert_array(eventos).is_equal([
		"jugador",
		"enemigo",
		"actua:B",
		"jugador"
	])

	assert_array(resultados).is_empty()
	assert_bool(manager.es_turno_jugador()).is_true()


func test_trono_bonus_defensa_en_escudo_diferido() -> void:
	_iniciar_combate()

	jugador.bonus_defensa = 1.5

	await _jugar_trono()

	assert_int(jugador.bloqueo).is_equal(12)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(3)

	# Cambiar el multiplicador antes de recibir
	# el escudo adicional.
	jugador.bonus_defensa = 2.0

	await _finalizar_turno()

	# 12 de escudo anterior + 6 de escudo adicional.
	assert_int(jugador.bloqueo).is_equal(18)
	assert_int(jugador.bonus_escudo_pendiente).is_equal(0)
