class_name BotonConSonido
extends Button

@export var color_deshabilitado: Color = Color(0.5, 0.5, 0.5, 1.0)

var color_original: Color
var estado_anterior: bool


func _ready() -> void:
	color_original = modulate
	estado_anterior = disabled

	mouse_entered.connect(_on_mouse_entered)
	_actualizar_apariencia()


func _process(_delta: float) -> void:
	if disabled != estado_anterior:
		estado_anterior = disabled
		_actualizar_apariencia()


func _on_mouse_entered() -> void:
	if not disabled:
		SFXManager.play_hover()


func _actualizar_apariencia() -> void:
	if disabled:
		modulate = color_original * color_deshabilitado
	else:
		modulate = color_original
