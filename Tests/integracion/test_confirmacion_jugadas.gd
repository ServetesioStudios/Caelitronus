
extends GdUnitTestSuite

const BATALLA_PRUEBA = preload(
	"res://Tests/auxiliares/batalla_de_prueba.gd"
)


# ============================================================
# EFECTO AUXILIAR
# ============================================================

class EfectoDePrueba extends EffectData:

	var accion: Callable

	func ejecutar(
		_contexto: CardEffectContext,
		_fuente: CombatEntity,
		_objetivo: CombatEntity) -> void:

		await accion.call()


# ============================================================
# CONFIGURACIÓN
# ============================================================

var batalla
var enemigo: Enemy

var eventos: Array[String] = []
var estados_notificados: Array = []


func before_test() -> void:
	batalla = auto_free(BATALLA_PRUEBA.new())
	batalla.preparar_nodos()

	add_child(batalla)

	enemigo = auto_free(Enemy.new())
	enemigo.max_hp = 100
	enemigo.hp = 100

	batalla.enemy = enemigo
	batalla.combat_manager.enemigos.append(enemigo)

	eventos.clear()
	estados_notificados.clear()

	batalla.deck_manager.mano_actualizada.connect(
		func(_cartas: Array[CardData]):
			_registrar_estado("mano")
	)

	batalla.ether_manager.eteres_actualizados.connect(
		func():
			_registrar_estado("eteres")
	)


# ============================================================
# FUNCIONES AUXILIARES
# ============================================================

func _crear_carta(
	nombre: String,
	rojo: int = 0,
	generico: int = 0) -> CardData:

	var carta := CardData.new()
	carta.nombre = nombre

	carta.tipo_objetivo = (
		CardData.TipoObjetivo.ENEMIGO_FIJO
	)

	carta.costo_eter = CardCostData.new()
	carta.costo_eter.rojo = rojo
	carta.costo_eter.generico = generico

	var efecto := DamageEffectData.new()
	efecto.cantidad = 15

	carta.efectos.append(efecto)

	return carta


func _eteres_iniciales() -> Array[int]:
	return [
		EtherManager.ColorEter.ROJO,
		EtherManager.ColorEter.VIOLETA,
		EtherManager.ColorEter.VERDE,
		EtherManager.ColorEter.ROSA,
		EtherManager.ColorEter.CELESTE
	]


func _preparar_mano(
	cartas: Array[CardData],
	eteres: Array[int]) -> void:

	batalla.ether_manager.eteres.assign(eteres)
	batalla.ether_manager.eteres_actualizados.emit()

	batalla.deck_manager.mano.assign(cartas)

	await batalla.mano_ui.mostrar_mano(
		batalla.deck_manager.mano
	)

	batalla._actualizar_interfaz_acciones()

	eventos.clear()
	estados_notificados.clear()


func _obtener_carta_ui(indice: int) -> CardUI:
	return batalla.mano_ui.obtener_cartas_visuales()[indice]


func _registrar_estado(evento: String) -> void:
	eventos.append(evento)

	estados_notificados.append([
		batalla.deck_manager.mano.duplicate(),
		batalla.deck_manager.mazo_descarte.duplicate(),
		batalla.ether_manager.eteres.duplicate(),
		enemigo.hp,
		batalla.jugada_en_curso,
		batalla.btn_fin_turno.disabled
	])


func _esperar_mano() -> void:
	for i in range(10):
		if not batalla.mano_ui.reconstruyendo_mano:
			break

		await get_tree().process_frame

	assert_bool(
		batalla.mano_ui.reconstruyendo_mano
	).is_false()


func _comprobar_jugada_finalizada() -> void:
	assert_bool(batalla.jugada_en_curso).is_false()

	assert_bool(
		batalla.card_effect_resolver.ejecutando
	).is_false()

	assert_object(batalla.carta_pendiente).is_null()
	assert_object(batalla.carta_ui_pendiente).is_null()
	assert_object(batalla.objetivo_pendiente).is_null()

	assert_bool(
		batalla.ether_ui.modo_seleccion
	).is_false()

	assert_bool(
		batalla.btn_fin_turno.disabled
	).is_false()

	assert_bool(
		batalla.card_play_validator.acciones_disponibles()
	).is_true()


