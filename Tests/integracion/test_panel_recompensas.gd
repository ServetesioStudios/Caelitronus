extends GdUnitTestSuite

const PANEL_SCENE = preload(
	"res://Scenes/ui/panel_recompensas.tscn")

const MARTIRIO = preload(
	"res://Data/cartas/normales/rojo/golpe_rojo_consumeVida.tres")

const DEFENSA = preload(
	"res://Data/cartas/normales/verde/defensa_verde_fuerte.tres")

const CURACION = preload(
	"res://Data/cartas/normales/violeta/cura_violeta_MasCuraConPocaVida.tres")

const ATAQUE = preload(
	"res://Data/cartas/normales/rojo/golpe_rojo_masDanoPocaVida.tres")

const ESCUDO = preload(
	"res://Data/cartas/normales/verde/defensa_verde_masEscudoSiNoTomaDano.tres")

const ROBO = preload(
	"res://Data/cartas/normales/rosa/robo_rosa.tres")


var panel: PanelRecompensas
var solicitudes: Array[CardData] = []


func before_test() -> void:
	solicitudes.clear()

	panel = auto_free(PANEL_SCENE.instantiate())
	add_child(panel)

	panel.confirmacion_solicitada.connect(
		func(carta: CardData):
			solicitudes.append(carta))


# ============================================================
# FUNCIONES AUXILIARES
# ============================================================

func _configurar_tres_cartas() -> bool:
	var cartas: Array[CardData] = [
		MARTIRIO,
		DEFENSA,
		CURACION
	]

	panel.configurar(cartas)

	assert_array(panel.opciones).has_size(3)

	return panel.opciones.size() == 3


# ============================================================
# CONFIGURACIÓN Y SELECCIÓN
# ============================================================

func test_configurar_opciones() -> void:
	if not _configurar_tres_cartas():
		return

	assert_int(
		panel.cartas_contenedor.get_child_count()
	).is_equal(3)

	assert_object(panel.opciones[0].carta).is_same(MARTIRIO)
	assert_object(panel.opciones[1].carta).is_same(DEFENSA)
	assert_object(panel.opciones[2].carta).is_same(CURACION)

	assert_bool(panel.carta_seleccionada == null).is_true()
	assert_bool(panel.btn_confirmar.disabled).is_true()
	assert_bool(panel.btn_omitir.disabled).is_false()
	assert_bool(panel.btn_cambiar.disabled).is_true()


func test_seleccion_exclusiva() -> void:
	if not _configurar_tres_cartas():
		return

	panel.opciones[0].btn_seleccion.pressed.emit()

	assert_object(
		panel.carta_seleccionada
	).is_same(MARTIRIO)

	assert_bool(
		panel.opciones[0].borde_seleccion.visible
	).is_true()

	assert_bool(panel.btn_confirmar.disabled).is_false()

	panel.opciones[1].btn_seleccion.pressed.emit()

	assert_object(
		panel.carta_seleccionada
	).is_same(DEFENSA)

	assert_bool(
		panel.opciones[0].borde_seleccion.visible
	).is_false()

	assert_bool(
		panel.opciones[1].borde_seleccion.visible
	).is_true()

	assert_bool(
		panel.opciones[2].borde_seleccion.visible
	).is_false()


# ============================================================
# CONFIRMACIÓN
# ============================================================

func test_no_confirmar_sin_seleccion() -> void:
	var cartas: Array[CardData] = [
		MARTIRIO,
		DEFENSA,
		CURACION
	]

	panel.configurar(cartas)

	assert_bool(panel.btn_confirmar.disabled).is_true()

	panel.btn_confirmar.pressed.emit()

	assert_array(solicitudes).is_empty()


