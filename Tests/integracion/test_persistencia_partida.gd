
extends GdUnitTestSuite

const GESTOR_PRUEBA = preload(
	"res://Tests/auxiliares/game_manager_de_prueba.gd"
)

const LAZARO = preload(
	"res://Data/enemigos/monaguillo_lazaro.tres"
)

const PADRE_ESPINA = preload(
	"res://Data/enemigos/boss_padre_espina.tres"
)

var gestor: GESTOR_PRUEBA


# ============================================================
# CONFIGURACIÓN
# ============================================================

func before_test() -> void:
	gestor = auto_free(GESTOR_PRUEBA.new())

	var error := DirAccess.make_dir_recursive_absolute(
		gestor.directorio_prueba
	)

	assert_int(error).is_equal(OK)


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
				gestor.directorio_prueba
			)
		).is_equal(OK)


# ============================================================
# FUNCIONES AUXILIARES
# ============================================================

func _iniciar_partida_completa(
	tipo: GameManager.TipoCaelius = GameManager.TipoCaelius.IRA) -> void:

	assert_bool(
		gestor.iniciar_nueva_partida(tipo)
	).is_true()

	assert_bool(
		gestor.guardar_expedicion()
	).is_true()

	assert_bool(
		gestor.hay_partida_guardada_valida()
	).is_true()


func _obtener_rutas_mazo(
	mazo: Array[CardData]) -> Array[String]:

	var rutas: Array[String] = []

	for carta in mazo:
		rutas.append(carta.resource_path)

	return rutas


func _registrar_enemigo() -> void:
	gestor.estado_expedicion.guardar_enemigos(
		"zona_prueba",
		[
			{
				"id": "lazaro_01",
				"enemy_data": LAZARO,
				"posicion": Vector2(100, 200),
				"derrotado": false
			}
		]
	)

	gestor.preparar_encuentro(
		LAZARO,
		"zona_prueba",
		"lazaro_01",
		Vector2(50, 100),
		GameManager.TipoEncuentro.NORMAL
	)


func _verificar_composicion_mazo(
	tipo: GameManager.TipoCaelius,
	composicion: Dictionary) -> void:

	var mazo := gestor.crear_mazo_inicial(tipo)
	var rutas_actuales := _obtener_rutas_mazo(mazo)

	var rutas_esperadas: Array[String] = []

	for ruta in composicion:
		var cantidad: int = composicion[ruta]

		for i in range(cantidad):
			rutas_esperadas.append(
				"res://Data/cartas/%s.tres" % ruta
			)

	# Comparar la composición sin depender del orden.
	rutas_actuales.sort()
	rutas_esperadas.sort()

	assert_array(rutas_actuales).is_equal(rutas_esperadas)


func test_composicion_mazo_inicial_ira() -> void:
	_verificar_composicion_mazo(
		GameManager.TipoCaelius.IRA,
		{
			"basicas/golpe_basico": 2,
			"basicas/golpe_fuerte": 2,
			"basicas/escudo_basico": 1,
			"normales/rojo/golpe_rojo_masDanoPocaVida": 2,
			"normales/rojo/golpe_rojo_consumeVida": 1,
			"normales/verde/defensa_verde_masEscudoSiNoTomaDano": 1,
			"normales/violeta/cura_violeta_MasCuraConPocaVida": 1,
			"normales/rosa/robo_rosa": 1,
			"normales/mixta/daño_cura_rojo_violeta": 1
		}
	)


func test_composicion_mazo_inicial_pena() -> void:
	_verificar_composicion_mazo(
		GameManager.TipoCaelius.PENA,
		{
			"basicas/golpe_basico": 2,
			"basicas/golpe_fuerte": 1,
			"basicas/escudo_basico": 1,
			"normales/rojo/golpe_rojo_masDanoPocaVida": 1,
			"normales/verde/defensa_verde_masEscudoSiNoTomaDano": 1,
			"normales/violeta/cura_violeta_MasCuraConPocaVida": 3,
			"normales/rosa/robo_rosa": 1,
			"normales/mixta/daño_cura_rojo_violeta": 2
		}
	)


func test_composicion_mazo_inicial_ego() -> void:
	_verificar_composicion_mazo(
		GameManager.TipoCaelius.EGO,
		{
			"basicas/golpe_basico": 2,
			"basicas/golpe_fuerte": 1,
			"basicas/escudo_basico": 2,
			"basicas/escudo_fuerte": 1,
			"normales/rojo/golpe_rojo_masDanoPocaVida": 1,
			"normales/verde/defensa_verde_masEscudoSiNoTomaDano": 2,
			"normales/verde/defensa_verde_fuerte": 1,
			"normales/violeta/cura_violeta_MasCuraConPocaVida": 1,
			"normales/rosa/robo_rosa": 1
		}
	)


# ============================================================
# AISLAMIENTO
# ============================================================

func test_rutas_de_guardado_aisladas() -> void:
	assert_str(
		gestor._ruta_guardado_jugador()
	).is_equal(
		gestor.directorio_prueba.path_join("save.tres")
	)

	assert_str(
		gestor._ruta_guardado_expedicion()
	).is_equal(
		gestor.directorio_prueba.path_join("expedicion.tres")
	)

	assert_bool(
		gestor.directorio_prueba.begins_with(
			"user://tests_persistencia/"
		)
	).is_true()

	assert_bool(
		gestor._ruta_guardado_jugador() == "user://save.tres"
	).is_false()

	assert_bool(
		gestor._ruta_guardado_expedicion() ==
			"user://expedicion.tres"
	).is_false()

	assert_bool(gestor.hay_partida_guardada()).is_false()
	assert_bool(gestor.hay_expedicion_guardada()).is_false()


