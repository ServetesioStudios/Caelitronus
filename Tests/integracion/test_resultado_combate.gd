
extends GdUnitTestSuite

const RESULTADO_SCENE = preload(
	"res://Scenes/ui/resultado_combate.tscn")

const GESTOR_PRUEBA = preload(
	"res://Tests/auxiliares/game_manager_de_prueba.gd")

const CONTROLADOR_PRUEBA = preload(
	"res://Tests/auxiliares/controlador_resultado_de_prueba.gd")

const LAZARO = preload(
	"res://Data/enemigos/monaguillo_lazaro.tres")

var gestor: GESTOR_PRUEBA
var controlador: CONTROLADOR_PRUEBA
var pantalla
var panel: PanelRecompensas


# ============================================================
# CONFIGURACIÓN
# ============================================================

func before_test() -> void:
	gestor = auto_free(GESTOR_PRUEBA.new())

	var error := DirAccess.make_dir_recursive_absolute(
		gestor.directorio_prueba)

	assert_int(error).is_equal(OK)

	# No añadir el controlador al árbol.
	# Solo probaremos la coordinación del resultado.
	controlador = auto_free(CONTROLADOR_PRUEBA.new())

	pantalla = auto_free(RESULTADO_SCENE.instantiate())
	add_child(pantalla)

	panel = pantalla.panel_recompensas


func after_test() -> void:
	if not is_instance_valid(gestor):
		return

	# Eliminar exclusivamente los archivos de esta prueba.
	var rutas: Array[String] = [
		gestor.directorio_prueba.path_join("save.tres"),
		gestor.directorio_prueba.path_join("expedicion.tres")
	]

	for ruta in rutas:
		if FileAccess.file_exists(ruta):
			assert_int(
				DirAccess.remove_absolute(ruta)
			).is_equal(OK)

	if DirAccess.dir_exists_absolute(gestor.directorio_prueba):
		assert_int(
			DirAccess.remove_absolute(
				gestor.directorio_prueba)
		).is_equal(OK)


# ============================================================
# FUNCIONES AUXILIARES
# ============================================================

func _preparar_victoria() -> bool:
	var iniciada := gestor.iniciar_nueva_partida(
		GameManager.TipoCaelius.IRA)

	assert_bool(iniciada).is_true()

	if not iniciada:
		return false

	gestor.estado_expedicion.guardar_enemigos(
		"zona_prueba",
		[
			{
				"id": "lazaro_01",
				"enemy_data": LAZARO,
				"posicion": Vector2(100, 200),
				"derrotado": false
			}
		])

	gestor.preparar_encuentro(
		LAZARO,
		"zona_prueba",
		"lazaro_01",
		Vector2(50, 100),
		GameManager.TipoEncuentro.NORMAL)

	assert_bool(gestor.guardar_expedicion()).is_true()

	gestor.player_data.hp_actual = 10

	var resultado := gestor.resolver_resultado_combate(
		true, 50)

	assert_int(resultado).is_equal(
		GameManager.ResultadoEncuentro.VICTORIA)

	if resultado != GameManager.ResultadoEncuentro.VICTORIA:
		return false

	controlador._configurar_pantalla_resultado(
		pantalla,
		resultado,
		gestor)

	assert_bool(panel.visible).is_true()
	assert_bool(pantalla.btn_accion.visible).is_false()
	assert_array(panel.opciones).has_size(3)

	return panel.opciones.size() == 3


# ============================================================
# CONFIRMACIÓN DE RECOMPENSAS
# ============================================================

func test_confirmar_recompensa_y_regresar_al_mapa() -> void:
	if not _preparar_victoria():
		return

	var cantidad_original := gestor.player_data.deck.size()
	var carta := panel.opciones[0].carta
	var copias_originales := gestor.player_data.deck.count(carta)

	assert_int(gestor.player_data.hp_actual).is_equal(10)
	assert_array(controlador.transiciones).is_empty()

	panel.opciones[0].btn_seleccion.pressed.emit()

	# Seleccionar no modifica todavía el mazo.
	assert_int(
		gestor.player_data.deck.size()
	).is_equal(cantidad_original)

	panel.btn_confirmar.pressed.emit()

	assert_int(
		gestor.player_data.deck.size()
	).is_equal(cantidad_original + 1)

	assert_int(
		gestor.player_data.deck.count(carta)
	).is_equal(copias_originales + 1)

	assert_int(gestor.player_data.hp_actual).is_equal(50)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(1)

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_false()

	assert_array(controlador.transiciones).is_equal([
		GameManager.ResultadoEncuentro.VICTORIA
	])

	# La recompensa no puede confirmarse otra vez.
	panel.btn_confirmar.pressed.emit()

	assert_array(controlador.transiciones).has_size(1)