func _comprobar_sin_jugada(
	cartas: Array[CardData],
	eteres: Array[int]) -> void:

	assert_array(
		batalla.deck_manager.mano
	).is_equal(cartas)

	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_empty()

	assert_array(
		batalla.ether_manager.eteres
	).is_equal(eteres)

	assert_int(enemigo.hp).is_equal(100)
	assert_array(eventos).is_empty()
	assert_bool(batalla.jugada_en_curso).is_false()


# ============================================================
# PAGOS CORRECTOS
# ============================================================

func test_pago_especifico_y_notificaciones() -> void:
	var carta := _crear_carta("Ataque rojo", 1)
	var otra := _crear_carta("Otra carta", 0, 1)

	await _preparar_mano(
		[carta, otra],
		_eteres_iniciales()
	)

	var eteres_esperados := _eteres_iniciales()
	eteres_esperados[0] = EtherManager.ETER_VACIO

	batalla.intentar_jugar_carta(
		carta, enemigo, _obtener_carta_ui(0)
	)

	await _esperar_mano()

	assert_array(
		batalla.ether_manager.eteres
	).is_equal(eteres_esperados)

	assert_array(
		batalla.deck_manager.mano
	).is_equal([otra])

	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_equal([carta])

	assert_int(enemigo.hp).is_equal(85)

	# Las dos señales deben emitirse una sola vez.
	assert_array(eventos).is_equal([
		"mano", "eteres"
	])

	# Ambas señales deben observar los recursos ya confirmados,
	# pero todavía no debe haberse ejecutado el daño.
	for estado in estados_notificados:
		assert_array(estado[0]).is_equal([otra])
		assert_array(estado[1]).is_equal([carta])
		assert_array(estado[2]).is_equal(eteres_esperados)
		assert_int(estado[3]).is_equal(100)
		assert_bool(estado[4]).is_true()
		assert_bool(estado[5]).is_true()

	_comprobar_jugada_finalizada()

	assert_bool(
		_obtener_carta_ui(0).permitir_arrastre
	).is_true()


func test_pago_generico_automatico() -> void:
	var carta := _crear_carta("Ataque genérico", 0, 1)

	var eteres: Array[int] = [
		EtherManager.ETER_VACIO,
		EtherManager.ETER_VACIO,
		EtherManager.ColorEter.VERDE,
		EtherManager.ETER_VACIO,
		EtherManager.ETER_VACIO
	]

	await _preparar_mano([carta], eteres)

	batalla.intentar_jugar_carta(
		carta, enemigo, _obtener_carta_ui(0)
	)

	await _esperar_mano()

	assert_int(enemigo.hp).is_equal(85)

	assert_int(
		batalla.ether_manager.eteres[2]
	).is_equal(EtherManager.ETER_VACIO)

	assert_array(
		batalla.deck_manager.mano
	).is_empty()

	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_equal([carta])

	_comprobar_jugada_finalizada()