# ============================================================
# NUEVA PARTIDA
# ============================================================

func test_iniciar_partida_con_los_tres_caelius() -> void:
	var tipos := [
		GameManager.TipoCaelius.IRA,
		GameManager.TipoCaelius.PENA,
		GameManager.TipoCaelius.EGO
	]

	var identificadores: Array[String] = []

	for tipo in tipos:
		assert_bool(
			gestor.iniciar_nueva_partida(tipo)
		).is_true()

		assert_int(
			gestor.player_data.tipo_caelius
		).is_equal(tipo)

		assert_int(gestor.player_data.nivel).is_equal(1)
		assert_int(gestor.player_data.gold).is_equal(0)
		assert_int(gestor.player_data.hp_actual).is_equal(-1)

		assert_array(
			gestor.player_data.deck
		).has_size(12)

		assert_bool(
			gestor.tiene_mazo_valido()
		).is_true()

		assert_str(
			gestor.player_data.run_id
		).is_not_empty()

		assert_bool(
			identificadores.has(gestor.player_data.run_id)
		).is_false()

		identificadores.append(
			gestor.player_data.run_id
		)

		assert_object(
			gestor.get_stats_for(tipo)
		).is_not_null()


func test_nueva_run_no_reutiliza_datos_anteriores() -> void:
	_iniciar_partida_completa()

	var id_anterior: String = gestor.player_data.run_id

	gestor.player_data.gold = 100
	gestor.player_data.nivel = 5

	gestor.player_data.deck.pop_back()

	gestor.estado_expedicion.marcar_jefe_derrotado(
		"zona_prueba",
		"jefe_01"
	)

	assert_bool(
		gestor.iniciar_nueva_partida(
			GameManager.TipoCaelius.PENA
		)
	).is_true()

	assert_bool(
		gestor.player_data.run_id == id_anterior
	).is_false()

	assert_int(gestor.player_data.gold).is_equal(0)
	assert_int(gestor.player_data.nivel).is_equal(1)

	assert_array(
		gestor.player_data.deck
	).has_size(12)

	assert_bool(
		gestor.estado_expedicion.jefe_derrotado(
			"zona_prueba", "jefe_01"
		)
	).is_false()

	# La expedición anterior no corresponde a la nueva run.
	assert_bool(
		gestor.hay_partida_guardada_valida()
	).is_false()

	# Guardar la nueva expedición completa el guardado.
	assert_bool(gestor.guardar_expedicion()).is_true()

	assert_bool(
		gestor.hay_partida_guardada_valida()
	).is_true()


# ============================================================
# GUARDADO Y CARGA
# ============================================================

func test_guardar_y_recuperar_datos_del_jugador() -> void:
	_iniciar_partida_completa(
		GameManager.TipoCaelius.PENA
	)

	gestor.player_data.nivel = 4
	gestor.player_data.gold = 75
	gestor.player_data.hp_actual = 23

	# Simular una modificación futura del mazo persistente.
	gestor.player_data.deck.pop_back()

	var id_original: String = gestor.player_data.run_id

	var mazo_original := _obtener_rutas_mazo(
		gestor.player_data.deck
	)

	assert_bool(gestor.guardar_partida()).is_true()

	# Eliminar los datos de memoria, no los archivos.
	gestor.player_data = null
	gestor.estado_expedicion = EstadoExpedicion.new()

	assert_bool(gestor.cargar_partida()).is_true()

	assert_str(
		gestor.player_data.run_id
	).is_equal(id_original)

	assert_int(
		gestor.player_data.tipo_caelius
	).is_equal(GameManager.TipoCaelius.PENA)

	assert_int(gestor.player_data.nivel).is_equal(4)
	assert_int(gestor.player_data.gold).is_equal(75)
	assert_int(gestor.player_data.hp_actual).is_equal(23)

	assert_array(
		_obtener_rutas_mazo(gestor.player_data.deck)
	).is_equal(mazo_original)

	assert_array(
		gestor.player_data.deck
	).has_size(11)


func test_mazo_de_combate_no_modifica_mazo_persistente() -> void:
	_iniciar_partida_completa()

	var mazo_original := _obtener_rutas_mazo(
		gestor.player_data.deck
	)

	var deck_manager: DeckManager = auto_free(
		DeckManager.new()
	)

	deck_manager.iniciar_mazo(
		gestor.player_data.deck
	)

	await deck_manager.robar_cartas(5)

	assert_array(deck_manager.mano).has_size(5)

	var carta: CardData = deck_manager.mano[0]

	assert_bool(
		deck_manager.jugar_carta(0, carta)
	).is_true()

	deck_manager.descartar_mano()

	assert_array(
		deck_manager.mazo_descarte
	).has_size(5)

	assert_array(
		_obtener_rutas_mazo(gestor.player_data.deck)
	).is_equal(mazo_original)

	assert_array(
		gestor.player_data.deck
	).has_size(12)


# ============================================================
# VALIDACIÓN DE GUARDADOS
# ============================================================

func test_rechazar_partida_sin_expedicion() -> void:
	assert_bool(
		gestor.iniciar_nueva_partida(
			GameManager.TipoCaelius.IRA
		)
	).is_true()

	assert_bool(gestor.hay_partida_guardada()).is_true()
	assert_bool(gestor.hay_expedicion_guardada()).is_false()

	assert_bool(
		gestor.hay_partida_guardada_valida()
	).is_false()

	var resultados: Array[bool] = []

	var ejecutar := func():
		resultados.append(gestor.cargar_partida())

	await assert_error(ejecutar).is_push_error(
		"No existe una expedición guardada."
	)

	assert_array(resultados).is_equal([false])


