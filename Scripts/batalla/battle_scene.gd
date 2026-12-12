extends Node2D

# ============================================================
# REFERENCIAS A NODOS
# ============================================================

@onready var combat_manager: CombatManager = $CombatManager
@onready var deck_manager: DeckManager = $DeckManager

@onready var btn_fin_turno: BotonFinTurno = $CanvasLayer/BtnFinTurno
@onready var player: Player = $CanvasLayer/player
@onready var mano_ui: Control = $CanvasLayer/Mano
@onready var zona_drop = $CanvasLayer/DropZone

@onready var ether_manager: EtherManager = $EtherManager
@onready var ether_ui: EtherUI = $CanvasLayer/EtherUI

@onready var aviso_combate: AvisoCombate = $CanvasLayer/AvisoCombate

@onready var card_effect_resolver: CardEffectResolver = $CardEffectResolver

@onready var ui_mazos: UIMazos = $CanvasLayer/UIMazos

@onready var animador_cartas: AnimadorCartas = $CanvasLayer/AnimadorCartas

# ============================================================
# VARIABLES
# ============================================================

var card_play_validator: CardPlayValidator

var enemy: Enemy

var arrastrando_carta: bool = false
var finalizando_turno: bool = false

# Bloquear nuevas acciones durante la confirmación y resolución.
var jugada_en_curso: bool = false

# Carta pendiente de pago con éteres genéricos.
var carta_pendiente: CardData = null
var carta_ui_pendiente: CardUI = null
var objetivo_pendiente: CombatEntity = null

# ============================================================
# INICIALIZACIÓN
# ============================================================

func _ready() -> void:
	if not GameManager.tiene_mazo_valido():
		btn_fin_turno.disabled = true
		push_error("Batalla: no existe un mazo persistente válido.")
		return
		
	MusicManager.play_battle()

	# Cargar perfil de éter del Caelius.
	var perfil_eter: EtherProfileData

	match player.tipo_caelius:
		GameManager.TipoCaelius.IRA:
			perfil_eter = load(
				"res://Data/characters/ether_profiles/ether_ira.tres"
			)

		GameManager.TipoCaelius.PENA:
			perfil_eter = load(
				"res://Data/characters/ether_profiles/ether_pena.tres"
			)

		GameManager.TipoCaelius.EGO:
			perfil_eter = load(
				"res://Data/characters/ether_profiles/ether_ego.tres"
			)

	ether_manager.iniciar_combate(perfil_eter)

	# Crear enemigo.
	enemy = crear_enemigo_combate()

	if enemy == null:
		push_error("Batalla: no se pudo iniciar el combate.")
		return

	var enemigos: Array[Enemy] = [enemy]

	# Conectar DropZone.
	zona_drop.carta_soltada.connect(_on_carta_soltada)

	# Conectar selección de éteres.
	ether_ui.seleccion_actualizada.connect(
		_on_seleccion_eter_actualizada)

	# Configurar mazo.
	deck_manager.iniciar_mazo(
		GameManager.player_data.deck)

	ui_mazos.configurar(deck_manager)

	# Configurar animador de cartas.
	mano_ui.animador_cartas = animador_cartas
	deck_manager.presentar_robo = _presentar_robo
	deck_manager.presentar_reciclaje = _presentar_reciclaje

	deck_manager.estado_robo_actualizado.connect(
		_on_estado_robo_actualizado)

	deck_manager.cartas_robadas.connect(
		mano_ui.registrar_cartas_robadas
	)

	deck_manager.mano_actualizada.connect(
		mano_ui.mostrar_mano
	)

	# Configurar resolver y validador.
	card_effect_resolver.configurar(deck_manager)
	card_effect_resolver.contexto.configurar_mano(mano_ui)
	card_effect_resolver.contexto.animador_cartas = animador_cartas

	card_play_validator = CardPlayValidator.new(
		deck_manager,
		ether_manager,
		combat_manager,
		player,
		card_effect_resolver)

	mano_ui.card_play_validator = card_play_validator
	btn_fin_turno.configurar(
	deck_manager,
	ether_manager,
	combat_manager,
	card_play_validator)

	card_effect_resolver.carta_finalizada.connect(
		_on_carta_finalizada
	)

	# Actualización visual por cambios de éteres.
	ether_manager.eteres_actualizados.connect(
		mano_ui.actualizar_disponibilidad_todas
	)

	# Eventos del turno del jugador.
	combat_manager.turno_jugador_iniciado.connect(
		ether_manager.iniciar_turno
	)

	combat_manager.turno_jugador_iniciado.connect(
		deck_manager.iniciar_turno
	)

	combat_manager.turno_jugador_iniciado.connect(
		mano_ui.actualizar_disponibilidad_todas
	)

	combat_manager.turno_jugador_iniciado.connect(
		func(): _actualizar_estado_boton_fin_turno()
	)

	# Eventos del turno enemigo.
	combat_manager.turno_enemigo_iniciado.connect(
		ether_manager.finalizar_turno
	)

	combat_manager.turno_enemigo_iniciado.connect(
		mano_ui.actualizar_disponibilidad_todas
	)

	combat_manager.turno_enemigo_iniciado.connect(
		_cancelar_pago_pendiente
	)

	combat_manager.turno_enemigo_iniciado.connect(
		func(): btn_fin_turno.establecer_habilitado(false)
	)

	# Eventos del combate.
	combat_manager.combate_terminado.connect(
		_on_combate_terminado
	)

	combat_manager.enemigo_actuo.connect(
		func(enemigo):
			enemigo.reproducir_animacion(
				enemigo.obtener_nombre_animacion_intencion()
			)
	)

	combat_manager.accion_enemigo_realizada.connect(
		_on_accion_enemigo_realizada
	)

	# Botón finalizar turno.
	btn_fin_turno.pressed.connect(
		_on_fin_turno_presionado
	)

	# Iniciar combate.
	combat_manager.iniciar_combate(
		player,
		enemigos
	)

	mano_ui.actualizar_disponibilidad_todas()


