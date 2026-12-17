extends Node2D

const GESTOR_RESULTADOS = preload(
	"res://Scripts/managers/game_manager.gd")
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

# Impedir nuevas operaciones durante el cierre del combate.
var cerrando_combate: bool = false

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
	ether_manager.iniciar_combate(_obtener_perfil_eter())

	# Crear enemigo.
	enemy = crear_enemigo_combate()

	if enemy == null:
		push_error("Batalla: no se pudo iniciar el combate.")
		return

	var enemigos: Array[Enemy] = [enemy]

	# Configurar mazo.
	deck_manager.iniciar_mazo(
		GameManager.player_data.deck)

	# Configurar los sistemas que participan en el combate.
	_configurar_sistemas_comunes()

	# Conectar los eventos del ciclo de combate.
	_conectar_eventos_combate()

	# Iniciar combate.
	combat_manager.iniciar_combate(
		player,
		enemigos)

	mano_ui.actualizar_disponibilidad_todas()


func _obtener_perfil_eter() -> EtherProfileData:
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

	return perfil_eter


func _configurar_sistemas_comunes() -> void:
	# Conectar DropZone.
	zona_drop.carta_soltada.connect(
		_on_carta_soltada)

	# Conectar selección de éteres.
	ether_ui.seleccion_actualizada.connect(
		_on_seleccion_eter_actualizada)

	# Configurar contadores de mazos.
	ui_mazos.configurar(deck_manager)

	# Configurar animador de cartas.
	mano_ui.animador_cartas = animador_cartas
	deck_manager.presentar_robo = _presentar_robo
	deck_manager.presentar_reciclaje = _presentar_reciclaje

	deck_manager.estado_robo_actualizado.connect(
		_on_estado_robo_actualizado)

	deck_manager.cartas_robadas.connect(
		mano_ui.registrar_cartas_robadas)

	deck_manager.mano_actualizada.connect(
		mano_ui.mostrar_mano)

	# Configurar resolver y validador.
	card_effect_resolver.configurar(deck_manager)
	card_effect_resolver.contexto.configurar_mano(mano_ui)
	card_effect_resolver.contexto.animador_cartas = animador_cartas

	card_play_validator = CardPlayValidator.new(
		deck_manager,
		ether_manager,
		combat_manager,
		player,
		card_effect_resolver,
		_motivo_bloqueo_local)

	mano_ui.card_play_validator = card_play_validator

	btn_fin_turno.configurar(
		deck_manager,
		ether_manager,
		combat_manager,
		card_play_validator)

	# Actualización visual por cambios de éteres.
	ether_manager.eteres_actualizados.connect(
		mano_ui.actualizar_disponibilidad_todas)

	# Botón finalizar turno.
	btn_fin_turno.pressed.connect(
		_on_fin_turno_presionado)


func _conectar_eventos_combate() -> void:
	# Eventos del turno del jugador.
	combat_manager.turno_jugador_iniciado.connect(
		ether_manager.iniciar_turno)

	combat_manager.turno_jugador_iniciado.connect(
		deck_manager.iniciar_turno)

	combat_manager.turno_jugador_iniciado.connect(
		_actualizar_interfaz_acciones)

	# Eventos del turno enemigo.
	combat_manager.turno_enemigo_iniciado.connect(
		ether_manager.finalizar_turno)

	combat_manager.turno_enemigo_iniciado.connect(
		mano_ui.actualizar_disponibilidad_todas)

	combat_manager.turno_enemigo_iniciado.connect(
		_cancelar_pago_pendiente)

	combat_manager.turno_enemigo_iniciado.connect(
		func(): btn_fin_turno.establecer_habilitado(false)
	)

	# Eventos del combate.
	combat_manager.combate_terminado.connect(
		_on_combate_terminado)

	combat_manager.enemigo_actuo.connect(
		func(enemigo):
			enemigo.reproducir_animacion(
				enemigo.obtener_nombre_animacion_intencion()
			)
	)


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

	$CanvasLayer/AnclaEnemigo.add_child(nuevo_enemigo)
	nuevo_enemigo.position = Vector2.ZERO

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

	if not card_play_validator.acciones_disponibles():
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

func _solicitar_pago_eter(
	carta: CardData,
	objetivo: CombatEntity,
	card_ui: CardUI) -> void:

	# Obtener los éteres disponibles para el coste genérico,
	# excluyendo los reservados para costes específicos.
	var disponibles: Array[int] = (
		ether_manager.obtener_indices_genericos_disponibles(
			carta.costo_eter)
	)

	var cantidad_generica: int = carta.costo_eter.generico

	if disponibles.size() < cantidad_generica:
		aviso_combate.mostrar("Éteres insuficientes")
		return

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
			carta.costo_eter)
	)

	ether_ui.iniciar_seleccion(
		cantidad_generica,
		reservados
	)

	_actualizar_interfaz_acciones()


