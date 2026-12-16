class_name PanelRecompensas
extends VBoxContainer

signal confirmacion_solicitada(carta: CardData)
signal cambio_solicitado

const OPCION_SCENE = preload(
	"res://Scenes/ui/opcion_recompensa.tscn")

@onready var indicacion: Label = $Indicacion
@onready var cartas_contenedor: HBoxContainer = $Cartas
@onready var btn_confirmar: Button = $BtnConfirmar
@onready var btn_omitir: Button = $AccionesSecundarias/BtnOmitir
@onready var btn_cambiar: Button = $AccionesSecundarias/Cambio/BtnCambiar
@onready var aviso_cambio: ConfirmationDialog = $AvisoCambio

var opciones: Array[OpcionRecompensa] = []
var carta_seleccionada: CardData

var _bloqueado: bool = true
var _cambio_disponible: bool = false
var _aviso_cambio_abierto: bool = false


func _ready() -> void:
	btn_confirmar.pressed.connect(_on_confirmar_pressed)
	btn_omitir.pressed.connect(_on_omitir_pressed)
	btn_cambiar.pressed.connect(_on_cambiar_pressed)

	aviso_cambio.confirmed.connect(_on_cambio_confirmado)
	aviso_cambio.canceled.connect(_on_cambio_cancelado)

	_actualizar_botones()


# ============================================================
# CONFIGURACIÓN DE RECOMPENSAS
# ============================================================

func configurar(
	cartas: Array[CardData],
	cambio_disponible: bool = false) -> void:

	_limpiar_opciones()

	carta_seleccionada = null
	_bloqueado = false
	_cambio_disponible = cambio_disponible
	_aviso_cambio_abierto = false

	aviso_cambio.hide()

	# Crear las opciones recibidas.
	for carta in cartas:
		if carta == null:
			continue

		var opcion := OPCION_SCENE.instantiate() as OpcionRecompensa

		cartas_contenedor.add_child(opcion)

		opcion.configurar(carta)

		opcion.seleccion_solicitada.connect(
			_on_seleccion_solicitada)

		opciones.append(opcion)

	if opciones.is_empty():
		indicacion.text = "No hay recompensas disponibles"
	else:
		indicacion.text = "Selecciona una recompensa"

	_actualizar_botones()


func _limpiar_opciones() -> void:
	for opcion in opciones:
		cartas_contenedor.remove_child(opcion)
		opcion.queue_free()

	opciones.clear()


# ============================================================
# SELECCIÓN DE CARTAS
# ============================================================

func _on_seleccion_solicitada(carta: CardData) -> void:
	if _bloqueado or _aviso_cambio_abierto or carta == null:
		return

	# Comprobar que la carta pertenece a las opciones mostradas.
	var encontrada: bool = false

	for opcion in opciones:
		if opcion.carta == carta:
			encontrada = true
			break

	if not encontrada:
		return

	carta_seleccionada = carta

	for opcion in opciones:
		opcion.marcar_seleccion(
			opcion.carta == carta_seleccionada)

	_actualizar_botones()


# ============================================================
# CONFIRMACIÓN Y OMISIÓN
# ============================================================

func _on_confirmar_pressed() -> void:
	if btn_confirmar.disabled or carta_seleccionada == null:
		return

	_emitir_confirmacion(carta_seleccionada)


func _on_omitir_pressed() -> void:
	if btn_omitir.disabled:
		return

	_emitir_confirmacion(null)


func _emitir_confirmacion(carta: CardData) -> void:
	if _bloqueado or _aviso_cambio_abierto:
		return

	# Bloquear la interacción antes de emitir la decisión.
	_bloqueado = true

	_actualizar_botones()

	confirmacion_solicitada.emit(carta)


# ============================================================
# CAMBIO DE RECOMPENSAS
# ============================================================

func actualizar_disponibilidad_cambio(disponible: bool) -> void:
	_cambio_disponible = disponible

	_actualizar_botones()


func _on_cambiar_pressed() -> void:
	if btn_cambiar.disabled:
		return

	_aviso_cambio_abierto = true

	_actualizar_botones()

	aviso_cambio.popup_centered(Vector2i(440, 150))


func _on_cambio_confirmado() -> void:
	if not _aviso_cambio_abierto:
		return

	_aviso_cambio_abierto = false
	aviso_cambio.hide()

	if _bloqueado or not _cambio_disponible:
		_actualizar_botones()
		return

	# Bloquear nuevas solicitudes hasta recibir la respuesta.
	# El consumo real del cambio corresponde a GameManager.
	_cambio_disponible = false

	_actualizar_botones()

	cambio_solicitado.emit()


func _on_cambio_cancelado() -> void:
	if not _aviso_cambio_abierto:
		return

	_aviso_cambio_abierto = false
	aviso_cambio.hide()

	# Conservar las opciones y la selección actual.
	_actualizar_botones()


# ============================================================
# ESTADO DE LOS BOTONES
# ============================================================

func _actualizar_botones() -> void:
	var interaccion_bloqueada := (
		_bloqueado or _aviso_cambio_abierto)

	btn_confirmar.disabled = (
		interaccion_bloqueada or carta_seleccionada == null)

	btn_omitir.disabled = interaccion_bloqueada

	btn_cambiar.disabled = (
		interaccion_bloqueada or not _cambio_disponible)

	for opcion in opciones:
		opcion.habilitar_seleccion(
			not interaccion_bloqueada)