func test_pago_mixto_con_seleccion() -> void:
	var carta := _crear_carta("Ataque mixto", 1, 1)

	await _preparar_mano(
		[carta],
		_eteres_iniciales()
	)

	# Simular la carta soltada sobre la zona de juego.
	batalla.zona_drop.carta_soltada.emit(
		_obtener_carta_ui(0),
		Vector2(600, 300)
	)

	assert_object(batalla.carta_pendiente).is_same(carta)
	assert_bool(batalla.ether_ui.modo_seleccion).is_true()
	assert_bool(batalla.btn_fin_turno.disabled).is_true()

	assert_array(
		batalla.ether_ui.indices_reservados
	).is_equal([0])

	# El éter rojo está reservado para el coste específico.
	assert_bool(
		batalla.ether_ui.botones[0].disabled
	).is_true()

	_comprobar_sin_jugada(
		[carta], _eteres_iniciales()
	)

	# Seleccionar un éter reservado no debe confirmar nada.
	batalla.ether_ui.botones[0].pressed.emit()

	assert_array(
		batalla.ether_ui.indices_seleccionados
	).is_empty()

	# Seleccionar el éter verde para el coste genérico.
	batalla.ether_ui.botones[2].pressed.emit()

	await _esperar_mano()

	var esperados := _eteres_iniciales()
	esperados[0] = EtherManager.ETER_VACIO
	esperados[2] = EtherManager.ETER_VACIO

	assert_array(
		batalla.ether_manager.eteres
	).is_equal(esperados)

	assert_int(enemigo.hp).is_equal(85)

	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_equal([carta])

	assert_array(eventos).is_equal([
		"mano", "eteres"
	])

	_comprobar_jugada_finalizada()


func test_pago_parcial_de_dos_eteres_genericos() -> void:
	var carta := _crear_carta("Coste doble", 0, 2)

	await _preparar_mano(
		[carta], _eteres_iniciales()
	)

	batalla.intentar_jugar_carta(
		carta, enemigo, _obtener_carta_ui(0)
	)

	# Seleccionar solamente el primer éter.
	batalla.ether_ui.botones[1].pressed.emit()

	assert_array(
		batalla.ether_ui.indices_seleccionados
	).is_equal([1])

	assert_bool(
		batalla.ether_ui.seleccion_completa()
	).is_false()

	_comprobar_sin_jugada(
		[carta], _eteres_iniciales()
	)

	# Completar el pago.
	batalla.ether_ui.botones[3].pressed.emit()

	await _esperar_mano()

	var esperados := _eteres_iniciales()
	esperados[1] = EtherManager.ETER_VACIO
	esperados[3] = EtherManager.ETER_VACIO

	assert_array(
		batalla.ether_manager.eteres
	).is_equal(esperados)

	assert_int(enemigo.hp).is_equal(85)

	_comprobar_jugada_finalizada()


# ============================================================
# CANCELACIÓN Y VALIDACIÓN
# ============================================================

func test_cancelar_pago_pendiente() -> void:
	var carta := _crear_carta("Coste doble", 0, 2)

	await _preparar_mano(
		[carta], _eteres_iniciales()
	)

	batalla.zona_drop.carta_soltada.emit(
		_obtener_carta_ui(0),
		Vector2(600, 300)
	)

	assert_bool(
		batalla.zona_drop.carta_pendiente_visual.visible
	).is_true()

	batalla.ether_ui.botones[1].pressed.emit()

	batalla._cancelar_pago_pendiente()

	_comprobar_sin_jugada(
		[carta], _eteres_iniciales()
	)

	assert_bool(
		batalla.zona_drop.carta_pendiente_visual.visible
	).is_false()

	assert_bool(
		_obtener_carta_ui(0).permitir_arrastre
	).is_true()

	_comprobar_jugada_finalizada()


func test_rechazar_objetivo_invalido() -> void:
	var carta := _crear_carta("Ataque rojo", 1)

	await _preparar_mano(
		[carta], _eteres_iniciales()
	)

	# Una carta enemiga no puede dirigirse al jugador.
	batalla.intentar_jugar_carta(
		carta, batalla.player, _obtener_carta_ui(0)
	)

	_comprobar_sin_jugada(
		[carta], _eteres_iniciales()
	)

	assert_int(batalla.player.hp).is_equal(100)

	# Tampoco puede dirigirse a una entidad derrotada.
	enemigo.hp = 0

	batalla.intentar_jugar_carta(
		carta, enemigo, _obtener_carta_ui(0)
	)

	assert_array(
		batalla.ether_manager.eteres
	).is_equal(_eteres_iniciales())

	assert_array(
		batalla.deck_manager.mano
	).is_equal([carta])

	assert_array(eventos).is_empty()


