
extends GdUnitTestSuite

var deck_manager: DeckManager
var ether_manager: EtherManager
var combat_manager: CombatManager
var resolver: CardEffectResolver
var validator: CardPlayValidator
var jugador: Player
var enemigo: Enemy
var carta: CardData

var motivo_local: String = ""
var pago_pendiente: bool = false


# ============================================================
# CONFIGURACIÓN
# ============================================================

func before_test() -> void:
	deck_manager = auto_free(DeckManager.new())
	ether_manager = auto_free(EtherManager.new())
	combat_manager = auto_free(CombatManager.new())
	resolver = auto_free(CardEffectResolver.new())
	jugador = auto_free(Player.new())

	jugador.max_hp = 100
	jugador.hp = 100
	
	enemigo = auto_free(Enemy.new())
	enemigo.max_hp = 100
	enemigo.hp = 100

	combat_manager.player = jugador
	combat_manager.enemigos.append(enemigo)
	combat_manager.estado = CombatManager.Estado.TURNO_JUGADOR

	resolver.configurar(deck_manager)

	ether_manager.eteres.assign([
		EtherManager.ColorEter.ROJO,
		EtherManager.ColorEter.VIOLETA,
		EtherManager.ColorEter.VERDE,
		EtherManager.ColorEter.ROSA,
		EtherManager.ColorEter.CELESTE
	])

	motivo_local = ""
	pago_pendiente = false

	validator = CardPlayValidator.new(
		deck_manager,
		ether_manager,
		combat_manager,
		jugador,
		resolver,
		_consultar_bloqueo_local
	)

	carta = CardData.new()
	carta.costo_eter = CardCostData.new()
	carta.costo_eter.rojo = 1
	carta.efectos.append(DamageEffectData.new())

	deck_manager.mano.append(carta)


# Simular la respuesta de Battle Scene sin cargar su escena.
func _consultar_bloqueo_local(
	permitir_pago_pendiente: bool) -> String:

	if not motivo_local.is_empty():
		return motivo_local

	if pago_pendiente and not permitir_pago_pendiente:
		return "Termina o cancela el pago actual"

	return ""


# ============================================================
# DISPONIBILIDAD GENERAL
# ============================================================

func test_permitir_jugada_valida() -> void:
	assert_bool(validator.puede_jugar(carta)).is_true()
	assert_str(validator.motivo_no_jugable).is_empty()


func test_rechazar_jugada_en_turno_enemigo() -> void:
	combat_manager.estado = CombatManager.Estado.TURNO_ENEMIGO

	assert_bool(validator.puede_jugar(carta)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		"No es tu turno"
	)


func test_rechazar_jugada_con_jugador_muerto() -> void:
	jugador.hp = 0

	assert_bool(validator.puede_jugar(carta)).is_false()


func test_rechazar_jugada_con_robo_cancelado() -> void:
	deck_manager.cancelar_robo()

	assert_bool(validator.puede_jugar(carta)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		"El combate ya no está disponible"
	)


func test_rechazar_jugada_durante_robo() -> void:
	deck_manager.robando = true

	assert_bool(validator.puede_jugar(carta)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		"Espera a que termine el robo de cartas"
	)


func test_rechazar_jugada_durante_ejecucion() -> void:
	resolver.ejecutando = true

	assert_bool(validator.puede_jugar(carta)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		"Espera a que termine el efecto actual"
	)


func test_rechazar_jugada_sin_contexto() -> void:
	resolver.contexto = null

	assert_bool(validator.puede_jugar(carta)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		"Sistema de efectos no disponible"
	)


func test_rechazar_jugada_sin_callable_valido() -> void:
	validator.consultar_bloqueo_local = Callable()

	assert_bool(validator.puede_jugar(carta)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		"Sistema de combate no disponible"
	)


# ============================================================
# BLOQUEOS LOCALES
# ============================================================

func test_respetar_bloqueo_local() -> void:
	motivo_local = "El turno está finalizando"

	assert_bool(validator.puede_jugar(carta)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		motivo_local
	)


