
extends "res://Scripts/batalla/battle_scene.gd"

const MANO_SCRIPT = preload(
	"res://Scripts/cartas/mano.gd"
)

const DROP_ZONE_SCRIPT = preload(
	"res://Scripts/ui/drop_zone.gd"
)

const TOOLTIP_SCENE = preload(
	"res://Scenes/ui/card_tooltip.tscn"
)


# ============================================================
# CLASES AUXILIARES
# ============================================================

class JugadorDePrueba extends Player:

	func _ready() -> void:
		pass


class MazoDePrueba extends DeckManager:

	var fallar_retirada: bool = false

	var gestor_eteres: EtherManager
	var eteres_al_retirar: Array[int] = []

	func jugar_carta(
		indice: int,
		carta: CardData,
		notificar: bool = true) -> bool:

		eteres_al_retirar.assign(gestor_eteres.eteres)

		if fallar_retirada:
			return false

		return super.jugar_carta(
			indice, carta, notificar
		)


var mazo_prueba: MazoDePrueba


# ============================================================
# CONSTRUCCIÓN DEL ENTORNO
# ============================================================

func preparar_nodos() -> void:
	var combate := CombatManager.new()
	_agregar_nodo(self, combate, "CombatManager")

	var eteres := EtherManager.new()
	_agregar_nodo(self, eteres, "EtherManager")

	mazo_prueba = MazoDePrueba.new()
	mazo_prueba.gestor_eteres = eteres

	_agregar_nodo(self, mazo_prueba, "DeckManager")

	var resolver := CardEffectResolver.new()
	_agregar_nodo(self, resolver, "CardEffectResolver")

	var canvas := CanvasLayer.new()
	_agregar_nodo(self, canvas, "CanvasLayer")

	# Jugador sin acceso a GameManager.
	var jugador := JugadorDePrueba.new()
	jugador.max_hp = 100
	jugador.hp = 100
	jugador.esquive = 0

	_crear_indicadores_jugador(jugador)

	_agregar_nodo(canvas, jugador, "player")

	# Interfaz de selección de descarte.
	var tooltip := TOOLTIP_SCENE.instantiate()
	_agregar_nodo(canvas, tooltip, "CardTooltip")

	var seleccion := Control.new()

	_agregar_nodo(
		seleccion, Label.new(), "LabelInstruccion"
	)

	_agregar_nodo(
		seleccion, Button.new(), "BtnConfirmarDescarte"
	)

	_agregar_nodo(
		canvas, seleccion, "UISeleccionDescarte"
	)

	# Mano real.
	var mano = MANO_SCRIPT.new()
	mano.size = Vector2(900, 250)
	_agregar_nodo(canvas, mano, "Mano")

	# Zona de cartas pendientes.
	var zona = DROP_ZONE_SCRIPT.new()
	zona.size = Vector2(1280, 720)
	_agregar_nodo(canvas, zona, "DropZone")

	# Interfaz real de selección de éteres.
	var interfaz_eter := EtherUI.new()
	interfaz_eter.ether_manager = eteres

	_agregar_nodo(
		interfaz_eter,
		HBoxContainer.new(),
		"HBoxContainer"
	)

	_agregar_nodo(
		interfaz_eter,
		Label.new(),
		"Label_elegirEter"
	)

	_agregar_nodo(canvas, interfaz_eter, "EtherUI")

	# Botón y avisos.
	_agregar_nodo(
		canvas, BotonFinTurno.new(), "BtnFinTurno"
	)

	_agregar_nodo(
		canvas, AvisoCombate.new(), "AvisoCombate"
	)

	# Contadores y animación de cartas.
	var interfaz_mazos := UIMazos.new()

	var mazo_robo_ui := Control.new()
	_agregar_nodo(
		mazo_robo_ui, Label.new(), "LabelCantidad"
	)

	var mazo_descarte_ui := Control.new()
	_agregar_nodo(
		mazo_descarte_ui, Label.new(), "LabelCantidad"
	)

	_agregar_nodo(
		interfaz_mazos, mazo_robo_ui, "MazoRobo"
	)

	_agregar_nodo(
		interfaz_mazos, mazo_descarte_ui, "MazoDescarte"
	)

	_agregar_nodo(canvas, interfaz_mazos, "UIMazos")

	var animador := AnimadorCartas.new()
	animador.origen_robo = mazo_robo_ui
	animador.destino_descarte = mazo_descarte_ui

	_agregar_nodo(canvas, animador, "AnimadorCartas")


func _agregar_nodo(
	padre: Node,
	hijo: Node,
	nombre_nodo: String) -> void:

	hijo.name = nombre_nodo
	padre.add_child(hijo)


func _crear_indicadores_jugador(jugador: Player) -> void:
	var barra := ProgressBar.new()
	barra.max_value = 100
	barra.value = 100

	_agregar_nodo(barra, Label.new(), "LabelHealth")
	_agregar_nodo(jugador, barra, "HealthBar")

	var escudo := Control.new()
	_agregar_nodo(escudo, Label.new(), "LabelShield")
	_agregar_nodo(jugador, escudo, "Shield")


# ============================================================
# INICIALIZACIÓN EXCLUSIVA DE TESTING
# ============================================================

func _ready() -> void:
	# No ejecutar super._ready().
	# Evitamos cargar la partida, música y encuentro real.

	set_process(false)
	set_process_unhandled_key_input(false)

	mano_ui.set_process(false)

	combat_manager.player = player
	combat_manager.estado = CombatManager.Estado.TURNO_JUGADOR

	card_effect_resolver.configurar(deck_manager)

	card_effect_resolver.contexto.configurar_mano(
		mano_ui
	)

	card_effect_resolver.contexto.animador_cartas = (
		animador_cartas
	)

	card_play_validator = CardPlayValidator.new(
		deck_manager,
		ether_manager,
		combat_manager,
		player,
		card_effect_resolver,
		_motivo_bloqueo_local
	)

	mano_ui.card_play_validator = card_play_validator
	mano_ui.animador_cartas = animador_cartas

	ui_mazos.configurar(deck_manager)

	btn_fin_turno.configurar(
		deck_manager,
		ether_manager,
		combat_manager,
		card_play_validator
	)

	deck_manager.mano_actualizada.connect(
		mano_ui.mostrar_mano
	)

	deck_manager.cartas_robadas.connect(
		mano_ui.registrar_cartas_robadas
	)

	deck_manager.estado_robo_actualizado.connect(
		_on_estado_robo_actualizado
	)

	deck_manager.presentar_robo = _presentar_robo

	ether_manager.eteres_actualizados.connect(
		mano_ui.actualizar_disponibilidad_todas
	)

	ether_ui.seleccion_actualizada.connect(
		_on_seleccion_eter_actualizada
	)

	zona_drop.carta_soltada.connect(
		_on_carta_soltada
	)

	btn_fin_turno.pressed.connect(
		_on_fin_turno_presionado
	)

	_actualizar_interfaz_acciones()