func test_rechazar_archivos_de_runs_diferentes() -> void:
	_iniciar_partida_completa()

	var expedicion := ExpedicionSaveData.new()
	expedicion.run_id = "otra_run"

	assert_int(
		ResourceSaver.save(
			expedicion,
			gestor._ruta_guardado_expedicion()
		)
	).is_equal(OK)

	assert_bool(
		gestor.hay_partida_guardada_valida()
	).is_false()

	var jugador_anterior: PlayerData = gestor.player_data
	var resultados: Array[bool] = []

	var ejecutar := func():
		resultados.append(gestor.cargar_partida())

	await assert_error(ejecutar).is_push_error(
		"Los archivos de guardado pertenecen a runs diferentes."
	)

	assert_array(resultados).is_equal([false])

	# Una carga inválida no sustituye la partida activa.
	assert_object(
		gestor.player_data
	).is_same(jugador_anterior)


func test_rechazar_mazo_guardado_vacio() -> void:
	_iniciar_partida_completa()

	var datos_invalidos := PlayerData.new()
	datos_invalidos.run_id = gestor.player_data.run_id

	# Escribir intencionadamente un archivo inválido.
	assert_int(
		ResourceSaver.save(
			datos_invalidos,
			gestor._ruta_guardado_jugador()
		)
	).is_equal(OK)

	assert_bool(
		gestor.hay_partida_guardada_valida()
	).is_false()

	var resultados: Array[bool] = []

	var ejecutar := func():
		resultados.append(gestor.cargar_partida())

	await assert_error(ejecutar).is_push_error(
		"GameManager: el mazo guardado no es válido."
	)

	assert_array(resultados).is_equal([false])


func test_guardado_invalido_no_sobrescribe_archivo_valido() -> void:
	_iniciar_partida_completa()

	var ruta: String = gestor._ruta_guardado_jugador()

	var hash_original := FileAccess.get_sha256(ruta)

	var mazo_original: Array[CardData] = (
		gestor.player_data.deck.duplicate()
	)

	gestor.player_data.deck.clear()

	var resultados: Array[bool] = []

	var ejecutar := func():
		resultados.append(gestor.guardar_partida())

	await assert_error(ejecutar).is_push_error(
		"GameManager: no se puede guardar un mazo inválido."
	)

	assert_array(resultados).is_equal([false])

	assert_str(
		FileAccess.get_sha256(ruta)
	).is_equal(hash_original)

	# Comprobar también una referencia nula dentro del mazo.
	gestor.player_data.deck.assign(mazo_original)
	gestor.player_data.deck.append(null)

	resultados.clear()

	await assert_error(ejecutar).is_push_error(
		"GameManager: no se puede guardar un mazo inválido."
	)

	assert_array(resultados).is_equal([false])

	assert_str(
		FileAccess.get_sha256(ruta)
	).is_equal(hash_original)

	assert_bool(
		gestor.hay_partida_guardada_valida()
	).is_true()


func test_rechazar_version_invalida_de_expedicion() -> void:
	_iniciar_partida_completa()

	var expedicion := ExpedicionSaveData.new()

	expedicion.run_id = gestor.player_data.run_id
	expedicion.version = 999

	assert_int(
		ResourceSaver.save(
			expedicion,
			gestor._ruta_guardado_expedicion()
		)
	).is_equal(OK)

	assert_bool(
		gestor.hay_partida_guardada_valida()
	).is_false()

	var resultados: Array[bool] = []

	var ejecutar := func():
		resultados.append(gestor.cargar_partida())

	await assert_error(ejecutar).is_push_error(
		"Versión de guardado de expedición no compatible."
	)

	assert_array(resultados).is_equal([false])


# ============================================================
# RESULTADOS DEL COMBATE
# ============================================================


func test_victoria_conserva_progreso_y_restaura_vida() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	gestor.player_data.hp_actual = 10

	var mazo_original := _obtener_rutas_mazo(
		gestor.player_data.deck)

	var id_original: String = gestor.player_data.run_id

	# Guardar el estado anterior a la victoria.
	assert_bool(gestor.guardar_partida()).is_true()
	assert_bool(gestor.guardar_expedicion()).is_true()

	var ruta_jugador := gestor._ruta_guardado_jugador()
	var ruta_expedicion := gestor._ruta_guardado_expedicion()

	var hash_jugador := FileAccess.get_sha256(ruta_jugador)
	var hash_expedicion := FileAccess.get_sha256(ruta_expedicion)

	var resultado := gestor.resolver_resultado_combate(
		true, 50)

	assert_int(resultado).is_equal(
		GameManager.ResultadoEncuentro.VICTORIA)

	# La victoria debe permanecer pendiente.
	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_true()

	assert_int(gestor.player_data.hp_actual).is_equal(10)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(0)

	# Los archivos todavía no deben modificarse.
	assert_str(
		FileAccess.get_sha256(ruta_jugador)
	).is_equal(hash_jugador)

	assert_str(
		FileAccess.get_sha256(ruta_expedicion)
	).is_equal(hash_expedicion)

	# Confirmar la victoria sin elegir una recompensa.
	assert_bool(
		gestor.confirmar_resultado_encuentro(resultado)
	).is_true()

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_false()

	assert_int(gestor.player_data.hp_actual).is_equal(50)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(1)

	assert_bool(
		gestor.hay_partida_guardada_valida()
	).is_true()

	# La victoria normal conserva el encuentro hasta
	# que el jugador regrese al mapa.
	assert_str(
		gestor.enemigo_id_encuentro
	).is_equal("lazaro_01")

	assert_vector(
		gestor.posicion_jugador_encuentro
	).is_equal(Vector2(50, 100))

	# Recuperar el progreso desde los archivos.
	gestor.player_data = null
	gestor.estado_expedicion = EstadoExpedicion.new()

	assert_bool(gestor.cargar_partida()).is_true()

	assert_int(gestor.player_data.hp_actual).is_equal(50)

	assert_str(
		gestor.player_data.run_id
	).is_equal(id_original)

	assert_array(
		_obtener_rutas_mazo(gestor.player_data.deck)
	).is_equal(mazo_original)

	var enemigos := gestor.estado_expedicion.obtener_enemigos(
		"zona_prueba")

	assert_array(enemigos).has_size(1)

	assert_bool(
		enemigos[0]["derrotado"]
	).is_true()

	assert_str(
		enemigos[0]["enemy_data"].resource_path
	).is_equal(LAZARO.resource_path)

	assert_vector(
		enemigos[0]["posicion"]
	).is_equal(Vector2(100, 200))