func _on_seleccion_eter_actualizada(indices: Array[int]) -> void:
	if jugada_en_curso:
		return

	if carta_pendiente == null:
		return

	if not ether_ui.seleccion_completa():
		return
	
	if not is_instance_valid(objetivo_pendiente):
		_cancelar_pago_pendiente()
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

	_actualizar_interfaz_acciones()


# ============================================================
# VALIDACIÓN Y EJECUCIÓN DE CARTAS
# ============================================================

# Consultar las operaciones coordinadas por esta escena.
# Consultar las operaciones coordinadas por esta escena.
func _motivo_bloqueo_local(
	permitir_pago_pendiente: bool) -> String:

	if cerrando_combate:
		return "El combate está finalizando"

	if jugada_en_curso:
		return "Espera a que termine la jugada actual"

	if finalizando_turno:
		return "El turno está finalizando"

	if carta_pendiente != null and not permitir_pago_pendiente:
		return "Termina o cancela el pago actual"

	return ""


func intentar_jugar_carta(
	carta: CardData,
	objetivo: CombatEntity,
	card_ui: CardUI) -> void:

	# Validar la copia exacta de la carta.
	if not _carta_ui_valida(card_ui, carta):
		return

	# Comprobar disponibilidad, recursos y requisitos.
	if not card_play_validator.puede_jugar(carta):
		aviso_combate.mostrar(
			card_play_validator.motivo_no_jugable
		)
		return

	if not card_play_validator.objetivo_valido(carta, objetivo):
		return

	# Solicitar selección de éteres genéricos.
	if carta.costo_eter.generico > 0:
		_solicitar_pago_eter(carta, objetivo, card_ui)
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

	# Validar la copia exacta de la carta y su objetivo.
	if not _carta_ui_valida(card_ui, carta):
		_cancelar_pago_pendiente()
		return

	if not card_play_validator.objetivo_valido(carta, objetivo):
		_cancelar_pago_pendiente()
		return

	# Validar nuevamente los requisitos y el coste,
	# permitiendo confirmar el pago pendiente.
	if not card_play_validator.puede_jugar(carta, true):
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

	# Sincronizar la interfaz antes de resolver los efectos.	
	_actualizar_interfaz_acciones()

	# Ejecutar todos los efectos antes de liberar la jugada.
	var ejecucion_completada: bool = (
		await card_effect_resolver.ejecutar_carta(
			carta,
			player,
			objetivo)
	)

	jugada_en_curso = false

	# No continuar si el combate o la escena están cerrándose.
	if (
		cerrando_combate
		or not is_inside_tree()
		or is_queued_for_deletion()
		or deck_manager.robo_cancelado
	):
		return

	# Verificar el resultado después de completar o cancelar
	# la secuencia de efectos.
	if combat_manager.verificar_fin_combate():
		return

	if not combat_manager.es_turno_jugador():
		return

	if not ejecucion_completada:
		aviso_combate.mostrar(
			"No se pudo completar el efecto de la carta"
		)

	# Restablecer las acciones disponibles.
	_actualizar_interfaz_acciones()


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

# Cancelar todas las operaciones pendientes del combate.
func _cerrar_operaciones_combate(
	saliendo_escena: bool = false) -> void:

	# Evitar ejecutar el cierre más de una vez.
	if cerrando_combate:
		return

	cerrando_combate = true

	# Impedir nuevos robos antes de liberar cualquier espera.
	if is_instance_valid(deck_manager):
		deck_manager.cancelar_robo()

	if not saliendo_escena:
		btn_fin_turno.establecer_habilitado(false)
		_cancelar_pago_pendiente()

	# Cancelar los efectos y liberar selecciones pendientes.
	if is_instance_valid(card_effect_resolver):
		card_effect_resolver.cancelar_ejecucion()

	# Cerrar la mano mientras la interfaz siga activa.
	if not saliendo_escena and is_instance_valid(mano_ui):
		mano_ui.cerrar_mano()

	# Liberar las esperas de animaciones.
	if is_instance_valid(animador_cartas):
		animador_cartas.finalizar_animaciones_robo()
		animador_cartas.cancelar_animaciones_descarte()
		animador_cartas.cancelar_animaciones_reciclaje()



func _on_combate_terminado(victoria: bool) -> void:
	if cerrando_combate:
		return

	_cerrar_operaciones_combate()

	# Resolver las consecuencias del combate sobre la partida.
	var resultado := GameManager.resolver_resultado_combate(
		victoria,
		player.max_hp)

	if resultado == GameManager.ResultadoEncuentro.ERROR:
		return

	# Mostrar la interfaz de resultados.
	var pantalla_resultado = SceneManager.add_overlay(
		SceneManager.SceneID.RESULTADO_COMBATE,
		$CanvasLayer)

	if pantalla_resultado == null:
		return

	_configurar_pantalla_resultado(
		pantalla_resultado,
		resultado,
		GameManager)


