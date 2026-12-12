class_name CardPlayValidator
extends RefCounted

var deck_manager: DeckManager
var ether_manager: EtherManager
var combat_manager: CombatManager
var player: CombatEntity
var resolver: CardEffectResolver

var consultar_bloqueo_local: Callable
var motivo_no_jugable: String = ""


func _init(
	p_deck_manager: DeckManager,
	p_ether_manager: EtherManager,
	p_combat_manager: CombatManager,
	p_player: CombatEntity,
	p_resolver: CardEffectResolver,
	p_consultar_bloqueo_local: Callable) -> void:

	deck_manager = p_deck_manager
	ether_manager = p_ether_manager
	combat_manager = p_combat_manager
	player = p_player
	resolver = p_resolver
	consultar_bloqueo_local = p_consultar_bloqueo_local


# ============================================================
# DISPONIBILIDAD GENERAL
# ============================================================

func acciones_disponibles(
	permitir_pago_pendiente: bool = false) -> bool:

	motivo_no_jugable = ""

	if not consultar_bloqueo_local.is_valid():
		motivo_no_jugable = "Sistema de combate no disponible"
		return false

	if not combat_manager.es_turno_jugador():
		motivo_no_jugable = "No es tu turno"
		return false

	if deck_manager.robo_cancelado:
		motivo_no_jugable = "El combate ya no está disponible"
		return false

	if deck_manager.robando:
		motivo_no_jugable = "Espera a que termine el robo de cartas"
		return false

	if resolver.ejecutando:
		motivo_no_jugable = "Espera a que termine el efecto actual"
		return false

	if resolver.contexto == null:
		motivo_no_jugable = "Sistema de efectos no disponible"
		return false

	# Consultar las operaciones coordinadas por Battle Scene.
	motivo_no_jugable = consultar_bloqueo_local.call(
		permitir_pago_pendiente)

	return motivo_no_jugable.is_empty()


# ============================================================
# VALIDACIÓN DE CARTAS
# ============================================================

func puede_jugar(
	carta: CardData,
	permitir_pago_pendiente: bool = false) -> bool:

	if not acciones_disponibles(permitir_pago_pendiente):
		return false

	# --------------------------------------------------------
	# VALIDACIÓN DE LA CARTA
	# --------------------------------------------------------

	if carta == null:
		motivo_no_jugable = "Carta no válida"
		return false

	if not carta in deck_manager.mano:
		motivo_no_jugable = "Esta carta ya no está disponible"
		return false

	# --------------------------------------------------------
	# VALIDACIÓN DE RECURSOS
	# --------------------------------------------------------

	if carta.costo_eter == null:
		motivo_no_jugable = "Esta carta no tiene un coste de éter configurado"
		return false

	if not carta.costo_eter.es_costo_valido():
		motivo_no_jugable = "La carta tiene un coste de éter inválido"
		return false
	
	if not ether_manager.puede_pagar(carta.costo_eter):
		motivo_no_jugable = "Éteres insuficientes"
		return false

	# --------------------------------------------------------
	# VALIDACIÓN DE REQUISITOS DE EFECTOS
	# --------------------------------------------------------

	for efecto: EffectData in carta.efectos:
		if efecto == null:
			continue

		if not efecto.puede_ejecutarse(resolver.contexto):
			motivo_no_jugable = "No se cumplen los requisitos de esta carta"
			return false

	# --------------------------------------------------------
	# CARTA JUGABLE
	# --------------------------------------------------------

	return true