# ============================================================
# CREACIÓN DEL ENEMIGO
# ============================================================

func crear_enemigo_combate() -> Enemy:
	var datos: EnemyData = GameManager.enemy_data_encuentro

	if datos == null:
		push_error("Batalla: no hay un encuentro preparado en GameManager.")
		return null

	if datos.escena_combate == null:
		push_error(
			"Batalla: %s no tiene escena de combate." % datos.nombre
		)
		return null

	var nuevo_enemigo := datos.escena_combate.instantiate() as Enemy

	if nuevo_enemigo == null:
		push_error("Batalla: la escena no contiene un Enemy válido.")
		return null

	nuevo_enemigo.configurar(datos)

	$CanvasLayer.add_child(nuevo_enemigo)
	nuevo_enemigo.position = Vector2(965, 100)

	return nuevo_enemigo


# ============================================================
# PROCESAMIENTO DEL ARRASTRE
# ============================================================

func _process(_delta: float) -> void:
	var drag_data = get_viewport().gui_get_drag_data()

	if drag_data is CardUI and is_instance_valid(drag_data):
		if not arrastrando_carta:
			arrastrando_carta = true
			_actualizar_gris_por_carta(drag_data.carta)
	else:
		if arrastrando_carta:
			arrastrando_carta = false
			_resetear_gris()


# ============================================================
# INDICADOR VISUAL DE OBJETIVOS
# ============================================================

func _actualizar_gris_por_carta(carta: CardData) -> void:
	match carta.tipo_objetivo:
		CardData.TipoObjetivo.PROPIO:
			_set_gris(enemy, true)
			_set_gris(player, false)

		CardData.TipoObjetivo.ENEMIGO_FIJO, \
		CardData.TipoObjetivo.ENEMIGO_CUALQUIERA:
			_set_gris(player, true)
			_set_gris(enemy, false)

		CardData.TipoObjetivo.LIBRE:
			_set_gris(player, false)
			_set_gris(enemy, false)