func test_rechazar_jugada_con_pago_pendiente() -> void:
	pago_pendiente = true

	assert_bool(validator.puede_jugar(carta)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		"Termina o cancela el pago actual"
	)


func test_permitir_confirmacion_de_pago_pendiente() -> void:
	pago_pendiente = true

	assert_bool(
		validator.puede_jugar(carta, true)
	).is_true()


func test_confirmar_pago_no_ignora_otros_bloqueos() -> void:
	pago_pendiente = true
	motivo_local = "El combate está finalizando"

	assert_bool(
		validator.puede_jugar(carta, true)
	).is_false()


# ============================================================
# VALIDACIÓN DE CARTAS
# ============================================================

func test_rechazar_carta_nula() -> void:
	assert_bool(validator.puede_jugar(null)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		"Carta no válida"
	)


func test_rechazar_carta_fuera_de_la_mano() -> void:
	deck_manager.mano.clear()

	assert_bool(validator.puede_jugar(carta)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		"Esta carta ya no está disponible"
	)


func test_rechazar_carta_sin_costo() -> void:
	carta.costo_eter = null

	assert_bool(validator.puede_jugar(carta)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		"Esta carta no tiene un coste de éter configurado"
	)


func test_rechazar_carta_con_costo_invalido() -> void:
	carta.costo_eter.rojo = 0

	assert_bool(validator.puede_jugar(carta)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		"La carta tiene un coste de éter inválido"
	)


func test_rechazar_carta_con_eteres_insuficientes() -> void:
	ether_manager.eteres[0] = EtherManager.ETER_VACIO

	assert_bool(validator.puede_jugar(carta)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		"Éteres insuficientes"
	)


# ============================================================
# REQUISITOS DE EFECTOS
# ============================================================

func test_rechazar_mano_del_profeta_sin_otras_cartas() -> void:
	var efecto := DrawDiscardEffectData.new()
	efecto.cantidad_descartar = 1
	efecto.cantidad_robar = 2

	carta.efectos.clear()
	carta.efectos.append(efecto)

	carta.costo_eter.rojo = 0
	carta.costo_eter.rosa = 1

	assert_bool(validator.puede_jugar(carta)).is_false()

	assert_str(validator.motivo_no_jugable).is_equal(
		"No se cumplen los requisitos de esta carta"
	)


func test_permitir_mano_del_profeta_con_otra_carta() -> void:
	var efecto := DrawDiscardEffectData.new()
	efecto.cantidad_descartar = 1
	efecto.cantidad_robar = 2

	carta.efectos.clear()
	carta.efectos.append(efecto)

	carta.costo_eter.rojo = 0
	carta.costo_eter.rosa = 1

	deck_manager.mano.append(CardData.new())

	assert_bool(validator.puede_jugar(carta)).is_true()


# ============================================================
# VALIDACIÓN DE OBJETIVOS
# ============================================================

func test_validar_objetivo_propio() -> void:
	carta.tipo_objetivo = CardData.TipoObjetivo.PROPIO

	assert_bool(
		validator.objetivo_valido(carta, jugador)
	).is_true()

	assert_bool(
		validator.objetivo_valido(carta, enemigo)
	).is_false()


func test_validar_objetivo_enemigo_fijo() -> void:
	carta.tipo_objetivo = CardData.TipoObjetivo.ENEMIGO_FIJO

	assert_bool(
		validator.objetivo_valido(carta, enemigo)
	).is_true()

	assert_bool(
		validator.objetivo_valido(carta, jugador)
	).is_false()


func test_validar_objetivo_enemigo_cualquiera() -> void:
	carta.tipo_objetivo = CardData.TipoObjetivo.ENEMIGO_CUALQUIERA

	assert_bool(
		validator.objetivo_valido(carta, enemigo)
	).is_true()

	assert_bool(
		validator.objetivo_valido(carta, jugador)
	).is_false()


func test_validar_objetivo_libre() -> void:
	carta.tipo_objetivo = CardData.TipoObjetivo.LIBRE

	assert_bool(
		validator.objetivo_valido(carta, jugador)
	).is_true()

	assert_bool(
		validator.objetivo_valido(carta, enemigo)
	).is_true()


