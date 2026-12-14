
extends GdUnitTestSuite

const BATALLA_PRUEBA = preload(
	"res://Tests/auxiliares/batalla_de_prueba.gd"
)

const MANO_SCRIPT = preload(
	"res://Scripts/cartas/mano.gd"
)

const MARTIRIO = preload(
	"res://Data/cartas/rojo/golpe_rojo_consumeVida.tres"
)

const PROFETA = preload(
	"res://Data/cartas/rosa/robo_rosa.tres"
)


# ============================================================
# CONFIGURACIÓN
# ============================================================

var batalla
var enemigo: Enemy

var resultados: Array[bool] = []
var eventos_turno: Array[String] = []

var robo_finalizado: bool = false


func before_test() -> void:
	batalla = auto_free(BATALLA_PRUEBA.new())
	batalla.preparar_nodos()

	add_child(batalla)

	enemigo = auto_free(Enemy.new())
	enemigo.max_hp = 100
	enemigo.hp = 100

	batalla.enemy = enemigo
	batalla.combat_manager.enemigos.append(enemigo)

	resultados.clear()
	eventos_turno.clear()

	robo_finalizado = false

	# Conectar el resultado sin acceder a GameManager.
	batalla.combat_manager.combate_terminado.connect(
		_recibir_resultado
	)

	batalla.combat_manager.turno_jugador_iniciado.connect(
		func():
			eventos_turno.append("jugador")
	)

	batalla.combat_manager.turno_enemigo_iniciado.connect(
		func():
			eventos_turno.append("enemigo")
	)

	# Activar la presentación real del reciclaje.
	batalla.deck_manager.presentar_reciclaje = (
		batalla._presentar_reciclaje
	)

	_configurar_texturas_mazos()

	# Mantener las animaciones activas hasta que las
	# pruebas soliciten expresamente el cierre.
	batalla.animador_cartas.duracion_robo = 5.0
	batalla.animador_cartas.duracion_descarte = 5.0
	batalla.animador_cartas.duracion_reciclaje = 5.0


func after_test() -> void:
	if is_instance_valid(batalla):
		if batalla.is_inside_tree():
			batalla._cerrar_operaciones_combate()


# ============================================================
# FUNCIONES AUXILIARES
# ============================================================

func _recibir_resultado(victoria: bool) -> void:
	resultados.append(victoria)

	# Ejecutar el cierre real sin modificar la partida.
	batalla._cerrar_operaciones_combate()


func _configurar_texturas_mazos() -> void:
	var textura := GradientTexture2D.new()
	textura.gradient = Gradient.new()
	textura.width = 32
	textura.height = 48

	var contenedores: Array[Control] = [
		batalla.animador_cartas.origen_robo,
		batalla.animador_cartas.destino_descarte
	]

	for contenedor in contenedores:
		var imagen := TextureRect.new()
		imagen.name = "TextureRect"
		imagen.texture = textura
		imagen.size = Vector2(32, 48)

		contenedor.add_child(imagen)


func _crear_carta(
	nombre: String,
	rojo: int = 0,
	generico: int = 1) -> CardData:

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


func _preparar_mano(cartas: Array[CardData]) -> void:
	batalla.ether_manager.eteres.assign(
		_eteres_iniciales()
	)

	batalla.ether_manager.eteres_actualizados.emit()

	batalla.deck_manager.mano.assign(cartas)

	await batalla.mano_ui.mostrar_mano(
		batalla.deck_manager.mano
	)

	batalla._actualizar_interfaz_acciones()


func _obtener_carta_ui(indice: int) -> CardUI:
	return batalla.mano_ui.obtener_cartas_visuales()[indice]


func _esperar_condicion(condicion: Callable) -> bool:
	var limite := Time.get_ticks_msec() + 1500

	while not condicion.call():
		if Time.get_ticks_msec() >= limite:
			return false

		await get_tree().process_frame

	return true


func _ejecutar_robo(cantidad: int) -> void:
	await batalla.deck_manager.robar_cartas(cantidad)

	robo_finalizado = true


func _comprobar_animaciones_canceladas() -> void:
	assert_bool(
		batalla.animador_cartas.hay_robos_activos()
	).is_false()

	assert_bool(
		batalla.animador_cartas.hay_descartes_activos()
	).is_false()

	assert_bool(
		batalla.animador_cartas.hay_reciclaje_activo()
	).is_false()