func _configurar_pantalla_resultado(
	pantalla_resultado,
	resultado: GameManager.ResultadoEncuentro,
	gestor: GESTOR_RESULTADOS) -> void:

	pantalla_resultado.configurar(resultado)

	pantalla_resultado.accion_solicitada.connect(
		_on_resultado_confirmado.bind(
			resultado,
			pantalla_resultado,
			gestor))

	if resultado == GameManager.ResultadoEncuentro.VICTORIA:
		pantalla_resultado.cambio_solicitado.connect(
			_on_cambio_recompensa.bind(
				pantalla_resultado,
				gestor))

		pantalla_resultado.mostrar_recompensas(
			gestor.obtener_opciones_recompensa(),
			gestor.puede_cambiar_recompensa())


# ============================================================
# CAMBIO DE RECOMPENSAS
# ============================================================

func _on_cambio_recompensa(
	pantalla_resultado,
	gestor: GESTOR_RESULTADOS) -> void:

	if not is_instance_valid(pantalla_resultado):
		return

	# Solicitar el cambio al responsable de las recompensas.
	if gestor.cambiar_recompensa():
		pantalla_resultado.mostrar_recompensas(
			gestor.obtener_opciones_recompensa(),
			gestor.puede_cambiar_recompensa())
	else:
		# Conservar las cartas y la selección actuales.
		pantalla_resultado.actualizar_disponibilidad_cambio(
			gestor.puede_cambiar_recompensa())


# ============================================================
# CONFIRMACIÓN DEL RESULTADO
# ============================================================

func _on_resultado_confirmado(
	carta: CardData,
	resultado: GameManager.ResultadoEncuentro,
	pantalla_resultado,
	gestor: GESTOR_RESULTADOS) -> void:

	if not is_instance_valid(pantalla_resultado):
		return

	var confirmado: bool

	# Si la victoria ya fue aplicada, reintentar
	# únicamente el guardado.
	if (
		resultado == GameManager.ResultadoEncuentro.VICTORIA
		and gestor.hay_guardado_victoria_pendiente()
	):
		confirmado = gestor.reintentar_guardado_victoria()

	else:
		# Confirmar la carta elegida o la omisión.
		confirmado = gestor.confirmar_resultado_encuentro(
			resultado,
			carta)

	# No abandonar el combate si la confirmación falla.
	if not confirmado:
		if (
			resultado == GameManager.ResultadoEncuentro.VICTORIA
			and gestor.hay_recompensa_pendiente()
			and not gestor.hay_guardado_victoria_pendiente()
		):
			# La decisión todavía no fue aplicada.
			# Permitir elegir nuevamente.
			pantalla_resultado.mostrar_recompensas(
				gestor.obtener_opciones_recompensa(),
				gestor.puede_cambiar_recompensa(),
				true)
		else:
			# La decisión ya fue aplicada.
			# Solo permitir reintentar el guardado.
			pantalla_resultado.mostrar_error_confirmacion()

		return

	_transicionar_resultado(resultado)


func _transicionar_resultado(
	resultado: GameManager.ResultadoEncuentro) -> void:

	# Coordinar la transición correspondiente.
	match resultado:
		GameManager.ResultadoEncuentro.VICTORIA:
			SceneManager.change_scene(
				SceneManager.SceneID.ZONA_EIRENE)

		GameManager.ResultadoEncuentro.DERROTA, \
		GameManager.ResultadoEncuentro.FIN_DEMO:
			SceneManager.change_scene(
				SceneManager.SceneID.MENU_PRINCIPAL)



func _exit_tree() -> void:
	_cerrar_operaciones_combate(true)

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
	if cerrando_combate: 
		return
		
	if is_instance_valid(mano_ui):
		mano_ui.bloquear_robo(robando)

	_actualizar_estado_boton_fin_turno()


func _actualizar_estado_boton_fin_turno() -> void:
	if card_play_validator == null:
		btn_fin_turno.establecer_habilitado(false)
		return

	btn_fin_turno.establecer_habilitado(
		card_play_validator.acciones_disponibles())


func _actualizar_interfaz_acciones() -> void:
	if cerrando_combate:
		return
	
	_actualizar_estado_boton_fin_turno()

	if is_instance_valid(mano_ui):
		mano_ui.actualizar_disponibilidad_todas()


# ============================================================
# FINALIZACIÓN DEL TURNO
# ============================================================

func _on_fin_turno_presionado() -> void:
	if not card_play_validator.acciones_disponibles():
		return

	# Bloquear nuevas acciones.
	finalizando_turno = true
	_actualizar_interfaz_acciones()

	mano_ui.finalizar_animaciones_robo()

	_descartar_mano_completa()

	# Esperar todos los descartes activos.
	if is_instance_valid(animador_cartas):
		await animador_cartas.esperar_descartes()

		# Liberar el estado de finalización.
	finalizando_turno = false

	# Comprobar que el combate siga activo.
	if (
		cerrando_combate
		or not is_inside_tree()
		or is_queued_for_deletion()
	):
		return

	if combat_manager.verificar_fin_combate():
		return

	if not combat_manager.es_turno_jugador():
		return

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