func test_confirmar_carta_una_sola_vez() -> void:
	if not _configurar_tres_cartas():
		return

	panel.opciones[0].btn_seleccion.pressed.emit()
	panel.btn_confirmar.pressed.emit()

	assert_array(solicitudes).has_size(1)
	assert_array(solicitudes).contains([MARTIRIO])

	assert_bool(panel.btn_confirmar.disabled).is_true()
	assert_bool(panel.btn_omitir.disabled).is_true()

	for opcion in panel.opciones:
		assert_bool(opcion.btn_seleccion.disabled).is_true()

	# Rechazar solicitudes posteriores.
	panel.btn_confirmar.pressed.emit()
	panel.btn_omitir.pressed.emit()
	panel.opciones[1].btn_seleccion.pressed.emit()

	assert_array(solicitudes).has_size(1)

	assert_object(
		panel.carta_seleccionada
	).is_same(MARTIRIO)


func test_omitir_recompensa() -> void:
	if not _configurar_tres_cartas():
		return

	# Omitir incluso si había una carta seleccionada.
	panel.opciones[0].btn_seleccion.pressed.emit()

	panel.btn_omitir.pressed.emit()

	assert_array(solicitudes).has_size(1)

	if not solicitudes.is_empty():
		assert_bool(solicitudes[0] == null).is_true()

	assert_bool(panel.btn_confirmar.disabled).is_true()
	assert_bool(panel.btn_omitir.disabled).is_true()

	panel.btn_omitir.pressed.emit()

	assert_array(solicitudes).has_size(1)


# ============================================================
# CASOS ESPECIALES
# ============================================================

func test_sin_cartas_disponibles() -> void:
	var cartas: Array[CardData] = []

	panel.configurar(cartas)

	assert_array(panel.opciones).is_empty()

	assert_bool(panel.btn_confirmar.disabled).is_true()
	assert_bool(panel.btn_omitir.disabled).is_false()

	assert_str(
		panel.indicacion.text
	).is_equal("No hay recompensas disponibles")

	panel.btn_omitir.pressed.emit()

	assert_array(solicitudes).has_size(1)

	if not solicitudes.is_empty():
		assert_bool(solicitudes[0] == null).is_true()


func test_reconfigurar_opciones() -> void:
	if not _configurar_tres_cartas():
		return

	panel.opciones[0].btn_seleccion.pressed.emit()

	var nuevas_cartas: Array[CardData] = [
		DEFENSA,
		CURACION
	]

	panel.configurar(nuevas_cartas)

	assert_array(panel.opciones).has_size(2)

	assert_int(
		panel.cartas_contenedor.get_child_count()
	).is_equal(2)

	assert_bool(panel.carta_seleccionada == null).is_true()
	assert_bool(panel.btn_confirmar.disabled).is_true()

	for opcion in panel.opciones:
		assert_bool(opcion.borde_seleccion.visible).is_false()


# ============================================================
# CAMBIO DE RECOMPENSAS
# ============================================================

func test_disponibilidad_cambio() -> void:
	var cartas: Array[CardData] = [
		MARTIRIO,
		DEFENSA,
		CURACION
	]

	panel.configurar(cartas, true)

	assert_bool(panel.btn_cambiar.disabled).is_false()

	panel.actualizar_disponibilidad_cambio(false)

	assert_bool(panel.btn_cambiar.disabled).is_true()

	panel.actualizar_disponibilidad_cambio(true)

	assert_bool(panel.btn_cambiar.disabled).is_false()


func test_cambiar_requiere_confirmacion() -> void:
	var cartas: Array[CardData] = [
		MARTIRIO,
		DEFENSA,
		CURACION
	]

	panel.configurar(cartas, true)

	var cambios: Array[int] = []

	panel.cambio_solicitado.connect(
		func():
			cambios.append(1))

	panel.btn_cambiar.pressed.emit()

	assert_bool(panel.aviso_cambio.visible).is_true()
	assert_array(cambios).is_empty()

	# Bloquear interacciones mientras se muestra el aviso.
	assert_bool(panel.btn_confirmar.disabled).is_true()
	assert_bool(panel.btn_omitir.disabled).is_true()

	for opcion in panel.opciones:
		assert_bool(opcion.btn_seleccion.disabled).is_true()