func _resetear_gris() -> void:
	if is_instance_valid(player):
		_set_gris(player, false)

	if is_instance_valid(enemy):
		_set_gris(enemy, false)


func _set_gris(entidad: CombatEntity, activar: bool) -> void:
	if not is_instance_valid(entidad):
		return

	entidad.modulate = (
		Color(0.5, 0.5, 0.5, 1.0)
		if activar
		else entidad.color_base
	)


# ============================================================
# SOLTAR CARTAS
# ============================================================

func _on_carta_soltada(
	card_ui: CardUI,
	posicion_global: Vector2) -> void:

	if jugada_en_curso:
		return
	
	if finalizando_turno:
		return

	if deck_manager.robando:
		return

	if card_effect_resolver.ejecutando:
		return

	if carta_pendiente != null:
		return

	if not is_instance_valid(card_ui):
		return

	var carta: CardData = card_ui.carta

	if not _carta_ui_valida(card_ui, carta):
		return

	var objetivo := _resolver_objetivo(
		carta,
		posicion_global
	)

	if objetivo == null:
		return

	# Guardar la posición antes de ejecutar la carta.
	card_ui.set_meta("posicion_soltada", posicion_global)

	intentar_jugar_carta(carta, objetivo, card_ui)

	# Mantener visible la carta durante el pago genérico.
	if carta_ui_pendiente == card_ui:
		zona_drop.mostrar_carta_pendiente(
			carta,
			posicion_global
		)

# ============================================================
# RESOLUCIÓN DE OBJETIVOS
# ============================================================

func _resolver_objetivo(
	carta: CardData,
	posicion_global: Vector2) -> CombatEntity:

	match carta.tipo_objetivo:
		CardData.TipoObjetivo.PROPIO:
			return player

		CardData.TipoObjetivo.ENEMIGO_FIJO:
			return enemy

		CardData.TipoObjetivo.ENEMIGO_CUALQUIERA:
			return _entidad_mas_cercana(
				posicion_global,
				[enemy]
			)

		CardData.TipoObjetivo.LIBRE:
			return _entidad_mas_cercana(
				posicion_global,
				[player, enemy]
			)

	return null

# Comprobar que el objetivo siga siendo válido antes del pago.
func _objetivo_valido(
	carta: CardData,
	objetivo: CombatEntity) -> bool:

	if carta == null or not is_instance_valid(objetivo):
		return false

	if objetivo.is_queued_for_deletion() or objetivo.hp <= 0:
		return false

	match carta.tipo_objetivo:
		CardData.TipoObjetivo.PROPIO:
			return objetivo == player

		CardData.TipoObjetivo.ENEMIGO_FIJO, \
		CardData.TipoObjetivo.ENEMIGO_CUALQUIERA:
			return objetivo == enemy

		CardData.TipoObjetivo.LIBRE:
			return objetivo == player or objetivo == enemy

	return false


func _entidad_mas_cercana(
	posicion_global: Vector2,
	candidatos: Array) -> CombatEntity:

	var mejor: CombatEntity = null
	var mejor_dist: float = INF

	for candidato in candidatos:
		if not is_instance_valid(candidato):
			continue

		var distancia: float = candidato.global_position.distance_to(
			posicion_global
		)

		if distancia < mejor_dist:
			mejor_dist = distancia
			mejor = candidato

	return mejor


# ============================================================
# PAGO DE ÉTERES GENÉRICOS
# ============================================================

