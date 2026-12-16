
extends Control

signal accion_solicitada


@onready var label_mensaje: Label = $Mensaje
@onready var btn_accion: Button = $BtnAccion
@onready var label_accion: Label = $BtnAccion/texto

var resultado: GameManager.ResultadoEncuentro = (
	GameManager.ResultadoEncuentro.DERROTA)


func _ready() -> void:
	btn_accion.pressed.connect(_on_btn_accion_pressed)
	actualizar_mensaje()


func configurar(nuevo_resultado: GameManager.ResultadoEncuentro) -> void:
	resultado = nuevo_resultado

	if is_node_ready():
		actualizar_mensaje()


func actualizar_mensaje() -> void:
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


func _on_btn_accion_pressed() -> void:
	if btn_accion.disabled:
		return
	
	btn_accion.disabled = true
	accion_solicitada.emit()


func mostrar_error_confirmacion() -> void:
	label_mensaje.text = "No se pudo confirmar"
	label_accion.text = "Reintentar"

	_ajustar_tamano_boton()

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