func test_cancelar_cambio_conserva_seleccion() -> void:
	var cartas: Array[CardData] = [
		MARTIRIO,
		DEFENSA,
		CURACION
	]

	panel.configurar(cartas, true)

	var cambios: Array[int] = []

	panel.cambio_solicitado.connect(
		func():
			cambios.append(1))

	panel.opciones[0].btn_seleccion.pressed.emit()
	panel.btn_cambiar.pressed.emit()

	panel.aviso_cambio.canceled.emit()

	assert_bool(panel.aviso_cambio.visible).is_false()
	assert_array(cambios).is_empty()

	assert_object(
		panel.carta_seleccionada
	).is_same(MARTIRIO)

	assert_bool(
		panel.opciones[0].borde_seleccion.visible
	).is_true()

	assert_bool(panel.btn_confirmar.disabled).is_false()
	assert_bool(panel.btn_cambiar.disabled).is_false()


func test_confirmar_cambio_emite_una_sola_vez() -> void:
	var cartas: Array[CardData] = [
		MARTIRIO,
		DEFENSA,
		CURACION
	]

	panel.configurar(cartas, true)

	var cambios: Array[int] = []

	panel.cambio_solicitado.connect(
		func():
			cambios.append(1))

	panel.btn_cambiar.pressed.emit()
	panel.aviso_cambio.confirmed.emit()

	assert_array(cambios).has_size(1)

	assert_bool(panel.aviso_cambio.visible).is_false()
	assert_bool(panel.btn_cambiar.disabled).is_true()

	# No permitir una segunda solicitud.
	panel.btn_cambiar.pressed.emit()
	panel.aviso_cambio.confirmed.emit()

	assert_array(cambios).has_size(1)


func test_renovar_cartas_despues_del_cambio() -> void:
	var cartas: Array[CardData] = [
		MARTIRIO,
		DEFENSA,
		CURACION
	]

	panel.configurar(cartas, true)

	panel.opciones[0].btn_seleccion.pressed.emit()

	var nuevas_cartas: Array[CardData] = [
		ATAQUE,
		ESCUDO,
		ROBO
	]

	# Simular una respuesta exitosa de GameManager.
	panel.cambio_solicitado.connect(
		func():
			panel.configurar(nuevas_cartas, false))

	panel.btn_cambiar.pressed.emit()
	panel.aviso_cambio.confirmed.emit()

	assert_array(panel.opciones).has_size(3)

	assert_object(panel.opciones[0].carta).is_same(ATAQUE)
	assert_object(panel.opciones[1].carta).is_same(ESCUDO)
	assert_object(panel.opciones[2].carta).is_same(ROBO)

	assert_bool(panel.carta_seleccionada == null).is_true()
	assert_bool(panel.btn_confirmar.disabled).is_true()
	assert_bool(panel.btn_cambiar.disabled).is_true()
	assert_bool(panel.btn_omitir.disabled).is_false()

	for opcion in panel.opciones:
		assert_bool(opcion.borde_seleccion.visible).is_false()
		assert_bool(opcion.btn_seleccion.disabled).is_false()


func test_bloquear_cambio_tras_confirmar_recompensa() -> void:
	var cartas: Array[CardData] = [
		MARTIRIO,
		DEFENSA,
		CURACION
	]

	panel.configurar(cartas, true)

	var cambios: Array[int] = []

	panel.cambio_solicitado.connect(
		func():
			cambios.append(1))

	panel.opciones[0].btn_seleccion.pressed.emit()
	panel.btn_confirmar.pressed.emit()

	assert_bool(panel.btn_cambiar.disabled).is_true()

	panel.btn_cambiar.pressed.emit()
	panel.aviso_cambio.confirmed.emit()

	assert_bool(panel.aviso_cambio.visible).is_false()
	assert_array(cambios).is_empty()