func test_derrota_elimina_partida() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	var resultado := gestor.resolver_resultado_combate(
		false, 50
	)

	assert_int(resultado).is_equal(
		GameManager.ResultadoEncuentro.DERROTA
	)

	assert_bool(gestor.hay_partida_guardada()).is_false()
	assert_bool(gestor.hay_expedicion_guardada()).is_false()

	assert_object(gestor.player_data).is_null()
	assert_object(gestor.enemy_data_encuentro).is_null()

	assert_str(gestor.zona_id_encuentro).is_empty()
	assert_str(gestor.enemigo_id_encuentro).is_empty()

	assert_bool(
		gestor.estado_expedicion.zona_generada(
			"zona_prueba"
		)
	).is_false()

	gestor.confirmar_resultado_encuentro(resultado)

	assert_bool(
		gestor.hay_partida_guardada_valida()
	).is_false()


func test_victoria_jefe_elimina_partida_al_confirmar() -> void:
	_iniciar_partida_completa()

	gestor.preparar_encuentro(
		PADRE_ESPINA,
		"zona_prueba",
		"padre_espina",
		Vector2.ZERO,
		GameManager.TipoEncuentro.JEFE
	)

	var resultado := gestor.resolver_resultado_combate(
		true, 50
	)

	assert_int(resultado).is_equal(
		GameManager.ResultadoEncuentro.FIN_DEMO
	)

	assert_bool(
		gestor.estado_expedicion.jefe_derrotado(
			"zona_prueba",
			"padre_espina"
		)
	).is_true()

	# La partida existe hasta confirmar el resultado.
	assert_bool(gestor.hay_partida_guardada()).is_true()
	assert_bool(gestor.hay_expedicion_guardada()).is_true()

	assert_bool(
		gestor.hay_partida_guardada_valida()
	).is_true()

	gestor.confirmar_resultado_encuentro(resultado)

	assert_bool(gestor.hay_partida_guardada()).is_false()
	assert_bool(gestor.hay_expedicion_guardada()).is_false()

	assert_object(gestor.player_data).is_null()
	assert_object(gestor.enemy_data_encuentro).is_null()


# ============================================================
# ELIMINACIÓN
# ============================================================

func test_borrar_partida_es_idempotente() -> void:
	_iniciar_partida_completa()

	gestor.borrar_partida()
	gestor.borrar_partida()
	gestor.borrar_partida()

	assert_bool(gestor.hay_partida_guardada()).is_false()
	assert_bool(gestor.hay_expedicion_guardada()).is_false()
	assert_bool(gestor.tiene_mazo_valido()).is_false()

	assert_object(gestor.player_data).is_null()
	assert_object(gestor.estado_expedicion).is_not_null()
	

# ============================================================
# PERSISTENCIA DE CAMBIOS DE RECOMPENSA
# ============================================================

func test_guardar_y_recuperar_cambio_recompensa() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor.estado_expedicion.registrar_cambio_recompensa(
			"zona_prueba")
	).is_true()

	assert_bool(
		gestor.guardar_expedicion()
	).is_true()

	# Eliminar el estado de expedición de memoria.
	gestor.estado_expedicion = EstadoExpedicion.new()

	# Recuperar la partida desde los archivos.
	assert_bool(gestor.cargar_partida()).is_true()

	assert_bool(
		gestor.estado_expedicion.puede_cambiar_recompensa(
			"zona_prueba")
	).is_false()

	# Cargar la partida no permite utilizar otro cambio.
	assert_bool(
		gestor.estado_expedicion.registrar_cambio_recompensa(
			"zona_prueba")
	).is_false()


func test_nueva_partida_restablece_cambios_recompensa() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor.estado_expedicion.registrar_cambio_recompensa(
			"zona_prueba")
	).is_true()

	assert_bool(
		gestor.guardar_expedicion()
	).is_true()

	# Iniciar una nueva run.
	assert_bool(
		gestor.iniciar_nueva_partida(
			GameManager.TipoCaelius.IRA)
	).is_true()

	_registrar_enemigo()

	# La nueva partida recupera su oportunidad de cambio.
	assert_bool(
		gestor.estado_expedicion.puede_cambiar_recompensa(
			"zona_prueba")
	).is_true()



# ============================================================
# RECOMPENSAS PENDIENTES
# ============================================================

func test_generar_recompensa_pendiente_normal() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor.generar_recompensa_pendiente()
	).is_true()

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_true()

	var opciones := gestor.obtener_opciones_recompensa()

	assert_int(opciones.size()).is_equal(3)
	
	if opciones.size() != 3:
		return

	# Las opciones deben ser diferentes.
	assert_bool(opciones[0] != opciones[1]).is_true()
	assert_bool(opciones[0] != opciones[2]).is_true()
	assert_bool(opciones[1] != opciones[2]).is_true()