func _comprobar_combate_cerrado() -> void:
	assert_bool(batalla.cerrando_combate).is_true()

	assert_bool(
		batalla.deck_manager.robo_cancelado
	).is_true()

	assert_bool(
		batalla.deck_manager.robando
	).is_false()

	assert_bool(
		batalla.card_effect_resolver.ejecutando
	).is_false()

	assert_bool(batalla.jugada_en_curso).is_false()
	assert_bool(batalla.finalizando_turno).is_false()

	assert_bool(
		batalla.btn_fin_turno.disabled
	).is_true()

	assert_bool(
		batalla.mano_ui.mano_cerrada
	).is_true()

	assert_bool(
		batalla.mano_ui.visible
	).is_false()

	assert_array(
		batalla.mano_ui.obtener_cartas_visuales()
	).is_empty()

	assert_bool(
		batalla.ether_ui.modo_seleccion
	).is_false()

	assert_object(batalla.carta_pendiente).is_null()
	assert_object(batalla.carta_ui_pendiente).is_null()
	assert_object(batalla.objetivo_pendiente).is_null()

	assert_bool(
		batalla.card_play_validator.acciones_disponibles()
	).is_false()

	_comprobar_animaciones_canceladas()


# ============================================================
# RESULTADOS DEL COMBATE
# ============================================================

func test_victoria_cierra_combate_una_sola_vez() -> void:
	var carta := _crear_carta("Ataque rojo", 1, 0)

	await _preparar_mano([carta])

	enemigo.hp = 15

	var indices_genericos: Array[int] = []

	await batalla._confirmar_jugada(
		carta,
		enemigo,
		_obtener_carta_ui(0),
		indices_genericos
	)

	assert_int(batalla.combat_manager.estado).is_equal(
		CombatManager.Estado.VICTORIA
	)

	assert_array(resultados).is_equal([true])

	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_equal([carta])

	assert_int(
		batalla.ether_manager.eteres[0]
	).is_equal(EtherManager.ETER_VACIO)

	_comprobar_combate_cerrado()

	# Intentar cerrar nuevamente el combate.
	var version: int = batalla.mano_ui.version_mano

	batalla.combat_manager.verificar_fin_combate()
	batalla._cerrar_operaciones_combate()
	batalla._cerrar_operaciones_combate()

	assert_array(resultados).is_equal([true])

	# La mano no debe cerrarse nuevamente.
	assert_int(
		batalla.mano_ui.version_mano
	).is_equal(version)


func test_derrota_impide_nuevas_acciones() -> void:
	var carta := _crear_carta("Ataque rojo", 1, 0)

	await _preparar_mano([carta])

	batalla.player.hp = 0

	assert_bool(
		batalla.combat_manager.verificar_fin_combate()
	).is_true()

	assert_int(batalla.combat_manager.estado).is_equal(
		CombatManager.Estado.DERROTA
	)

	assert_array(resultados).is_equal([false])

	_comprobar_combate_cerrado()

	# Intentar finalizar turno después de la derrota.
	batalla.btn_fin_turno.pressed.emit()

	assert_array(eventos_turno).is_empty()

	assert_array(
		batalla.deck_manager.mano
	).is_equal([carta])

	assert_array(
		batalla.ether_manager.eteres
	).is_equal(_eteres_iniciales())

	assert_int(enemigo.hp).is_equal(100)


func test_martirio_muerte_simultanea_cierra_en_derrota() -> void:
	await _preparar_mano([MARTIRIO])

	batalla.player.hp = 4
	enemigo.hp = 18

	batalla.intentar_jugar_carta(
		MARTIRIO,
		enemigo,
		_obtener_carta_ui(0)
	)

	assert_bool(
		batalla.ether_ui.modo_seleccion
	).is_true()

	# Completar el coste genérico de Martirio.
	batalla.ether_ui.botones[2].pressed.emit()

	assert_int(batalla.player.hp).is_equal(0)

	assert_int(batalla.combat_manager.estado).is_equal(
		CombatManager.Estado.DERROTA
	)

	assert_array(resultados).is_equal([false])

	assert_int(
		batalla.ether_manager.eteres[0]
	).is_equal(EtherManager.ETER_VACIO)

	assert_int(
		batalla.ether_manager.eteres[2]
	).is_equal(EtherManager.ETER_VACIO)

	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_equal([MARTIRIO])

	_comprobar_combate_cerrado()


# ============================================================
# CIERRE DURANTE PAGOS PENDIENTES
# ============================================================

