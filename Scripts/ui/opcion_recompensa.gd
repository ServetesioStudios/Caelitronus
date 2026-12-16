class_name OpcionRecompensa
extends VBoxContainer

signal seleccion_solicitada(carta: CardData)

@onready var card_ui: CardUI = $Marco/CardUI
@onready var borde_seleccion: Panel = $Marco/BordeSeleccion
@onready var btn_seleccion: Button = $Marco/BtnSeleccion
@onready var descripcion_label: Label = $Descripcion

var carta: CardData


func _ready() -> void:
	btn_seleccion.pressed.connect(_on_btn_seleccion_pressed)

	card_ui.permitir_arrastre = false
	borde_seleccion.hide()
	btn_seleccion.disabled = true

	card_ui.hide()
	descripcion_label.text = ""


# ============================================================
# CONFIGURACIÓN VISUAL
# ============================================================

func configurar(data: CardData) -> void:
	carta = data

	marcar_seleccion(false)
	habilitar_seleccion(carta != null)

	if carta == null:
		card_ui.hide()
		descripcion_label.text = ""
		return

	card_ui.setear_carta(carta)
	card_ui.show()

	descripcion_label.text = carta.descripcion


func marcar_seleccion(seleccionada: bool) -> void:
	borde_seleccion.visible = seleccionada and carta != null


func habilitar_seleccion(habilitada: bool) -> void:
	btn_seleccion.disabled = not habilitada or carta == null


# ============================================================
# INTERACCIÓN
# ============================================================

func _on_btn_seleccion_pressed() -> void:
	if btn_seleccion.disabled or carta == null:
		return

	seleccion_solicitada.emit(carta)