func test_rechazar_eteres_insuficientes() -> void:
	var carta := _crear_carta("Ataque rojo", 1)

	var eteres := _eteres_iniciales()
	eteres[0] = EtherManager.ETER_VACIO

	await _preparar_mano([carta], eteres)

	batalla.intentar_jugar_carta(
		carta, enemigo, _obtener_carta_ui(0)
	)

	_comprobar_sin_jugada([carta], eteres)

	assert_str(batalla.aviso_combate.text).is_equal(
		"Éteres insuficientes"
	)


func test_rechazar_indice_generico_invalido() -> void:
	var carta := _crear_carta("Ataque genérico", 0, 1)

	await _preparar_mano(
		[carta], _eteres_iniciales()
	)

	var indices: Array[int] = [99]

	await batalla._confirmar_jugada(
		carta, enemigo, _obtener_carta_ui(0), indices
	)

	_comprobar_sin_jugada(
		[carta], _eteres_iniciales()
	)

	_comprobar_jugada_finalizada()


# ============================================================
# RESTAURACIÓN DE RECURSOS
# ============================================================

func test_restaurar_eteres_si_falla_retirada() -> void:
	var carta := _crear_carta("Ataque rojo", 1)

	await _preparar_mano(
		[carta], _eteres_iniciales()
	)

	batalla.mazo_prueba.fallar_retirada = true

	var card_ui := _obtener_carta_ui(0)
	var indices: Array[int] = []

	var ejecutar := func():
		await batalla._confirmar_jugada(
			carta, enemigo, card_ui, indices
		)

	await assert_error(ejecutar).is_push_error(
		"Batalla: no se pudo retirar la carta jugada."
	)

	# Demostrar que el pago ocurrió antes del fallo.
	assert_array(
		batalla.mazo_prueba.eteres_al_retirar
	).has_size(5)

	assert_int(
		batalla.mazo_prueba.eteres_al_retirar[0]
	).is_equal(EtherManager.ETER_VACIO)

	# Los éteres deben haber sido restaurados.
	_comprobar_sin_jugada(
		[carta], _eteres_iniciales()
	)

	_comprobar_jugada_finalizada()


# ============================================================
# IDENTIDAD DE CARTAS
# ============================================================

func test_retirar_la_copia_exacta_de_la_carta() -> void:
	var carta := _crear_carta("Ataque rojo", 1)
	var otra := _crear_carta("Otra carta", 0, 1)

	# Dos copias del mismo recurso CardData.
	await _preparar_mano(
		[carta, otra, carta],
		_eteres_iniciales()
	)

	# Jugar la última copia, no la primera.
	batalla.intentar_jugar_carta(
		carta, enemigo, _obtener_carta_ui(2)
	)

	await _esperar_mano()

	assert_array(
		batalla.deck_manager.mano
	).is_equal([carta, otra])

	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_equal([carta])

	assert_int(enemigo.hp).is_equal(85)

	_comprobar_jugada_finalizada()


func test_rechazar_card_ui_ajena_a_la_mano() -> void:
	var carta := _crear_carta("Ataque rojo", 1)

	await _preparar_mano(
		[carta], _eteres_iniciales()
	)

	var card_ui: CardUI = auto_free(CardUI.new())
	card_ui.carta = carta

	batalla.intentar_jugar_carta(
		carta, enemigo, card_ui
	)

	_comprobar_sin_jugada(
		[carta], _eteres_iniciales()
	)


func test_rechazar_otra_confirmacion_con_pago_pendiente() -> void:
	var carta := _crear_carta("Ataque genérico", 0, 1)
	var otra := _crear_carta("Ataque rojo", 1)

	await _preparar_mano(
		[carta, otra], _eteres_iniciales()
	)

	batalla.intentar_jugar_carta(
		carta, enemigo, _obtener_carta_ui(0)
	)

	var indices: Array[int] = []

	await batalla._confirmar_jugada(
		otra, enemigo, _obtener_carta_ui(1), indices
	)

	_comprobar_sin_jugada(
		[carta, otra], _eteres_iniciales()
	)

	# La selección original debe permanecer disponible.
	assert_object(batalla.carta_pendiente).is_same(carta)

	assert_bool(
		batalla.ether_ui.modo_seleccion
	).is_true()

	batalla._cancelar_pago_pendiente()


