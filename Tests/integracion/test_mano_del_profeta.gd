
extends GdUnitTestSuite

const PROFETA = preload(
	"res://Data/cartas/normales/rosa/robo_rosa.tres"
)

const MANO_SCRIPT = preload(
	"res://Scripts/cartas/mano.gd"
)

const TOOLTIP_SCENE = preload(
	"res://Scenes/ui/card_tooltip.tscn"
)

var deck_manager: DeckManager
var resolver: CardEffectResolver
var jugador: Player

var mano
var boton_confirmar: Button
var ui_descarte: Control


# ============================================================
# CONFIGURACIÓN
# ============================================================

func before_test() -> void:
	deck_manager = auto_free(DeckManager.new())
	resolver = auto_free(CardEffectResolver.new())

	resolver.configurar(deck_manager)

	jugador = auto_free(Player.new())
	jugador.max_hp = 100
	jugador.hp = 100

	_crear_interfaz_de_prueba()

	resolver.contexto.configurar_mano(mano)

	deck_manager.mano_actualizada.connect(
		mano.mostrar_mano
	)

	deck_manager.cartas_robadas.connect(
		mano.registrar_cartas_robadas
	)

	deck_manager.presentar_robo = (
		mano.esperar_presentacion_robo
	)


# ============================================================
# INTERFAZ REDUCIDA PARA TESTING
# ============================================================

func _crear_interfaz_de_prueba() -> void:
	var contenedor: Control = auto_free(Control.new())
	contenedor.size = Vector2(1280, 720)

	var tooltip := TOOLTIP_SCENE.instantiate()
	tooltip.name = "CardTooltip"
	contenedor.add_child(tooltip)

	ui_descarte = Control.new()
	ui_descarte.name = "UISeleccionDescarte"

	var label_instruccion := Label.new()
	label_instruccion.name = "LabelInstruccion"

	boton_confirmar = Button.new()
	boton_confirmar.name = "BtnConfirmarDescarte"

	ui_descarte.add_child(label_instruccion)
	ui_descarte.add_child(boton_confirmar)

	contenedor.add_child(ui_descarte)

	mano = MANO_SCRIPT.new()
	mano.name = "Mano"
	mano.size = Vector2(900, 250)

	contenedor.add_child(mano)

	add_child(contenedor)

	# Evitar que el ratón real interfiera con las pruebas.
	mano.set_process(false)


# ============================================================
# FUNCIONES AUXILIARES
# ============================================================

func _crear_carta(nombre: String) -> CardData:
	var carta := CardData.new()
	carta.nombre = nombre
	carta.costo_eter = CardCostData.new()
	carta.costo_eter.generico = 1

	return carta


func _preparar_profeta(
	cartas_restantes: Array[CardData],
	cartas_robo: Array[CardData]) -> void:

	deck_manager.mano.append(PROFETA)
	deck_manager.mano.append_array(cartas_restantes)

	deck_manager.mazo_robo.assign(cartas_robo)

	# Simular una jugada que ya fue confirmada.
	assert_bool(
		deck_manager.jugar_carta(0, PROFETA, false)
	).is_true()

	await mano.mostrar_mano(deck_manager.mano)


func _seleccionar_y_confirmar(indice: int) -> void:
	assert_bool(resolver.ejecutando).is_true()

	assert_int(mano.modo_actual).is_equal(
		MANO_SCRIPT.ModoInteraccion.SELECCIONAR_DESCARTE
	)

	assert_bool(ui_descarte.visible).is_true()
	assert_bool(boton_confirmar.disabled).is_true()

	# No se puede confirmar sin seleccionar una carta.
	mano.confirmar_descarte()

	assert_bool(resolver.ejecutando).is_true()

	var cartas_visuales: Array[CardUI] = (
		mano.obtener_cartas_visuales()
	)

	if indice < 0 or indice >= cartas_visuales.size():
		assert_bool(false).is_true()
		_cancelar_para_liberar_espera()
		return

	var card_ui: CardUI = cartas_visuales[indice]

	# Durante el descarte no se permite jugar cartas.
	assert_bool(card_ui.permitir_arrastre).is_false()

	# Simular el clic mediante la señal real de CardUI.
	card_ui.carta_clickeada.emit(card_ui.carta)

	assert_bool(boton_confirmar.disabled).is_false()

	if boton_confirmar.disabled:
		_cancelar_para_liberar_espera()
		return

	# Simular la confirmación del jugador.
	boton_confirmar.pressed.emit()

	if (
		resolver.ejecutando
		and mano.modo_actual ==
			MANO_SCRIPT.ModoInteraccion.SELECCIONAR_DESCARTE
	):
		_cancelar_para_liberar_espera()


func _cancelar_para_liberar_espera() -> void:
	resolver.cancelar_ejecucion()

	# Protección de testing para no dejar una prueba
	# esperando indefinidamente si cambia la interfaz.
	if resolver.ejecutando:
		mano.seleccion_descarte_resuelta.emit(null)