func test_reintentar_confirmacion() -> void:
	if not _preparar_victoria():
		return

	var carta := panel.opciones[0].carta
	var cantidad_original := gestor.player_data.deck.size()
	var copias_originales := gestor.player_data.deck.count(carta)

	gestor.fallar_guardado_expedicion = true

	panel.opciones[0].btn_seleccion.pressed.emit()
	panel.btn_confirmar.pressed.emit()

	assert_bool(
		gestor.hay_guardado_victoria_pendiente()
	).is_true()

	assert_array(controlador.transiciones).is_empty()

	assert_bool(panel.visible).is_false()
	assert_bool(panel.btn_confirmar.disabled).is_true()
	assert_bool(panel.btn_omitir.disabled).is_true()
	assert_bool(panel.btn_cambiar.disabled).is_true()

	assert_bool(pantalla.btn_accion.visible).is_true()
	assert_bool(pantalla.btn_accion.disabled).is_false()

	assert_str(
		pantalla.label_accion.text
	).is_equal("Reintentar")

	assert_int(
		gestor.player_data.deck.size()
	).is_equal(cantidad_original + 1)

	# Intentar guardar nuevamente mientras continúa el fallo.
	pantalla.btn_accion.pressed.emit()

	assert_array(controlador.transiciones).is_empty()

	assert_int(
		gestor.player_data.deck.count(carta)
	).is_equal(copias_originales + 1)

	# Resolver el fallo y reintentar el guardado.
	gestor.fallar_guardado_expedicion = false

	pantalla.btn_accion.pressed.emit()

	assert_bool(
		gestor.hay_guardado_victoria_pendiente()
	).is_false()

	assert_int(
		gestor.player_data.deck.size()
	).is_equal(cantidad_original + 1)

	assert_array(controlador.transiciones).is_equal([
		GameManager.ResultadoEncuentro.VICTORIA
	])

	# Comprobar que la victoria persistió.
	assert_bool(gestor.cargar_partida()).is_true()

	assert_int(
		gestor.player_data.deck.size()
	).is_equal(cantidad_original + 1)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(1)


# ============================================================
# CAMBIO Y OMISIÓN
# ============================================================

func test_cambiar_recompensas_y_omitir() -> void:
	if not _preparar_victoria():
		return

	var anteriores := gestor.obtener_opciones_recompensa()
	var cantidad_original := gestor.player_data.deck.size()

	panel.opciones[0].btn_seleccion.pressed.emit()

	panel.btn_cambiar.pressed.emit()
	panel.aviso_cambio.confirmed.emit()

	var nuevas := gestor.obtener_opciones_recompensa()

	assert_array(nuevas).has_size(3)
	assert_array(panel.opciones).has_size(3)

	for carta in nuevas:
		assert_bool(anteriores.has(carta)).is_false()

	for opcion in panel.opciones:
		assert_bool(nuevas.has(opcion.carta)).is_true()

	assert_bool(panel.carta_seleccionada == null).is_true()
	assert_bool(panel.btn_confirmar.disabled).is_true()
	assert_bool(panel.btn_cambiar.disabled).is_true()

	assert_bool(
		gestor.puede_cambiar_recompensa()
	).is_false()

	# Omitir las nuevas opciones.
	panel.btn_omitir.pressed.emit()

	assert_array(controlador.transiciones).is_equal([
		GameManager.ResultadoEncuentro.VICTORIA
	])

	assert_bool(gestor.cargar_partida()).is_true()

	assert_int(
		gestor.player_data.deck.size()
	).is_equal(cantidad_original)

	assert_bool(
		gestor.estado_expedicion.puede_cambiar_recompensa(
			"zona_prueba")
	).is_false()


func test_cambio_rechazado_conserva_seleccion() -> void:
	if not _preparar_victoria():
		return

	var anteriores := gestor.obtener_opciones_recompensa()
	var seleccionada := panel.opciones[0].carta

	panel.opciones[0].btn_seleccion.pressed.emit()

	# Simular que el cambio deja de estar disponible
	# antes de que se confirme el aviso.
	assert_bool(
		gestor.estado_expedicion.registrar_cambio_recompensa(
			"zona_prueba")
	).is_true()

	panel.btn_cambiar.pressed.emit()
	panel.aviso_cambio.confirmed.emit()

	assert_array(
		gestor.obtener_opciones_recompensa()
	).is_equal(anteriores)

	assert_object(
		panel.carta_seleccionada
	).is_same(seleccionada)

	assert_bool(
		panel.opciones[0].borde_seleccion.visible
	).is_true()

	assert_bool(panel.btn_cambiar.disabled).is_true()
	assert_bool(panel.btn_confirmar.disabled).is_false()

	assert_array(controlador.transiciones).is_empty()


# ============================================================
# VALIDACIÓN Y OTROS RESULTADOS
# ============================================================

func test_rechazar_confirmacion_invalida() -> void:
	if not _preparar_victoria():
		return

	var cantidad_original := gestor.player_data.deck.size()

	# Simular una solicitud con una carta no ofrecida.
	pantalla.accion_solicitada.emit(CardData.new())

	assert_array(controlador.transiciones).is_empty()

	assert_int(
		gestor.player_data.deck.size()
	).is_equal(cantidad_original)

	assert_bool(
		gestor.hay_guardado_victoria_pendiente()
	).is_false()

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_true()

	# Debe permitir confirmar una carta válida.
	assert_bool(panel.visible).is_true()
	assert_bool(pantalla.btn_accion.visible).is_false()
	assert_bool(panel.btn_confirmar.disabled).is_true()
	assert_bool(panel.btn_omitir.disabled).is_false()

	panel.opciones[0].btn_seleccion.pressed.emit()
	panel.btn_confirmar.pressed.emit()

	assert_array(controlador.transiciones).is_equal([
		GameManager.ResultadoEncuentro.VICTORIA
	])


func test_derrota_y_fin_demo_sin_recompensas() -> void:
	pantalla.configurar(
		GameManager.ResultadoEncuentro.DERROTA)

	assert_bool(panel.visible).is_false()
	assert_bool(pantalla.btn_accion.visible).is_true()

	assert_str(
		pantalla.label_mensaje.text
	).is_equal("GAME OVER")

	pantalla.configurar(
		GameManager.ResultadoEncuentro.FIN_DEMO)

	assert_bool(panel.visible).is_false()
	assert_bool(pantalla.btn_accion.visible).is_true()

	assert_str(
		pantalla.label_mensaje.text
	).is_equal("Continuará...")

	assert_str(
		pantalla.label_accion.text
	).is_equal("Volver al menú")