func test_rechazar_recompensa_sin_encuentro() -> void:
	_iniciar_partida_completa()

	assert_bool(
		gestor.generar_recompensa_pendiente()
	).is_false()

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_false()


func test_rechazar_recompensa_de_jefe() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	gestor.preparar_encuentro(
		PADRE_ESPINA,
		"zona_prueba",
		"jefe_01",
		Vector2.ZERO,
		GameManager.TipoEncuentro.JEFE
	)

	assert_bool(
		gestor.generar_recompensa_pendiente()
	).is_false()

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_false()


func test_no_regenerar_recompensa_pendiente() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor.generar_recompensa_pendiente()
	).is_true()

	var opciones_originales := gestor.obtener_opciones_recompensa()

	assert_bool(
		gestor.generar_recompensa_pendiente()
	).is_false()

	assert_array(
		gestor.obtener_opciones_recompensa()
	).is_equal(opciones_originales)


func test_opciones_recompensa_independientes() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor.generar_recompensa_pendiente()
	).is_true()

	var opciones := gestor.obtener_opciones_recompensa()

	opciones.clear()

	assert_int(
		gestor.obtener_opciones_recompensa().size()
	).is_equal(3)


func test_cambiar_recompensa_pendiente() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor.generar_recompensa_pendiente()
	).is_true()

	var anteriores := gestor.obtener_opciones_recompensa()

	assert_bool(
		gestor.puede_cambiar_recompensa()
	).is_true()

	assert_bool(
		gestor.cambiar_recompensa()
	).is_true()

	var nuevas := gestor.obtener_opciones_recompensa()

	assert_int(nuevas.size()).is_equal(3)

	for carta in nuevas:
		assert_bool(anteriores.has(carta)).is_false()

	assert_bool(
		gestor.estado_expedicion.puede_cambiar_recompensa(
			"zona_prueba")
	).is_false()

	assert_bool(
		gestor.puede_cambiar_recompensa()
	).is_false()

	assert_bool(
		gestor.cambiar_recompensa()
	).is_false()

	# Un cambio rechazado no modifica las opciones.
	assert_array(
		gestor.obtener_opciones_recompensa()
	).is_equal(nuevas)


func test_rechazar_cambio_sin_recompensa_pendiente() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor.puede_cambiar_recompensa()
	).is_false()

	assert_bool(
		gestor.cambiar_recompensa()
	).is_false()

	# No consumir el cambio de la zona.
	assert_bool(
		gestor.estado_expedicion.puede_cambiar_recompensa(
			"zona_prueba")
	).is_true()


func test_limpiar_recompensa_con_encuentro() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor.generar_recompensa_pendiente()
	).is_true()

	gestor.limpiar_encuentro()

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_false()

	assert_int(
		gestor.obtener_opciones_recompensa().size()
	).is_equal(0)


func test_generar_recompensa_no_modifica_mazo() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	var mazo_original := gestor.player_data.deck.duplicate()

	assert_bool(
		gestor.generar_recompensa_pendiente()
	).is_true()

	assert_bool(
		gestor.cambiar_recompensa()
	).is_true()

	assert_array(
		gestor.player_data.deck
	).is_equal(mazo_original)



# ============================================================
# PREPARACIÓN DE LA VICTORIA PENDIENTE
# ============================================================

func test_preparar_victoria_sin_guardar() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	gestor.player_data.hp_actual = 10

	assert_bool(gestor.guardar_partida()).is_true()
	assert_bool(gestor.guardar_expedicion()).is_true()

	var mazo_original := gestor.player_data.deck.duplicate()

	var ruta_jugador := gestor._ruta_guardado_jugador()
	var ruta_expedicion := gestor._ruta_guardado_expedicion()

	var hash_jugador := FileAccess.get_sha256(ruta_jugador)
	var hash_expedicion := FileAccess.get_sha256(ruta_expedicion)

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_true()

	assert_int(
		gestor.obtener_opciones_recompensa().size()
	).is_equal(3)

	assert_int(
		gestor._vida_maxima_victoria
	).is_equal(50)

	# La victoria todavía no modifica el progreso.
	assert_int(gestor.player_data.hp_actual).is_equal(10)

	assert_array(
		gestor.player_data.deck
	).is_equal(mazo_original)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(0)

	# Ninguno de los archivos debe modificarse.
	assert_str(
		FileAccess.get_sha256(ruta_jugador)
	).is_equal(hash_jugador)

	assert_str(
		FileAccess.get_sha256(ruta_expedicion)
	).is_equal(hash_expedicion)


func test_rechazar_recompensa_enemigo_no_registrado() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	gestor.preparar_encuentro(
		LAZARO,
		"zona_prueba",
		"enemigo_inexistente",
		Vector2.ZERO,
		GameManager.TipoEncuentro.NORMAL
	)

	assert_bool(
		gestor.generar_recompensa_pendiente()
	).is_false()

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_false()


func test_rechazar_recompensa_enemigo_derrotado() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor.estado_expedicion.marcar_enemigo_derrotado(
			"zona_prueba",
			"lazaro_01")
	).is_true()

	assert_bool(
		gestor.generar_recompensa_pendiente()
	).is_false()

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_false()


func test_rechazar_victoria_vida_invalida() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor._preparar_victoria_normal(0)
	).is_false()

	assert_bool(
		gestor._preparar_victoria_normal(-10)
	).is_false()

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_false()

	assert_int(
		gestor._vida_maxima_victoria
	).is_equal(0)