func test_rechazar_objetivo_ajeno_al_combate() -> void:
	var enemigo_externo: Enemy = auto_free(Enemy.new())
	enemigo_externo.max_hp = 100
	enemigo_externo.hp = 100

	for tipo in CardData.TipoObjetivo.values():
		carta.tipo_objetivo = tipo

		assert_bool(
			validator.objetivo_valido(carta, enemigo_externo)
		).is_false()


func test_rechazar_objetivo_nulo() -> void:
	carta.tipo_objetivo = CardData.TipoObjetivo.LIBRE

	assert_bool(
		validator.objetivo_valido(carta, null)
	).is_false()


func test_rechazar_carta_nula_al_validar_objetivo() -> void:
	assert_bool(
		validator.objetivo_valido(null, enemigo)
	).is_false()


func test_rechazar_objetivo_derrotado() -> void:
	carta.tipo_objetivo = CardData.TipoObjetivo.LIBRE

	enemigo.hp = 0
	jugador.hp = 0

	assert_bool(
		validator.objetivo_valido(carta, enemigo)
	).is_false()

	assert_bool(
		validator.objetivo_valido(carta, jugador)
	).is_false()


func test_rechazar_objetivo_pendiente_de_eliminacion() -> void:
	var enemigo_temporal := Enemy.new()
	enemigo_temporal.max_hp = 100
	enemigo_temporal.hp = 100

	combat_manager.enemigos.append(enemigo_temporal)

	carta.tipo_objetivo = CardData.TipoObjetivo.ENEMIGO_FIJO

	enemigo_temporal.queue_free()

	assert_bool(
		validator.objetivo_valido(carta, enemigo_temporal)
	).is_false()


func test_rechazar_objetivo_retirado_del_combate() -> void:
	carta.tipo_objetivo = CardData.TipoObjetivo.ENEMIGO_FIJO

	# Comprobar que inicialmente sea un objetivo válido.
	assert_bool(
		validator.objetivo_valido(carta, enemigo)
	).is_true()

	# Retirar al enemigo del registro del combate.
	combat_manager.enemigos.erase(enemigo)

	# La entidad sigue existiendo, pero ya no pertenece al combate.
	assert_bool(
		validator.objetivo_valido(carta, enemigo)
	).is_false()


func test_validar_objetivo_no_modifica_recursos() -> void:
	carta.tipo_objetivo = CardData.TipoObjetivo.ENEMIGO_FIJO

	var eteres_anteriores := ether_manager.eteres.duplicate()
	var mano_anterior := deck_manager.mano.duplicate()

	for i in range(3):
		assert_bool(
			validator.objetivo_valido(carta, enemigo)
		).is_true()

	assert_array(ether_manager.eteres).is_equal(
		eteres_anteriores
	)

	assert_array(deck_manager.mano).is_equal(
		mano_anterior
	)

	assert_array(deck_manager.mazo_descarte).is_empty()
	assert_int(jugador.hp).is_equal(100)
	assert_int(enemigo.hp).is_equal(100)
	assert_bool(resolver.ejecutando).is_false()


# ============================================================
# REGRESIÓN
# ============================================================

func test_validar_no_modifica_recursos() -> void:
	var eteres_anteriores := ether_manager.eteres.duplicate()
	var mano_anterior := deck_manager.mano.duplicate()

	for i in range(3):
		assert_bool(validator.puede_jugar(carta)).is_true()

	assert_array(ether_manager.eteres).is_equal(
		eteres_anteriores
	)

	assert_array(deck_manager.mano).is_equal(
		mano_anterior
	)

	assert_array(deck_manager.mazo_descarte).is_empty()
	assert_bool(resolver.ejecutando).is_false()
	assert_int(jugador.hp).is_equal(100)


func test_limpiar_motivo_al_recuperar_disponibilidad() -> void:
	deck_manager.robando = true

	assert_bool(validator.puede_jugar(carta)).is_false()
	assert_bool(validator.motivo_no_jugable.is_empty()).is_false()

	deck_manager.robando = false

	assert_bool(validator.puede_jugar(carta)).is_true()
	assert_str(validator.motivo_no_jugable).is_empty()