# ============================================================
# BLOQUEO DURANTE LA EJECUCIÓN
# ============================================================

func test_bloquear_jugadas_durante_un_efecto() -> void:
	var carta := _crear_carta("Ataque rojo", 1)
	var otra := _crear_carta("Ataque genérico", 0, 1)

	var efecto := EfectoDePrueba.new()

	efecto.accion = func():
		await get_tree().process_frame

		assert_bool(batalla.jugada_en_curso).is_true()

		assert_bool(
			batalla.card_effect_resolver.ejecutando
		).is_true()

		assert_bool(
			batalla.btn_fin_turno.disabled
		).is_true()

		assert_bool(
			batalla.card_play_validator.acciones_disponibles()
		).is_false()

		var siguiente_ui := _obtener_carta_ui(0)

		assert_bool(
			siguiente_ui.permitir_arrastre
		).is_false()

		# Intentar una segunda jugada durante la espera.
		batalla.intentar_jugar_carta(
			otra, enemigo, siguiente_ui
		)

		assert_array(
			batalla.deck_manager.mano
		).is_equal([otra])

		assert_int(enemigo.hp).is_equal(100)

		assert_object(batalla.carta_pendiente).is_null()

	# La espera ocurre antes de aplicar el daño.
	carta.efectos.insert(0, efecto)

	await _preparar_mano(
		[carta, otra], _eteres_iniciales()
	)

	var indices: Array[int] = []

	await batalla._confirmar_jugada(
		carta, enemigo, _obtener_carta_ui(0), indices
	)

	await _esperar_mano()

	assert_int(enemigo.hp).is_equal(85)

	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_equal([carta])

	assert_array(
		batalla.deck_manager.mano
	).is_equal([otra])

	assert_array(eventos).is_equal([
		"mano", "eteres"
	])

	var esperados := _eteres_iniciales()
	esperados[0] = EtherManager.ETER_VACIO

	assert_array(
		batalla.ether_manager.eteres
	).is_equal(esperados)

	_comprobar_jugada_finalizada()

	assert_bool(
		_obtener_carta_ui(0).permitir_arrastre
	).is_true()



func test_cancelar_pago_por_objetivo_liberado() -> void:
	var carta := _crear_carta("Ataque genérico", 0, 1)

	await _preparar_mano(
		[carta],
		_eteres_iniciales()
	)

	# Crear un objetivo temporal.
	var enemigo_temporal := Enemy.new()
	enemigo_temporal.max_hp = 100
	enemigo_temporal.hp = 100

	batalla.combat_manager.enemigos.append(
		enemigo_temporal
	)

	# Iniciar una jugada con selección de éteres.
	batalla.intentar_jugar_carta(
		carta,
		enemigo_temporal,
		_obtener_carta_ui(0)
	)

	assert_bool(
		batalla.ether_ui.modo_seleccion
	).is_true()

	assert_object(
		batalla.objetivo_pendiente
	).is_same(enemigo_temporal)

	# Simular la eliminación del objetivo durante la espera.
	batalla.combat_manager.enemigos.erase(
		enemigo_temporal
	)

	enemigo_temporal.free()

	assert_bool(
		is_instance_valid(batalla.objetivo_pendiente)
	).is_false()

	# Intentar completar el pago.
	batalla.ether_ui.botones[2].pressed.emit()

	# No deben consumirse recursos ni ejecutarse efectos.
	_comprobar_sin_jugada(
		[carta],
		_eteres_iniciales()
	)

	# La selección debe cerrarse y liberar la interfaz.
	_comprobar_jugada_finalizada()