func solicitar_pago_eter(
	carta: CardData,
	objetivo: CombatEntity,
	card_ui: CardUI) -> void:

	if jugada_en_curso or deck_manager.robo_cancelado:
		return
		
	if not combat_manager.es_turno_jugador():
		return

	if carta_pendiente != null:
		return

	if not _carta_ui_valida(card_ui, carta):
		return

	if carta.costo_eter == null:
		return

	if not ether_manager.puede_pagar(carta.costo_eter):
		aviso_combate.mostrar(
			"Éteres insuficientes"
		)
		return

	# Obtener los éteres disponibles para el coste genérico,
	# excluyendo los reservados para costes específicos.
	var disponibles: Array[int] = (
		ether_manager.obtener_indices_genericos_disponibles(
			carta.costo_eter)
	)

	var cantidad_generica: int = carta.costo_eter.generico

	# Si hay exactamente los éteres necesarios,
	# confirmar la jugada automáticamente.
	if disponibles.size() == cantidad_generica:
		_confirmar_jugada(carta, objetivo, card_ui, disponibles)
		return

	# Si hay más éteres disponibles, permitir elegir.
	carta_pendiente = carta
	carta_ui_pendiente = card_ui
	objetivo_pendiente = objetivo

	btn_fin_turno.establecer_habilitado(false)

	var reservados: Array[int] = (
		ether_manager.obtener_indices_especificos(
			carta.costo_eter
		)
	)

	ether_ui.iniciar_seleccion(
		cantidad_generica,
		reservados
	)

	mano_ui.actualizar_disponibilidad_todas()


func _on_seleccion_eter_actualizada(indices: Array[int]) -> void:
	if jugada_en_curso:
		return

	if carta_pendiente == null:
		return

	if not ether_ui.seleccion_completa():
		return

	_confirmar_jugada(
		carta_pendiente,
		objetivo_pendiente,
		carta_ui_pendiente,
		indices)


func _cancelar_pago_pendiente() -> void:
	carta_pendiente = null
	carta_ui_pendiente = null
	objetivo_pendiente = null

	zona_drop.ocultar_carta_pendiente()
	ether_ui.cancelar_seleccion()

	if card_play_validator != null:
		mano_ui.actualizar_disponibilidad_todas()

	_actualizar_estado_boton_fin_turno()
# ============================================================
# VALIDACIÓN Y EJECUCIÓN DE CARTAS
# ============================================================

func intentar_jugar_carta(
	carta: CardData,
	objetivo: CombatEntity,
	card_ui: CardUI) -> void:

	if (
		jugada_en_curso
		or deck_manager.robo_cancelado
		or deck_manager.robando
		or finalizando_turno
	):
		return

	if not _carta_ui_valida(card_ui, carta):
		return

	if not card_play_validator.puede_jugar(
		carta,
		carta_pendiente != null):
		aviso_combate.mostrar(
			card_play_validator.motivo_no_jugable
		)
		return

	if carta.costo_eter == null:
		push_error(
			"La carta no tiene costo_eter: " + carta.nombre
		)
		return

	# Solicitar selección de éteres genéricos.
	if carta.costo_eter.generico > 0:
		solicitar_pago_eter(carta, objetivo, card_ui)
		return

	# Confirmar la jugada con coste específico.
	_confirmar_jugada(carta, objetivo, card_ui, [])


