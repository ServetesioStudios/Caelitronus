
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
		gestor.player_data.deck
	)

	var id_original: String = gestor.player_data.run_id

	var resultado := gestor.resolver_resultado_combate(
		true, 50
	)

	assert_int(resultado).is_equal(
		GameManager.ResultadoEncuentro.VICTORIA
	)

	assert_int(gestor.player_data.hp_actual).is_equal(50)

	assert_int(
		gestor.estado_expedicion.cantidad_enemigos_derrotados(
			"zona_prueba"
		)
	).is_equal(1)

	assert_bool(
		gestor.hay_partida_guardada_valida()
	).is_true()

	gestor.confirmar_resultado_encuentro(resultado)

	# La victoria normal conserva el encuentro hasta
	# que el jugador regrese al mapa.
	assert_str(
		gestor.enemigo_id_encuentro
	).is_equal("lazaro_01")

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
		"zona_prueba"
	)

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
