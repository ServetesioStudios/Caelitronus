extends Control

signal accion_solicitada(carta: CardData)
signal cambio_solicitado

@onready var label_mensaje: Label = $Mensaje
@onready var btn_accion: Button = $BtnAccion
@onready var label_accion: Label = $BtnAccion/texto
@onready var panel_recompensas: PanelRecompensas = $PanelRecompensas

var resultado: GameManager.ResultadoEncuentro = (
	GameManager.ResultadoEncuentro.DERROTA)


func _ready() -> void:
	btn_accion.pressed.connect(_on_btn_accion_pressed)

	panel_recompensas.confirmacion_solicitada.connect(
		_on_recompensa_confirmada)

	panel_recompensas.cambio_solicitado.connect(
		_on_cambio_solicitado)

	actualizar_mensaje()


# ============================================================
# CONFIGURACIÓN DEL RESULTADO
# ============================================================

func configurar(nuevo_resultado: GameManager.ResultadoEncuentro) -> void:
	resultado = nuevo_resultado

	if is_node_ready():
		actualizar_mensaje()


func actualizar_mensaje() -> void:
	panel_recompensas.hide()

	btn_accion.disabled = false
	btn_accion.visible = (
		resultado != GameManager.ResultadoEncuentro.VICTORIA)

	# Recuperar la posición original del mensaje.
	label_mensaje.offset_top = -220.0
	label_mensaje.offset_bottom = -120.0

	match resultado:
		GameManager.ResultadoEncuentro.DERROTA:
			label_mensaje.text = "GAME OVER"
			label_accion.text = "Volver al menú"

		GameManager.ResultadoEncuentro.FIN_DEMO:
			label_mensaje.text = "Continuará..."
			label_accion.text = "Volver al menú"

		GameManager.ResultadoEncuentro.VICTORIA:
			label_mensaje.text = "¡VICTORIA!"
			label_accion.text = "Continuar"

	_ajustar_tamano_boton()


# ============================================================
# PRESENTACIÓN DE RECOMPENSAS
# ============================================================

func mostrar_recompensas(
	cartas: Array[CardData],
	cambio_disponible: bool,
	error_confirmacion: bool = false) -> void:

	if resultado != GameManager.ResultadoEncuentro.VICTORIA:
		return

	# Dejar espacio para las cartas y sus descripciones.
	label_mensaje.offset_top = -315.0
	label_mensaje.offset_bottom = -215.0

	if error_confirmacion:
		label_mensaje.text = "No se pudo confirmar"
	else:
		label_mensaje.text = "¡VICTORIA!"

	btn_accion.disabled = true
	btn_accion.hide()

	panel_recompensas.configurar(
		cartas,
		cambio_disponible)

	panel_recompensas.show()


func actualizar_disponibilidad_cambio(disponible: bool) -> void:
	panel_recompensas.actualizar_disponibilidad_cambio(
		disponible)


# ============================================================
# INTERACCIONES
# ============================================================

func _on_recompensa_confirmada(carta: CardData) -> void:
	if resultado != GameManager.ResultadoEncuentro.VICTORIA:
		return

	if not panel_recompensas.visible:
		return

	accion_solicitada.emit(carta)


func _on_cambio_solicitado() -> void:
	if resultado != GameManager.ResultadoEncuentro.VICTORIA:
		return

	if not panel_recompensas.visible:
		return

	cambio_solicitado.emit()


func _on_btn_accion_pressed() -> void:
	if btn_accion.disabled or not btn_accion.visible:
		return

	btn_accion.disabled = true

	accion_solicitada.emit(null)


# ============================================================
# RECUPERACIÓN DE ERRORES
# ============================================================

func mostrar_error_confirmacion() -> void:
	panel_recompensas.hide()

	label_mensaje.offset_top = -220.0
	label_mensaje.offset_bottom = -120.0

	label_mensaje.text = "No se pudo confirmar"
	label_accion.text = "Reintentar"

	_ajustar_tamano_boton()

	btn_accion.show()
	btn_accion.disabled = false

func _ajustar_tamano_boton() -> void:
	var margen_horizontal: float = 25.0
	var ancho_minimo: float = 200.0

	var ancho_texto: float = label_accion.get_minimum_size().x
	var ancho_boton: float = maxf(
		ancho_minimo,
		ancho_texto + margen_horizontal * 2)

	btn_accion.offset_left = -ancho_boton / 2.0
	btn_accion.offset_right = ancho_boton / 2.0
