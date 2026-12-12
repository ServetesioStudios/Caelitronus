class_name CardEffectContext
extends RefCounted

var deck_manager: DeckManager
var animador_cartas: AnimadorCartas
var mano_ui: Control

var cancelado: bool = false


func _init(p_deck_manager: DeckManager) -> void:
	deck_manager = p_deck_manager


# ============================================================
# CONFIGURACIÓN
# ============================================================

func configurar_mano(p_mano_ui: Control) -> void:
	mano_ui = p_mano_ui


# ============================================================
# CONSULTAS
# ============================================================

func cantidad_cartas_en_mano() -> int:
	return deck_manager.mano.size()


# ============================================================
# ACCIONES SOBRE EL MAZO
# ============================================================

func robar_cartas(cantidad: int) -> void:
	if cancelado or cantidad <= 0:
		return

	# Esperar las animaciones de descarte.
	if is_instance_valid(animador_cartas):
		if animador_cartas.hay_descartes_activos():
			await animador_cartas.esperar_descartes()

			if cancelado:
				return

			# Pausa visual entre descarte y robo.
			if is_instance_valid(animador_cartas):
				var pausa: float = animador_cartas.pausa_descarte_robo

				if pausa > 0.0:
					await animador_cartas.get_tree().create_timer(pausa).timeout

	# Verificar nuevamente después de las esperas.
	if cancelado:
		return

	if not is_instance_valid(deck_manager):
		return

	await deck_manager.robar_cartas(cantidad)


func descartar_carta(card_ui: CardUI) -> bool:
	if cancelado:
		return false

	if not is_instance_valid(deck_manager):
		cancelado = true
		return false

	if deck_manager.robo_cancelado:
		cancelado = true
		return false

	if not is_instance_valid(mano_ui):
		cancelado = true
		return false

	if not is_instance_valid(card_ui):
		cancelado = true
		return false

	var indice: int = mano_ui.obtener_indice_carta(card_ui)
	var carta: CardData = card_ui.carta

	if not deck_manager.es_carta_en_indice(indice, carta):
		cancelado = true
		return false

	# Capturar la apariencia y posición actual.
	var centro_global: Vector2 = (
		card_ui.get_global_transform()
		* (card_ui.size / 2.0)
	)

	var tamano: Vector2 = card_ui.size
	var rotacion: float = card_ui.rotation_degrees
	var escala: Vector2 = card_ui.scale

	# Realizar el descarte lógico.
	if not deck_manager.descartar_carta(indice, carta):
		cancelado = true
		return false

	# Reproducir la animación desde la mano.
	if is_instance_valid(animador_cartas):
		animador_cartas.animar_descarte(
			carta,
			centro_global,
			tamano,
			rotacion,
			escala
		)

	return true


# ============================================================
# SELECCIÓN INTERACTIVA
# ============================================================

func solicitar_descarte() -> CardUI:
	if cancelado:
		return null

	if not is_instance_valid(mano_ui):
		push_error("CardEffectContext: no hay una mano configurada.")
		cancelado = true
		return null

	if not is_instance_valid(deck_manager):
		cancelado = true
		return null

	# Esperar a que la mano termine su presentación.
	await mano_ui.esperar_presentacion_robo()

	# La ejecución pudo cancelarse durante la espera.
	if cancelado:
		return null

	if (
		not is_instance_valid(mano_ui)
		or not mano_ui.is_inside_tree()
		or not is_instance_valid(deck_manager)
		or deck_manager.robo_cancelado
	):
		cancelado = true
		return null

	if deck_manager.mano.is_empty():
		cancelado = true
		return null

	# Solicitar la selección interactiva.
	mano_ui.iniciar_seleccion_descarte()

	var card_ui: CardUI = await mano_ui.seleccion_descarte_resuelta

	# Comprobar si se canceló durante la selección.
	if cancelado:
		return null

	if (
		not is_instance_valid(mano_ui)
		or not mano_ui.is_inside_tree()
		or not is_instance_valid(deck_manager)
	):
		cancelado = true
		return null

	mano_ui.finalizar_seleccion_descarte()

	if not is_instance_valid(card_ui):
		cancelado = true
		return null

	var indice: int = mano_ui.obtener_indice_carta(card_ui)

	if not deck_manager.es_carta_en_indice(indice, card_ui.carta):
		cancelado = true
		return null

	return card_ui

# ============================================================
# CANCELACIÓN
# ============================================================

func cancelar_ejecucion() -> void:
	cancelado = true

	if is_instance_valid(mano_ui):
		mano_ui.cancelar_seleccion_descarte()
