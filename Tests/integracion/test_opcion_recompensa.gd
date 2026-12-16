extends GdUnitTestSuite

const OPCION_SCENE = preload(
	"res://Scenes/ui/opcion_recompensa.tscn")

const CARTA = preload(
	"res://Data/cartas/normales/rojo/golpe_rojo_consumeVida.tres")

var opcion: OpcionRecompensa


func before_test() -> void:
	opcion = auto_free(OPCION_SCENE.instantiate())
	add_child(opcion)

# ============================================================
# PRESENTACIÓN
# ============================================================

func test_configurar_carta() -> void:
	opcion.configurar(CARTA)

	assert_object(opcion.carta).is_same(CARTA)

	assert_object(
		opcion.card_ui.carta
	).is_same(CARTA)

	assert_str(
		opcion.descripcion_label.text
	).is_equal(CARTA.descripcion)

	assert_bool(
		opcion.card_ui.permitir_arrastre
	).is_false()

	assert_bool(opcion.btn_seleccion.disabled).is_false()


func test_marcar_y_desmarcar_seleccion() -> void:
	opcion.configurar(CARTA)

	assert_bool(opcion.borde_seleccion.visible).is_false()

	opcion.marcar_seleccion(true)

	assert_bool(opcion.borde_seleccion.visible).is_true()

	opcion.marcar_seleccion(false)

	assert_bool(opcion.borde_seleccion.visible).is_false()


# ============================================================
# INTERACCIÓN
# ============================================================

func test_emitir_seleccion_solicitada() -> void:
	opcion.configurar(CARTA)

	var seleccionadas: Array[CardData] = []

	opcion.seleccion_solicitada.connect(
		func(carta: CardData):
			seleccionadas.append(carta))

	opcion.btn_seleccion.pressed.emit()

	assert_array(seleccionadas).has_size(1)
	assert_array(seleccionadas).contains([CARTA])


func test_bloquear_seleccion() -> void:
	opcion.configurar(CARTA)

	var seleccionadas: Array[CardData] = []

	opcion.seleccion_solicitada.connect(
		func(carta: CardData):
			seleccionadas.append(carta))

	opcion.habilitar_seleccion(false)

	assert_bool(opcion.btn_seleccion.disabled).is_true()

	opcion.btn_seleccion.pressed.emit()

	assert_array(seleccionadas).is_empty()

	opcion.habilitar_seleccion(true)

	assert_bool(opcion.btn_seleccion.disabled).is_false()

	opcion.btn_seleccion.pressed.emit()

	assert_array(seleccionadas).has_size(1)


func test_no_seleccionar_sin_carta() -> void:
	var seleccionadas: Array[CardData] = []

	opcion.seleccion_solicitada.connect(
		func(carta: CardData):
			seleccionadas.append(carta))

	assert_bool(opcion.btn_seleccion.disabled).is_true()

	opcion.btn_seleccion.pressed.emit()

	assert_array(seleccionadas).is_empty()