func _cancelar_por_cierre_combate() -> void:
	assert_bool(resolver.ejecutando).is_true()

	assert_int(mano.modo_actual).is_equal(
		MANO_SCRIPT.ModoInteraccion.SELECCIONAR_DESCARTE
	)

	# Simular el cierre interno coordinado por Battle Scene.
	deck_manager.cancelar_robo()
	resolver.cancelar_ejecucion()


func _comprobar_estado_final() -> void:
	assert_bool(resolver.ejecutando).is_false()
	assert_bool(deck_manager.robando).is_false()

	assert_int(mano.modo_actual).is_equal(
		MANO_SCRIPT.ModoInteraccion.NORMAL
	)

	assert_bool(ui_descarte.visible).is_false()
	assert_bool(boton_confirmar.disabled).is_true()


# ============================================================
# DESCARTE Y ROBO
# ============================================================

func test_profeta_descarta_carta_seleccionada_y_roba_dos() -> void:
	var carta_a := _crear_carta("Carta A")
	var carta_b := _crear_carta("Carta B")
	var carta_c := _crear_carta("Carta C")
	var carta_d := _crear_carta("Carta D")

	await _preparar_profeta(
		[carta_a, carta_b],
		[carta_c, carta_d]
	)

	# Seleccionar la segunda carta disponible.
	_seleccionar_y_confirmar.call_deferred(1)

	var completado: bool = await resolver.ejecutar_carta(
		PROFETA, jugador, jugador
	)

	assert_bool(completado).is_true()

	assert_array(deck_manager.mano).is_equal([
		carta_a, carta_d, carta_c
	])

	assert_array(deck_manager.mazo_descarte).is_equal([
		PROFETA, carta_b
	])

	assert_array(deck_manager.mazo_robo).is_empty()

	assert_array(
		mano.obtener_cartas_visuales()
	).has_size(3)

	_comprobar_estado_final()


# ============================================================
# RECICLAJE
# ============================================================

func test_profeta_recicla_descarte_si_no_hay_mazo() -> void:
	var carta_a := _crear_carta("Carta A")

	await _preparar_profeta(
		[carta_a],
		[]
	)

	_seleccionar_y_confirmar.call_deferred(0)

	var completado: bool = await resolver.ejecutar_carta(
		PROFETA, jugador, jugador
	)

	assert_bool(completado).is_true()

	# Se reciclan las dos cartas descartadas.
	# El orden es aleatorio, por eso comprobamos su presencia.
	assert_array(deck_manager.mano).has_size(2)

	assert_bool(
		deck_manager.mano.has(PROFETA)
	).is_true()

	assert_bool(
		deck_manager.mano.has(carta_a)
	).is_true()

	assert_array(deck_manager.mazo_robo).is_empty()
	assert_array(deck_manager.mazo_descarte).is_empty()

	_comprobar_estado_final()


# ============================================================
# CANCELACIÓN INTERNA
# ============================================================

func test_profeta_cancelacion_durante_seleccion() -> void:
	var carta_a := _crear_carta("Carta A")
	var carta_b := _crear_carta("Carta B")
	var carta_c := _crear_carta("Carta C")

	await _preparar_profeta(
		[carta_a],
		[carta_b, carta_c]
	)

	_cancelar_por_cierre_combate.call_deferred()

	var completado: bool = await resolver.ejecutar_carta(
		PROFETA, jugador, jugador
	)

	assert_bool(completado).is_false()
	assert_bool(resolver.contexto.cancelado).is_true()
	assert_bool(deck_manager.robo_cancelado).is_true()

	# No se descarta ninguna carta adicional.
	assert_array(deck_manager.mano).is_equal([
		carta_a
	])

	# La carta utilizada no se devuelve a la mano.
	assert_array(deck_manager.mazo_descarte).is_equal([
		PROFETA
	])

	# Tampoco se roban cartas después de cancelar.
	assert_array(deck_manager.mazo_robo).is_equal([
		carta_b, carta_c
	])

	_comprobar_estado_final()


# ============================================================
# PROTECCIONES
# ============================================================

func test_profeta_sin_cartas_para_descartar() -> void:
	var carta_a := _crear_carta("Carta A")
	var carta_b := _crear_carta("Carta B")

	await _preparar_profeta(
		[],
		[carta_a, carta_b]
	)

	# Simular que la mano quedó vacía antes del efecto.
	var completado: bool = await resolver.ejecutar_carta(
		PROFETA, jugador, jugador
	)

	assert_bool(completado).is_false()
	assert_bool(resolver.contexto.cancelado).is_true()

	assert_array(deck_manager.mano).is_empty()

	assert_array(deck_manager.mazo_descarte).is_equal([
		PROFETA
	])

	assert_array(deck_manager.mazo_robo).is_equal([
		carta_a, carta_b
	])

	_comprobar_estado_final()
