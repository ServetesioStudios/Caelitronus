class_name CardEffectResolver
extends Node

var contexto: CardEffectContext
var ejecutando: bool = false


func configurar(deck_manager: DeckManager) -> void:
	contexto = CardEffectContext.new(deck_manager)


# ============================================================
# EJECUCIÓN DE CARTAS
# ============================================================

func ejecutar_carta(
	carta: CardData,
	fuente: CombatEntity,
	objetivo: CombatEntity) -> bool:

	if ejecutando:
		push_warning("Ya hay una carta ejecutándose.")
		return false

	if contexto == null:
		push_error("CardEffectResolver no tiene contexto configurado.")
		return false

	if carta == null:
		push_error("CardEffectResolver: carta no válida.")
		return false

	# Preparar una nueva ejecución.
	contexto.cancelado = false
	ejecutando = true

	# Ejecutar los efectos respetando el orden de la carta.
	for efecto: EffectData in carta.efectos:
		if contexto.cancelado:
			break

		if efecto == null:
			continue

		# Proteger las referencias de las entidades.
		if (
			not is_instance_valid(fuente)
			or not is_instance_valid(objetivo)
		):
			contexto.cancelar_ejecucion()
			break

		# Los efectos pueden ser síncronos o asíncronos.
		# Esperar su finalización antes de continuar la ejecución.
		@warning_ignore("redundant_await")
		await efecto.ejecutar(contexto, fuente, objetivo)

	# Liberar el estado de ejecución.
	ejecutando = false

	return not contexto.cancelado


# ============================================================
# CANCELACIÓN
# ============================================================

func cancelar_ejecucion() -> void:
	if contexto == null:
		return

	if not ejecutando:
		return

	contexto.cancelar_ejecucion()