func test_preparar_victoria_una_sola_vez() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	var opciones := gestor.obtener_opciones_recompensa()

	assert_bool(
		gestor._preparar_victoria_normal(100)
	).is_false()

	# Una segunda solicitud no modifica los datos.
	assert_int(
		gestor._vida_maxima_victoria
	).is_equal(50)

	assert_array(
		gestor.obtener_opciones_recompensa()
	).is_equal(opciones)


func test_limpiar_vida_victoria_pendiente() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	assert_int(
		gestor._vida_maxima_victoria
	).is_equal(50)

	gestor.limpiar_encuentro()

	assert_int(
		gestor._vida_maxima_victoria
	).is_equal(0)

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_false()


# ============================================================
# APLICACIÓN DE LA VICTORIA PENDIENTE
# ============================================================

func test_aplicar_victoria_con_recompensa() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	gestor.player_data.hp_actual = 10

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	var carta := gestor.obtener_opciones_recompensa()[0]
	var cantidad_original := gestor.player_data.deck.size()
	var copias_originales := gestor.player_data.deck.count(carta)

	assert_bool(
		gestor._aplicar_victoria_pendiente(carta)
	).is_true()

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

	assert_bool(gestor._victoria_aplicada).is_true()


func test_aplicar_victoria_omitiendo_recompensa() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	gestor.player_data.hp_actual = 10

	var mazo_original := gestor.player_data.deck.duplicate()

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	assert_bool(
		gestor._aplicar_victoria_pendiente()
	).is_true()

	assert_array(
		gestor.player_data.deck
	).is_equal(mazo_original)

	assert_int(gestor.player_data.hp_actual).is_equal(50)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(1)

	assert_bool(gestor._victoria_aplicada).is_true()


func test_rechazar_carta_no_ofrecida() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	gestor.player_data.hp_actual = 10

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	var carta_externa := CardData.new()
	var mazo_original := gestor.player_data.deck.duplicate()
	var opciones_originales := gestor.obtener_opciones_recompensa()

	assert_bool(
		gestor._aplicar_victoria_pendiente(carta_externa)
	).is_false()

	assert_array(
		gestor.player_data.deck
	).is_equal(mazo_original)

	assert_array(
		gestor.obtener_opciones_recompensa()
	).is_equal(opciones_originales)

	assert_int(gestor.player_data.hp_actual).is_equal(10)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(0)

	assert_bool(gestor._victoria_aplicada).is_false()


func test_no_aplicar_victoria_dos_veces() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	var carta := gestor.obtener_opciones_recompensa()[0]

	assert_bool(
		gestor._aplicar_victoria_pendiente(carta)
	).is_true()

	var mazo_resultante := gestor.player_data.deck.duplicate()

	assert_bool(
		gestor._aplicar_victoria_pendiente(carta)
	).is_false()

	assert_array(
		gestor.player_data.deck
	).is_equal(mazo_resultante)


func test_rechazar_aplicacion_sin_victoria_pendiente() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor._aplicar_victoria_pendiente()
	).is_false()

	# Generar opciones no es suficiente para aplicar
	# las consecuencias de una victoria.
	assert_bool(
		gestor.generar_recompensa_pendiente()
	).is_true()

	assert_bool(
		gestor._aplicar_victoria_pendiente()
	).is_false()

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(0)

	assert_bool(gestor._victoria_aplicada).is_false()


func test_bloquear_cambio_despues_de_aplicar_victoria() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	assert_bool(
		gestor._aplicar_victoria_pendiente()
	).is_true()

	assert_bool(
		gestor.puede_cambiar_recompensa()
	).is_false()

	assert_bool(
		gestor.cambiar_recompensa()
	).is_false()

	# No consumir la oportunidad de cambio de la zona.
	assert_bool(
		gestor.estado_expedicion.puede_cambiar_recompensa(
			"zona_prueba")
	).is_true()


func test_limpiar_estado_victoria_aplicada() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	assert_bool(
		gestor._aplicar_victoria_pendiente()
	).is_true()

	assert_bool(gestor._victoria_aplicada).is_true()

	gestor.limpiar_encuentro()

	assert_bool(gestor._victoria_aplicada).is_false()

	assert_int(
		gestor._vida_maxima_victoria
	).is_equal(0)

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_false()



# ============================================================
# CONFIRMACIÓN Y GUARDADO DE LA VICTORIA
# ============================================================

func test_confirmar_victoria_guarda_recompensa() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	gestor.player_data.hp_actual = 10

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	# Cambiar las opciones antes de elegir.
	assert_bool(gestor.cambiar_recompensa()).is_true()

	var carta := gestor.obtener_opciones_recompensa()[0]

	var mazo_esperado := _obtener_rutas_mazo(
		gestor.player_data.deck)

	mazo_esperado.append(carta.resource_path)

	assert_bool(
		gestor.confirmar_victoria_pendiente(carta)
	).is_true()

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_false()

	assert_bool(
		gestor.hay_guardado_victoria_pendiente()
	).is_false()

	assert_bool(gestor._victoria_aplicada).is_true()

	# Conservar el encuentro para regresar al mapa.
	assert_str(
		gestor.enemigo_id_encuentro
	).is_equal("lazaro_01")

	# No permitir una segunda confirmación.
	assert_bool(
		gestor.confirmar_victoria_pendiente(carta)
	).is_false()

	assert_bool(
		gestor.reintentar_guardado_victoria()
	).is_false()

	# Recuperar los datos desde los archivos.
	assert_bool(gestor.cargar_partida()).is_true()

	assert_array(
		_obtener_rutas_mazo(gestor.player_data.deck)
	).is_equal(mazo_esperado)

	assert_int(gestor.player_data.hp_actual).is_equal(50)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(1)

	# El cambio de recompensa también debe persistir.
	assert_bool(
		gestor.estado_expedicion.puede_cambiar_recompensa(
			"zona_prueba")
	).is_false()