func test_cerrar_combate_durante_pago_generico() -> void:
	var carta := _crear_carta("Coste doble", 0, 2)

	await _preparar_mano([carta])

	batalla.zona_drop.carta_soltada.emit(
		_obtener_carta_ui(0),
		Vector2(600, 300)
	)

	batalla.ether_ui.botones[1].pressed.emit()

	assert_object(batalla.carta_pendiente).is_same(carta)

	assert_bool(
		batalla.ether_ui.modo_seleccion
	).is_true()

	assert_array(
		batalla.ether_ui.indices_seleccionados
	).is_equal([1])

	assert_bool(
		batalla.zona_drop.carta_pendiente_visual.visible
	).is_true()

	# Finalizar el combate mientras el pago está pendiente.
	batalla.player.hp = 0
	batalla.combat_manager.verificar_fin_combate()

	_comprobar_combate_cerrado()

	assert_array(
		batalla.ether_ui.indices_seleccionados
	).is_empty()

	assert_bool(
		batalla.zona_drop.carta_pendiente_visual.visible
	).is_false()

	# Intentar completar el pago después del cierre.
	batalla.ether_ui.botones[3].pressed.emit()

	assert_array(
		batalla.ether_manager.eteres
	).is_equal(_eteres_iniciales())

	assert_array(
		batalla.deck_manager.mano
	).is_equal([carta])

	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_empty()

	assert_int(enemigo.hp).is_equal(100)


# ============================================================
# CIERRE DURANTE EFECTOS
# ============================================================

func test_cerrar_durante_mano_del_profeta() -> void:
	var carta_a := _crear_carta("Carta A")
	var carta_b := _crear_carta("Carta B")
	var carta_c := _crear_carta("Carta C")

	await _preparar_mano([PROFETA, carta_a])

	batalla.deck_manager.mazo_robo.assign([
		carta_b, carta_c
	])

	batalla.intentar_jugar_carta(
		PROFETA,
		batalla.player,
		_obtener_carta_ui(0)
	)

	var seleccion_iniciada: bool = await _esperar_condicion(
		func():
			return batalla.mano_ui.modo_actual == (
				MANO_SCRIPT.ModoInteraccion.SELECCIONAR_DESCARTE
			)
	)

	assert_bool(seleccion_iniciada).is_true()

	if not seleccion_iniciada:
		return

	assert_bool(batalla.jugada_en_curso).is_true()

	assert_bool(
		batalla.card_effect_resolver.ejecutando
	).is_true()

	# Interrumpir internamente una jugada ya confirmada.
	batalla.player.hp = 0
	batalla.combat_manager.verificar_fin_combate()

	var ejecucion_finalizada: bool = await _esperar_condicion(
		func():
			return not batalla.card_effect_resolver.ejecutando
	)

	assert_bool(ejecucion_finalizada).is_true()

	_comprobar_combate_cerrado()

	assert_bool(
		batalla.card_effect_resolver.contexto.cancelado
	).is_true()

	# El coste ya pagado no se devuelve.
	assert_int(
		batalla.ether_manager.eteres[3]
	).is_equal(EtherManager.ETER_VACIO)

	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_equal([PROFETA])

	# No se descarta otra carta ni se realiza el robo.
	assert_array(
		batalla.deck_manager.mano
	).is_equal([carta_a])

	assert_array(
		batalla.deck_manager.mazo_robo
	).is_equal([carta_b, carta_c])


# ============================================================
# CIERRE DURANTE ROBO Y RECICLAJE
# ============================================================

func test_cerrar_durante_animacion_de_robo() -> void:
	var carta_a := _crear_carta("Carta A")
	var carta_b := _crear_carta("Carta B")

	await _preparar_mano([])

	batalla.deck_manager.mazo_robo.append(carta_a)
	batalla.deck_manager.mazo_descarte.append(carta_b)

	_ejecutar_robo(2)

	var animacion_iniciada: bool = await _esperar_condicion(
		func():
			return batalla.animador_cartas.hay_robos_activos()
	)

	assert_bool(animacion_iniciada).is_true()

	if not animacion_iniciada:
		return

	assert_bool(
		batalla.deck_manager.robando
	).is_true()

	# La primera carta ya fue robada.
	assert_array(
		batalla.deck_manager.mano
	).is_equal([carta_a])

	batalla.player.hp = 0
	batalla.combat_manager.verificar_fin_combate()

	var terminado: bool = await _esperar_condicion(
		func():
			return robo_finalizado
	)

	assert_bool(terminado).is_true()

	_comprobar_combate_cerrado()

	# La primera carta permanece en la mano lógica.
	assert_array(
		batalla.deck_manager.mano
	).is_equal([carta_a])

	# El cierre impide continuar con el reciclaje.
	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_equal([carta_b])

	assert_array(
		batalla.deck_manager.mazo_robo
	).is_empty()