func _confirmar_jugada(
	carta: CardData,
	objetivo: CombatEntity,
	card_ui: CardUI,
	indices_genericos: Array[int]) -> void:

	# Impedir confirmaciones simultáneas.
	if jugada_en_curso:
		return

	# Si existe un pago pendiente, debe corresponder a esta jugada.
	if carta_pendiente != null:
		if (
			carta_pendiente != carta
			or carta_ui_pendiente != card_ui
			or objetivo_pendiente != objetivo
		):
			return

	# Validar el estado del combate.
	if (
		finalizando_turno
		or deck_manager.robando
		or deck_manager.robo_cancelado
		or card_effect_resolver.ejecutando
		or not combat_manager.es_turno_jugador()
	):
		_cancelar_pago_pendiente()
		return

	# Validar la copia exacta de la carta y su objetivo.
	if not _carta_ui_valida(card_ui, carta):
		_cancelar_pago_pendiente()
		return

	if not _objetivo_valido(carta, objetivo):
		_cancelar_pago_pendiente()
		return

	# Comprobar que el resolver esté preparado.
	if card_effect_resolver.contexto == null:
		push_error("Batalla: resolver de cartas sin contexto.")
		_cancelar_pago_pendiente()
		return

	# Validar nuevamente los requisitos y el coste.
	if not card_play_validator.puede_jugar(carta):
		aviso_combate.mostrar(
			card_play_validator.motivo_no_jugable
		)
		_cancelar_pago_pendiente()
		return

	var indice: int = mano_ui.obtener_indice_carta(card_ui)

	# Capturar la información visual antes de retirar la carta.
	var centro_original: Vector2 = (
		card_ui.get_global_transform()
		* (card_ui.size / 2.0)
	)

	var origen_descarte: Vector2 = card_ui.get_meta(
		"posicion_soltada", centro_original)

	var tamano_carta: Vector2 = card_ui.size

	# Bloquear nuevas jugadas.
	jugada_en_curso = true

	# Conservar los éteres por si falla la retirada de la carta.
	var eteres_anteriores: Array[int] = (
		ether_manager.eteres.duplicate()
	)

	# Pagar sin notificar todavía a la interfaz.
	if not ether_manager.pagar_carta(
		carta.costo_eter,
		indices_genericos,
		false
	):
		jugada_en_curso = false
		aviso_combate.mostrar(
			"No se pudo pagar: " + carta.nombre
		)
		_cancelar_pago_pendiente()
		return

	# Retirar la copia exacta sin notificar todavía.
	if not deck_manager.jugar_carta(indice, carta, false):
		ether_manager.restaurar_eteres_sin_notificar(
			eteres_anteriores
		)

		jugada_en_curso = false

		push_error("Batalla: no se pudo retirar la carta jugada.")
		_cancelar_pago_pendiente()
		return

	# La jugada ya está confirmada.
	btn_fin_turno.establecer_habilitado(false)

	# Cerrar la selección de éteres si existía.
	if carta_pendiente != null:
		_cancelar_pago_pendiente()

	# Notificar cuando ambos recursos hayan sido modificados.
	deck_manager.mano_actualizada.emit(deck_manager.mano)
	ether_manager.eteres_actualizados.emit()

	# Animar el descarte desde donde se soltó la carta.
	if is_instance_valid(animador_cartas):
		animador_cartas.animar_descarte(
			carta,
			origen_descarte,
			tamano_carta
		)

	# Reproducir animación del personaje.
	if not carta.animacion.is_empty():
		player.reproducir_animacion(carta.animacion)

	# Actualizar disponibilidad cuando comience el resolver.
	mano_ui.call_deferred("actualizar_disponibilidad_todas")

	# Ejecutar todos los efectos antes de liberar la jugada.
	await card_effect_resolver.ejecutar_carta(
		carta,
		player,
		objetivo
	)

	jugada_en_curso = false

	# Comprobar que la escena siga activa.
	if not is_inside_tree() or is_queued_for_deletion():
		return

	# Comprobar el resultado si la ejecución fue cancelada.
	if card_effect_resolver.contexto.cancelado:
		if combat_manager.verificar_fin_combate():
			return

	if deck_manager.robo_cancelado:
		return

	if not combat_manager.es_turno_jugador():
		return

	# Restablecer las acciones disponibles.
	_actualizar_estado_boton_fin_turno()
	mano_ui.actualizar_disponibilidad_todas()


func _on_carta_finalizada(_carta: CardData) -> void:
	if combat_manager.verificar_fin_combate():
		return

	# Esperar al final del ciclo actual por si el resolver aún está finalizando.
	call_deferred("_actualizar_estado_boton_fin_turno")
	mano_ui.actualizar_disponibilidad_todas()