func test_confirmar_victoria_sin_carta() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	var mazo_original := _obtener_rutas_mazo(
		gestor.player_data.deck)

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	assert_bool(
		gestor.confirmar_victoria_pendiente()
	).is_true()

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_false()

	assert_bool(gestor.cargar_partida()).is_true()

	assert_array(
		_obtener_rutas_mazo(gestor.player_data.deck)
	).is_equal(mazo_original)

	assert_int(gestor.player_data.hp_actual).is_equal(50)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(1)


func test_rechazar_confirmacion_carta_no_ofrecida() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	var carta_externa := CardData.new()

	var intentos_jugador := gestor.intentos_guardado_jugador
	var intentos_expedicion := gestor.intentos_guardado_expedicion

	assert_bool(
		gestor.confirmar_victoria_pendiente(carta_externa)
	).is_false()

	assert_bool(gestor._victoria_aplicada).is_false()

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_true()

	assert_int(
		gestor.intentos_guardado_jugador
	).is_equal(intentos_jugador)

	assert_int(
		gestor.intentos_guardado_expedicion
	).is_equal(intentos_expedicion)


func test_reintentar_fallo_guardado_jugador() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	var carta := gestor.obtener_opciones_recompensa()[0]
	var cantidad_original := gestor.player_data.deck.size()

	var intentos_expedicion := gestor.intentos_guardado_expedicion

	gestor.fallar_guardado_jugador = true

	assert_bool(
		gestor.confirmar_victoria_pendiente(carta)
	).is_false()

	# La victoria se aplicó, pero todavía no se guardó.
	assert_bool(gestor._victoria_aplicada).is_true()

	assert_bool(
		gestor.hay_guardado_victoria_pendiente()
	).is_true()

	assert_int(
		gestor.player_data.deck.size()
	).is_equal(cantidad_original + 1)

	# No intentar guardar la expedición si falla el jugador.
	assert_int(
		gestor.intentos_guardado_expedicion
	).is_equal(intentos_expedicion)

	# Resolver el fallo y reintentar.
	gestor.fallar_guardado_jugador = false

	assert_bool(
		gestor.reintentar_guardado_victoria()
	).is_true()

	assert_bool(
		gestor.hay_guardado_victoria_pendiente()
	).is_false()

	assert_bool(gestor.cargar_partida()).is_true()

	assert_int(
		gestor.player_data.deck.size()
	).is_equal(cantidad_original + 1)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(1)


func test_reintentar_fallo_guardado_expedicion() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	var carta := gestor.obtener_opciones_recompensa()[0]

	var cantidad_original := gestor.player_data.deck.size()
	var copias_originales := gestor.player_data.deck.count(carta)

	gestor.fallar_guardado_expedicion = true

	assert_bool(
		gestor.confirmar_victoria_pendiente(carta)
	).is_false()

	assert_bool(gestor._victoria_aplicada).is_true()

	assert_bool(
		gestor.hay_guardado_victoria_pendiente()
	).is_true()

	# No permitir elegir otra recompensa.
	assert_bool(
		gestor.confirmar_victoria_pendiente()
	).is_false()

	assert_bool(gestor.cambiar_recompensa()).is_false()

	# Un segundo fallo tampoco debe duplicar la carta.
	assert_bool(
		gestor.reintentar_guardado_victoria()
	).is_false()

	assert_int(
		gestor.player_data.deck.count(carta)
	).is_equal(copias_originales + 1)

	# Resolver el fallo y guardar nuevamente.
	gestor.fallar_guardado_expedicion = false

	assert_bool(
		gestor.reintentar_guardado_victoria()
	).is_true()

	assert_bool(
		gestor.hay_guardado_victoria_pendiente()
	).is_false()

	assert_bool(gestor.cargar_partida()).is_true()

	assert_int(
		gestor.player_data.deck.size()
	).is_equal(cantidad_original + 1)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(1)


func test_rechazar_guardado_sin_victoria_pendiente() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	var intentos_jugador := gestor.intentos_guardado_jugador
	var intentos_expedicion := gestor.intentos_guardado_expedicion

	assert_bool(
		gestor.confirmar_victoria_pendiente()
	).is_false()

	assert_bool(
		gestor.reintentar_guardado_victoria()
	).is_false()

	# Preparar una victoria no significa haberla confirmado.
	assert_bool(
		gestor._preparar_victoria_normal(50)
	).is_true()

	assert_bool(
		gestor.reintentar_guardado_victoria()
	).is_false()

	assert_int(
		gestor.intentos_guardado_jugador
	).is_equal(intentos_jugador)

	assert_int(
		gestor.intentos_guardado_expedicion
	).is_equal(intentos_expedicion)



# ============================================================
# INTEGRACIÓN DE LA VICTORIA CON LAS RECOMPENSAS
# ============================================================

func test_resolver_y_confirmar_victoria_con_carta() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	var resultado := gestor.resolver_resultado_combate(
		true, 50)

	assert_int(resultado).is_equal(
		GameManager.ResultadoEncuentro.VICTORIA)

	assert_bool(
		gestor.hay_recompensa_pendiente()
	).is_true()

	var opciones := gestor.obtener_opciones_recompensa()

	assert_array(opciones).has_size(3)

	if opciones.is_empty():
		return

	var carta := opciones[0]

	var mazo_esperado := _obtener_rutas_mazo(
		gestor.player_data.deck)

	mazo_esperado.append(carta.resource_path)

	assert_bool(
		gestor.confirmar_resultado_encuentro(
			resultado, carta)
	).is_true()

	# No confirmar nuevamente el mismo resultado.
	assert_bool(
		gestor.confirmar_resultado_encuentro(
			resultado, carta)
	).is_false()

	assert_bool(gestor.cargar_partida()).is_true()

	assert_array(
		_obtener_rutas_mazo(gestor.player_data.deck)
	).is_equal(mazo_esperado)