func test_cerrar_durante_animacion_de_reciclaje() -> void:
	var carta := _crear_carta("Carta reciclada")

	await _preparar_mano([])

	batalla.deck_manager.mazo_descarte.append(carta)

	_ejecutar_robo(1)

	var reciclaje_iniciado: bool = await _esperar_condicion(
		func():
			return (
				batalla.animador_cartas.hay_reciclaje_activo()
			)
	)

	assert_bool(reciclaje_iniciado).is_true()

	if not reciclaje_iniciado:
		return

	assert_bool(batalla.deck_manager.robando).is_true()

	# El reciclaje lógico ocurre antes de su animación.
	assert_array(
		batalla.deck_manager.mazo_robo
	).is_equal([carta])

	assert_array(
		batalla.deck_manager.mano
	).is_empty()

	batalla.player.hp = 0
	batalla.combat_manager.verificar_fin_combate()

	var terminado: bool = await _esperar_condicion(
		func():
			return robo_finalizado
	)

	assert_bool(terminado).is_true()

	_comprobar_combate_cerrado()

	# No se roba la carta después de cerrar el combate.
	assert_array(
		batalla.deck_manager.mazo_robo
	).is_equal([carta])

	assert_array(
		batalla.deck_manager.mano
	).is_empty()

	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_empty()


# ============================================================
# CIERRE DURANTE FINALIZACIÓN DEL TURNO
# ============================================================

func test_cerrar_mientras_se_descarta_la_mano() -> void:
	var carta_a := _crear_carta("Carta A")
	var carta_b := _crear_carta("Carta B")

	await _preparar_mano([carta_a, carta_b])

	batalla.btn_fin_turno.pressed.emit()

	assert_bool(batalla.finalizando_turno).is_true()

	assert_bool(
		batalla.animador_cartas.hay_descartes_activos()
	).is_true()

	assert_array(
		batalla.deck_manager.mano
	).is_empty()

	batalla.player.hp = 0
	batalla.combat_manager.verificar_fin_combate()

	var terminado: bool = await _esperar_condicion(
		func():
			return not batalla.finalizando_turno
	)

	assert_bool(terminado).is_true()

	_comprobar_combate_cerrado()

	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_equal([carta_a, carta_b])

	# Nunca debe comenzar el turno enemigo.
	assert_array(eventos_turno).is_empty()

	assert_int(batalla.combat_manager.estado).is_equal(
		CombatManager.Estado.DERROTA
	)


# ============================================================
# SALIDA DE ESCENA
# ============================================================

func test_salir_de_escena_durante_seleccion_descarte() -> void:
	var carta_a := _crear_carta("Carta A")
	var carta_b := _crear_carta("Carta B")

	await _preparar_mano([PROFETA, carta_a])

	batalla.deck_manager.mazo_robo.append(carta_b)

	batalla.intentar_jugar_carta(
		PROFETA,
		batalla.player,
		_obtener_carta_ui(0)
	)

	var seleccion_iniciada: bool = await _esperar_condicion(
		func():
			return batalla.mano_ui.modo_actual == (
				MANO_SCRIPT.ModoInteraccion.SELECCIONAR_DESCARTE
			)
	)

	assert_bool(seleccion_iniciada).is_true()

	if not seleccion_iniciada:
		return

	# Retirar la escena del árbol.
	# Esto ejecuta el _exit_tree() real de Battle Scene.
	remove_child(batalla)

	await get_tree().process_frame

	assert_bool(batalla.is_inside_tree()).is_false()
	assert_bool(batalla.cerrando_combate).is_true()

	assert_bool(
		batalla.deck_manager.robo_cancelado
	).is_true()

	assert_bool(
		batalla.card_effect_resolver.contexto.cancelado
	).is_true()

	assert_bool(
		batalla.card_effect_resolver.ejecutando
	).is_false()

	assert_bool(batalla.jugada_en_curso).is_false()

	_comprobar_animaciones_canceladas()

	assert_array(
		batalla.deck_manager.mano
	).is_equal([carta_a])

	assert_array(
		batalla.deck_manager.mazo_robo
	).is_equal([carta_b])

	assert_array(
		batalla.deck_manager.mazo_descarte
	).is_equal([PROFETA])

	# Salir de la escena no equivale a ganar o perder.
	assert_array(resultados).is_empty()

	# Liberar definitivamente la escena.
	batalla.queue_free()

	await get_tree().process_frame
	await get_tree().process_frame

	assert_bool(is_instance_valid(batalla)).is_false()