func _carta_ui_valida(
	card_ui: CardUI,
	carta: CardData) -> bool:

	if not is_instance_valid(card_ui):
		return false

	if card_ui.is_queued_for_deletion():
		return false

	if card_ui.get_parent() != mano_ui:
		return false

	if carta == null or card_ui.carta != carta:
		return false

	var indice: int = mano_ui.obtener_indice_carta(card_ui)

	return deck_manager.es_carta_en_indice(
		indice,
		carta
	)
# ============================================================
# EVENTOS DEL COMBATE
# ============================================================

func _on_accion_enemigo_realizada(
	_enemigo: Enemy,
	_descripcion: String) -> void:
	pass


func _on_combate_terminado(victoria: bool) -> void:
	deck_manager.cancelar_robo()

	btn_fin_turno.establecer_habilitado(false)
	_cancelar_pago_pendiente()

	card_effect_resolver.cancelar_ejecucion()

	mano_ui.cerrar_mano()

	if is_instance_valid(animador_cartas):
		animador_cartas.cancelar_animaciones_descarte()
		animador_cartas.cancelar_animaciones_reciclaje()

	# Resolver las consecuencias del combate sobre la partida.
	var resultado := GameManager.resolver_resultado_combate(
		victoria,
		player.max_hp
	)

	if resultado == GameManager.ResultadoEncuentro.ERROR:
		return

	# Mostrar la interfaz de resultados.
	var pantalla_resultado = SceneManager.add_overlay(
		SceneManager.SceneID.RESULTADO_COMBATE,
		$CanvasLayer
	)

	if pantalla_resultado == null:
		return

	pantalla_resultado.configurar(resultado)

	pantalla_resultado.accion_solicitada.connect(
		_on_resultado_confirmado.bind(resultado),
		CONNECT_ONE_SHOT
	)


func _on_resultado_confirmado(
	resultado: GameManager.ResultadoEncuentro) -> void:

	# Resolver las consecuencias pendientes del encuentro.
	GameManager.confirmar_resultado_encuentro(resultado)

	# Coordinar la transición correspondiente.
	match resultado:
		GameManager.ResultadoEncuentro.VICTORIA:
			SceneManager.change_scene(
				SceneManager.SceneID.ZONA_EIRENE
			)

		GameManager.ResultadoEncuentro.DERROTA, \
		GameManager.ResultadoEncuentro.FIN_DEMO:
			SceneManager.change_scene(
				SceneManager.SceneID.MENU_PRINCIPAL
			)


func _exit_tree() -> void:
	if is_instance_valid(deck_manager):
		deck_manager.cancelar_robo()

	if is_instance_valid(animador_cartas):
		animador_cartas.cancelar_animaciones_reciclaje()

	if card_effect_resolver != null:
		card_effect_resolver.cancelar_ejecucion()

# ============================================================
# COORDINACIÓN DE ROBO Y RECICLAJE
# ============================================================

func _presentar_robo() -> void:
	if not is_instance_valid(mano_ui):
		return

	await mano_ui.esperar_presentacion_robo()


func _presentar_reciclaje(cantidad: int) -> void:
	if deck_manager.robo_cancelado:
		return

	if is_instance_valid(animador_cartas):
		animador_cartas.animar_reciclaje(cantidad)
		await animador_cartas.esperar_reciclaje()

	if deck_manager.robo_cancelado or not is_inside_tree():
		return

	ui_mazos.actualizar_contadores()

	if is_instance_valid(animador_cartas):
		var pausa: float = animador_cartas.pausa_reciclaje_robo

		if pausa > 0.0:
			await get_tree().create_timer(pausa).timeout


func _on_estado_robo_actualizado(robando: bool) -> void:
	if is_instance_valid(mano_ui):
		mano_ui.bloquear_robo(robando)

	_actualizar_estado_boton_fin_turno()

	if not robando and not deck_manager.robo_cancelado:
		mano_ui.actualizar_disponibilidad_todas()