func test_resolver_victoria_y_reintentar_guardado() -> void:
	_iniciar_partida_completa()
	_registrar_enemigo()

	var resultado := gestor.resolver_resultado_combate(
		true, 50)

	assert_int(resultado).is_equal(
		GameManager.ResultadoEncuentro.VICTORIA)

	var opciones := gestor.obtener_opciones_recompensa()

	assert_array(opciones).has_size(3)

	if opciones.is_empty():
		return

	var carta := opciones[0]

	var cantidad_original := gestor.player_data.deck.size()

	gestor.fallar_guardado_expedicion = true

	# La confirmación debe comunicar el fallo.
	assert_bool(
		gestor.confirmar_resultado_encuentro(
			resultado, carta)
	).is_false()

	assert_bool(
		gestor.hay_guardado_victoria_pendiente()
	).is_true()

	assert_int(
		gestor.player_data.deck.size()
	).is_equal(cantidad_original + 1)

	# No permitir confirmar una recompensa nuevamente.
	assert_bool(
		gestor.confirmar_resultado_encuentro(resultado)
	).is_false()

	gestor.fallar_guardado_expedicion = false

	# Reintentar exclusivamente el guardado.
	assert_bool(
		gestor.reintentar_guardado_victoria()
	).is_true()

	assert_bool(
		gestor.hay_guardado_victoria_pendiente()
	).is_false()

	assert_vector(
		gestor.posicion_jugador_encuentro
	).is_equal(Vector2(50, 100))

	assert_bool(gestor.cargar_partida()).is_true()

	assert_int(
		gestor.player_data.deck.size()
	).is_equal(cantidad_original + 1)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(1)



# ============================================================
# EVOLUCIÓN DEL MAZO ENTRE COMBATES
# ============================================================

func test_evolucion_mazo_entre_combates() -> void:
	_iniciar_partida_completa()

	# Registrar dos enemigos de la misma zona.
	gestor.estado_expedicion.guardar_enemigos(
		"zona_prueba",
		[
			{
				"id": "lazaro_01",
				"enemy_data": LAZARO,
				"posicion": Vector2(100, 200),
				"derrotado": false
			},
			{
				"id": "lazaro_02",
				"enemy_data": LAZARO,
				"posicion": Vector2(300, 200),
				"derrotado": false
			}
		])

	var mazo_esperado := _obtener_rutas_mazo(
		gestor.player_data.deck)

	var run_id := gestor.player_data.run_id

	var deck_manager: DeckManager = auto_free(
		DeckManager.new())

	assert_array(mazo_esperado).has_size(12)

	# Resolver dos combates consecutivos.
	for enemigo_id in ["lazaro_01", "lazaro_02"]:
		gestor.preparar_encuentro(
			LAZARO,
			"zona_prueba",
			enemigo_id,
			Vector2(50, 100),
			GameManager.TipoEncuentro.NORMAL)

		# Inicializar el combate con el mazo actualizado.
		deck_manager.iniciar_mazo(
			gestor.player_data.deck)

		var rutas_combate := _obtener_rutas_mazo(
			deck_manager.mazo_robo)

		var rutas_esperadas := mazo_esperado.duplicate()

		# Comparar la composición sin depender del barajado.
		rutas_combate.sort()
		rutas_esperadas.sort()

		assert_array(rutas_combate).is_equal(
			rutas_esperadas)

		assert_array(deck_manager.mano).is_empty()
		assert_array(deck_manager.mazo_descarte).is_empty()

		# Resolver la victoria.
		var resultado := gestor.resolver_resultado_combate(
			true, 50)

		assert_int(resultado).is_equal(
			GameManager.ResultadoEncuentro.VICTORIA)

		var opciones := gestor.obtener_opciones_recompensa()

		assert_array(opciones).has_size(3)

		if opciones.is_empty():
			return

		var recompensa := opciones[0]

		mazo_esperado.append(recompensa.resource_path)

		# Incorporar la recompensa al mazo persistente.
		assert_bool(
			gestor.confirmar_resultado_encuentro(
				resultado, recompensa)
		).is_true()

		assert_array(
			_obtener_rutas_mazo(gestor.player_data.deck)
		).is_equal(mazo_esperado)

		# Simular la finalización del regreso al mapa.
		gestor.limpiar_encuentro()

	# Las dos recompensas deben haberse acumulado.
	assert_array(
		gestor.player_data.deck
	).has_size(14)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(2)

	# Recuperar la partida desde los archivos de guardado.
	assert_bool(gestor.cargar_partida()).is_true()

	assert_str(
		gestor.player_data.run_id
	).is_equal(run_id)

	assert_array(
		_obtener_rutas_mazo(gestor.player_data.deck)
	).is_equal(mazo_esperado)

	# Verificar el mazo disponible para el siguiente combate.
	deck_manager.iniciar_mazo(
		gestor.player_data.deck)

	var mazo_final := _obtener_rutas_mazo(
		deck_manager.mazo_robo)

	mazo_final.sort()
	mazo_esperado.sort()

	assert_array(mazo_final).has_size(14)
	assert_array(mazo_final).is_equal(mazo_esperado)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba")
	).is_equal(2)