func _actualizar_estado_boton_fin_turno() -> void:
	var bloquear: bool = (
		deck_manager.robando
		or deck_manager.robo_cancelado
		or finalizando_turno
		or jugada_en_curso
		or carta_pendiente != null
		or card_effect_resolver.ejecutando
		or not combat_manager.es_turno_jugador()
	)

	btn_fin_turno.establecer_habilitado(not bloquear)
# ============================================================
# FINALIZACIÓN DEL TURNO
# ============================================================

func _on_fin_turno_presionado() -> void:
	if finalizando_turno  or jugada_en_curso:
		return

	if deck_manager.robando or deck_manager.robo_cancelado:
		return

	if not combat_manager.es_turno_jugador():
		return

	if card_effect_resolver.ejecutando:
		return

	if carta_pendiente != null:
		return

	# Bloquear nuevas acciones.
	finalizando_turno = true
	btn_fin_turno.establecer_habilitado(false)

	# Finalizar animaciones de robo pendientes.
	mano_ui.finalizar_animaciones_robo()

	# Animar y descartar las cartas restantes.
	_descartar_mano_completa()

	# Esperar todos los descartes activos.
	if is_instance_valid(animador_cartas):
		await animador_cartas.esperar_descartes()

	# Comprobar que la batalla siga activa.
	if not is_inside_tree():
		return

	finalizando_turno = false

	if combat_manager.verificar_fin_combate():
		return

	if not combat_manager.es_turno_jugador():
		return

	# Iniciar el turno enemigo.
	combat_manager.finalizar_turno_jugador()



func _descartar_mano_completa() -> void:
	var cartas_visuales: Array[CardUI] = (
		mano_ui.obtener_cartas_visuales())

	# Crear las animaciones de descarte.
	if is_instance_valid(animador_cartas):
		for card_ui in cartas_visuales:
			if not is_instance_valid(card_ui):
				continue

			if card_ui.carta == null:
				continue

			var centro_global: Vector2 = (
				card_ui.get_global_transform()
				* (card_ui.size / 2.0))

			animador_cartas.animar_descarte(
				card_ui.carta,
				centro_global,
				card_ui.size,
				card_ui.rotation_degrees,
				card_ui.scale
			)

	# Vaciar la mano lógica y actualizar la interfaz.
	deck_manager.descartar_mano()
	

# ============================================================
# DEBUG
# ============================================================

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode == KEY_ESCAPE:
				if carta_pendiente != null:
					_cancelar_pago_pendiente()
					get_viewport().set_input_as_handled()
					return

	if not OS.is_debug_build():
		return

	if event.is_action_pressed(
		"debug_victoria"
	) and not event.is_echo():
		get_viewport().set_input_as_handled()
		print("DEBUG: victoria forzada")
		_forzar_victoria_debug()

	elif event.is_action_pressed(
		"debug_derrota"
	) and not event.is_echo():
		get_viewport().set_input_as_handled()
		print("DEBUG: derrota forzada")
		_forzar_derrota_debug()


func _forzar_victoria_debug() -> void:
	if combat_manager.estado == CombatManager.Estado.VICTORIA \
	or combat_manager.estado == CombatManager.Estado.DERROTA:
		return

	if not is_instance_valid(enemy):
		push_warning("DEBUG: no hay enemigo válido.")
		return

	enemy.hp = 0
	enemy.actualizar_barra_vida()

	combat_manager.verificar_fin_combate()


func _forzar_derrota_debug() -> void:
	if combat_manager.estado == CombatManager.Estado.VICTORIA \
	or combat_manager.estado == CombatManager.Estado.DERROTA:
		return

	if not is_instance_valid(player):
		push_warning("DEBUG: no hay jugador válido.")
		return

	player.hp = 0
	player.actualizar_barra_vida()

	combat_manager.verificar_fin_combate()
