
extends Node

const SAVE_PATH := "user://save.tres"
const EXPEDICION_SAVE_PATH := "user://expedicion.tres"

const STATS_PATHS := {
	TipoCaelius.PENA: "res://Data/characters/stats_pena.tres",
	TipoCaelius.IRA: "res://Data/characters/stats_ira.tres",
	TipoCaelius.EGO: "res://Data/characters/stats_ego.tres",
}

const MAZOS_INICIALES := {
	TipoCaelius.IRA: {
		"generico/golpe_basico": 2,
		"generico/golpe_fuerte": 2,
		"generico/escudo_basico": 1,
		"generico/escudo_fuerte": 0,
		"rojo/golpe_rojo_masDanoPocaVida": 2,
		"rojo/golpe_rojo_consumeVida": 1,
		"verde/defensa_verde_masEscudoSiNoTomaDano": 1,
		"verde/defensa_verde_fuerte": 0,
		"violeta/cura_violeta_MasCuraConPocaVida": 1, 
		"rosa/robo_rosa": 1,
		"mixta/daño_cura_rojo_violeta": 1,
	},
	TipoCaelius.PENA: {
		"generico/golpe_basico": 2, 
		"generico/golpe_fuerte": 1, 
		"generico/escudo_basico": 1, 
		"generico/escudo_fuerte": 0,
		"rojo/golpe_rojo_masDanoPocaVida": 1,
		"verde/defensa_verde_masEscudoSiNoTomaDano": 1,
		"violeta/cura_violeta_MasCuraConPocaVida": 3, 
		"rosa/robo_rosa": 1,
		"mixta/daño_cura_rojo_violeta": 2,
	},
	TipoCaelius.EGO: {
		"generico/golpe_basico": 2, 
		"generico/golpe_fuerte": 1, 
		"generico/escudo_basico": 2, 
		"generico/escudo_fuerte": 1,
		"rojo/golpe_rojo_masDanoPocaVida": 1,
		"verde/defensa_verde_masEscudoSiNoTomaDano": 2,
		"verde/defensa_verde_fuerte": 1,
		"violeta/cura_violeta_MasCuraConPocaVida": 1, 
		"rosa/robo_rosa": 1,
	},
}


enum TipoCaelius { PENA, IRA, EGO }
enum TipoEncuentro { NORMAL, JEFE }

enum ResultadoEncuentro {
	VICTORIA, 
	DERROTA, 
	FIN_DEMO, 
	ERROR
}


# DATOS DEL JUGADOR Y EXPEDICIÓN
var player_data: PlayerData
var estado_expedicion: EstadoExpedicion = EstadoExpedicion.new()


# DATOS DEL ENCUENTRO ACTUAL

var enemy_data_encuentro: EnemyData = null
var zona_id_encuentro: String = ""
var enemigo_id_encuentro: String = ""
var posicion_jugador_encuentro: Vector2 = Vector2.ZERO
var tipo_encuentro: TipoEncuentro = TipoEncuentro.NORMAL


func _ready() -> void:
	MusicManager.play_menu()


# ESTADÍSTICAS DEL CAELIUS
func get_stats_for(tipo: TipoCaelius) -> Stats:
	var path: String = STATS_PATHS.get(tipo, "")

	if path.is_empty():
		push_error("GameManager: no hay Stats registrado para el tipo %s." % tipo)
		return null

	var recurso := load(path) as Stats

	if recurso == null:
		push_error("GameManager: no se pudo cargar %s." % path)
		return null

	return recurso.duplicate()


# RUTAS DE PERSISTENCIA
func _ruta_guardado_jugador() -> String:
	return SAVE_PATH

func _ruta_guardado_expedicion() -> String:
	return EXPEDICION_SAVE_PATH


# GESTIÓN DE PARTIDAS
func iniciar_nueva_partida(tipo: TipoCaelius) -> bool:
	var nueva_partida := PlayerData.new()

	nueva_partida.run_id = str(ResourceUID.create_id())
	nueva_partida.tipo_caelius = tipo
	nueva_partida.nivel = 1
	nueva_partida.hp_actual = -1

	# Generar el mazo inicial una sola vez por run.
	nueva_partida.deck = crear_mazo_inicial(tipo)
	
	if not _mazo_valido(nueva_partida.deck):
		push_error("GameManager: no se pudo generar el mazo inicial.")
		return false

	# Guardar antes de establecer la nueva partida.
	if not _guardar_datos_jugador(nueva_partida):
		return false

	player_data = nueva_partida
	estado_expedicion = EstadoExpedicion.new()

	limpiar_encuentro()

	return true


func hay_partida_guardada() -> bool:
	return FileAccess.file_exists(_ruta_guardado_jugador())


func guardar_partida() -> bool:
	return _guardar_datos_jugador(player_data)


func _guardar_datos_jugador(datos: PlayerData) -> bool:
	if datos == null:
		push_error("GameManager: no hay PlayerData para guardar.")
		return false


	if not _mazo_valido(datos.deck):
		push_error("GameManager: no se puede guardar un mazo inválido.")
		return false

	var error := ResourceSaver.save(datos, _ruta_guardado_jugador())

	if error != OK:
		push_error("GameManager: fallo al guardar partida (error %s)." % error)
		return false

	return true


func cargar_partida() -> bool:
	if not hay_partida_guardada():
		push_error("No existe una partida guardada.")
		return false

	if not hay_expedicion_guardada():
		push_error("No existe una expedición guardada.")
		return false

	# Cargar los datos del jugador.
	var recurso_jugador := ResourceLoader.load(
		_ruta_guardado_jugador(),
		"",
		ResourceLoader.CACHE_MODE_IGNORE
	)

	if not recurso_jugador is PlayerData:
		push_error("El archivo no contiene datos válidos del jugador.")
		return false

	# Cargar los datos de la expedición.
	var recurso_expedicion := ResourceLoader.load(
		_ruta_guardado_expedicion(),
		"",
		ResourceLoader.CACHE_MODE_IGNORE
	)

	if not recurso_expedicion is ExpedicionSaveData:
		push_error("El archivo no contiene datos válidos de expedición.")
		return false

	if recurso_expedicion.version != 1:
		push_error("Versión de guardado de expedición no compatible.")
		return false

	# Comprobar que ambos archivos pertenecen a la misma run.
	if recurso_jugador.run_id.is_empty():
		push_error("La partida no tiene un identificador de run válido.")
		return false

	if recurso_jugador.run_id != recurso_expedicion.run_id:
		push_error("Los archivos de guardado pertenecen a runs diferentes.")
		return false

	# Reconstruir la expedición.
	var expedicion_cargada := EstadoExpedicion.new()

	if not expedicion_cargada.cargar_datos_guardado(recurso_expedicion):
		push_error("No se pudo reconstruir la expedición.")
		return false

	if not _mazo_valido(recurso_jugador.deck):
		push_error("GameManager: el mazo guardado no es válido.")
		return false

	player_data = recurso_jugador
	estado_expedicion = expedicion_cargada

	limpiar_encuentro()

	return true


func borrar_partida() -> void:
	for ruta in [_ruta_guardado_jugador(), _ruta_guardado_expedicion()]:
		if FileAccess.file_exists(ruta):
			var error := DirAccess.remove_absolute(ruta)

			if error != OK:
				push_error("No se pudo eliminar el archivo: %s" % ruta)
				return

	player_data = null
	estado_expedicion = EstadoExpedicion.new()
	limpiar_encuentro()

# MAZO INICIAL
func crear_mazo_inicial(tipo: TipoCaelius) -> Array[CardData]:
	var mazo: Array[CardData] = []
	var composicion: Dictionary = MAZOS_INICIALES.get(tipo, {})

	if composicion.is_empty():
		push_error("GameManager: no existe un mazo inicial para el Caelius seleccionado.")
		return []

	for nombre_carta in composicion.keys():
		var cantidad: int = composicion[nombre_carta]

		if cantidad < 0:
			push_error("GameManager: cantidad de cartas inválida.")
			return []

		if cantidad == 0:
			continue

		var carta := load(
			"res://Data/cartas/%s.tres" % nombre_carta
		) as CardData

		if carta == null:
			push_error("GameManager: no se pudo cargar la carta %s." % nombre_carta)
			return []

		for i in range(cantidad):
			mazo.append(carta)

	return mazo


# Verificar que el mazo tenga cartas y referencias válidas.
func _mazo_valido(mazo: Array[CardData]) -> bool:
	if mazo.is_empty():
		return false

	for carta in mazo:
		if carta == null:
			return false

	return true


# Verificar el mazo persistente de la run actual.
func tiene_mazo_valido() -> bool:
	if player_data == null:
		return false

	return _mazo_valido(player_data.deck)


# GESTIÓN DE ENCUENTROS
func preparar_encuentro(
	datos: EnemyData,
	zona_id: String,
	enemigo_id: String,
	posicion_jugador: Vector2,
	tipo: TipoEncuentro = TipoEncuentro.NORMAL) -> void:
	if datos == null:
		push_error("GameManager: no se puede iniciar un encuentro sin EnemyData.")
		return

	if zona_id.strip_edges().is_empty() or enemigo_id.strip_edges().is_empty():
		push_error("GameManager: el encuentro necesita una zona y un ID válidos.")
		return

	enemy_data_encuentro = datos
	zona_id_encuentro = zona_id
	enemigo_id_encuentro = enemigo_id
	posicion_jugador_encuentro = posicion_jugador
	tipo_encuentro = tipo


func limpiar_encuentro() -> void:
	enemy_data_encuentro = null
	zona_id_encuentro = ""
	enemigo_id_encuentro = ""
	posicion_jugador_encuentro = Vector2.ZERO
	tipo_encuentro = TipoEncuentro.NORMAL

# RESOLUCIÓN DE ENCUENTROS

func resolver_resultado_combate(
	victoria: bool,
	vida_maxima: int) -> ResultadoEncuentro:

	# La derrota finaliza la partida.
	if not victoria:
		borrar_partida()
		return ResultadoEncuentro.DERROTA

	# Validar los datos necesarios para registrar la victoria.
	if player_data == null or estado_expedicion == null:
		push_error("GameManager: no existe una partida activa.")
		return ResultadoEncuentro.ERROR

	if enemy_data_encuentro == null:
		push_warning("GameManager: victoria sin encuentro registrado.")
		return ResultadoEncuentro.ERROR

	if zona_id_encuentro.is_empty() or enemigo_id_encuentro.is_empty():
		push_error("GameManager: faltan datos del encuentro.")
		return ResultadoEncuentro.ERROR

	# Registrar el resultado según el tipo de encuentro.
	var resultado: ResultadoEncuentro

	match tipo_encuentro:
		TipoEncuentro.NORMAL:
			var registrado := estado_expedicion.marcar_enemigo_derrotado(
				zona_id_encuentro,
				enemigo_id_encuentro
			)

			if not registrado:
				push_error("GameManager: no se pudo registrar al enemigo derrotado.")
				return ResultadoEncuentro.ERROR

			resultado = ResultadoEncuentro.VICTORIA

		TipoEncuentro.JEFE:
			estado_expedicion.marcar_jefe_derrotado(
				zona_id_encuentro,
				enemigo_id_encuentro
			)

			resultado = ResultadoEncuentro.FIN_DEMO

		_:
			push_error("GameManager: tipo de encuentro desconocido.")
			return ResultadoEncuentro.ERROR

	# Restaurar la vida persistente del jugador.
	player_data.hp_actual = vida_maxima

	# Guardar el progreso de la partida y la expedición.
	guardar_partida()

	if not guardar_expedicion():
		push_error("GameManager: no se pudo guardar la expedición después de la victoria.")

	return resultado


func confirmar_resultado_encuentro(
	resultado: ResultadoEncuentro) -> void:

	match resultado:
		ResultadoEncuentro.VICTORIA:
			# Conservar los datos del encuentro hasta regresar al mapa.
			pass

		ResultadoEncuentro.DERROTA:
			# Reintentar el borrado únicamente si quedaron datos.
			if hay_partida_guardada() or hay_expedicion_guardada() or player_data != null:
				borrar_partida()

			limpiar_encuentro()

		ResultadoEncuentro.FIN_DEMO:
			# Eliminar la partida al confirmar el final de la demo.
			borrar_partida()
			limpiar_encuentro()


func guardar_expedicion() -> bool:
	if estado_expedicion == null:
		push_error("No existe un estado de expedición para guardar.")
		return false

	var datos := estado_expedicion.crear_datos_guardado()

	if datos == null:
		push_error("No se pudieron preparar los datos de expedición.")
		return false
		
	if player_data == null or player_data.run_id.is_empty():
		push_error("No existe un identificador de run válido.")
		return false

	datos.run_id = player_data.run_id

	var error := ResourceSaver.save(datos, _ruta_guardado_expedicion())

	if error != OK:
		push_error("Error al guardar la expedición: %s" % error)
		return false

	return true


func cargar_expedicion() -> bool:
	if not FileAccess.file_exists(_ruta_guardado_expedicion()):
		push_warning("No existe una expedición guardada.")
		return false

	var recurso := ResourceLoader.load(
		_ruta_guardado_expedicion(),
		"",
		ResourceLoader.CACHE_MODE_IGNORE
	)

	if not recurso is ExpedicionSaveData:
		push_error("El archivo no contiene datos válidos de expedición.")
		return false

	if recurso.version != 1:
		push_error("Versión de guardado de expedición no compatible.")
		return false

	var expedicion_cargada := EstadoExpedicion.new()

	if not expedicion_cargada.cargar_datos_guardado(recurso):
		push_error("No se pudo reconstruir la expedición.")
		return false

	estado_expedicion = expedicion_cargada

	return true


func hay_expedicion_guardada() -> bool:
	return FileAccess.file_exists(_ruta_guardado_expedicion())


func hay_partida_guardada_valida() -> bool:
	if not hay_partida_guardada() or not hay_expedicion_guardada():
		return false

	# Verificar los datos del jugador.
	var datos_jugador := ResourceLoader.load(
		_ruta_guardado_jugador(),
		"",
		ResourceLoader.CACHE_MODE_IGNORE
	) as PlayerData

	if datos_jugador == null:
		return false

	if datos_jugador.run_id.strip_edges().is_empty():
		return false
	
	if not _mazo_valido(datos_jugador.deck):
		return false

	# Verificar los datos de la expedición.
	var datos_expedicion := ResourceLoader.load(
		_ruta_guardado_expedicion(),
		"",
		ResourceLoader.CACHE_MODE_IGNORE
	) as ExpedicionSaveData

	if datos_expedicion == null:
		return false

	if datos_expedicion.version != 1:
		return false

	# Ambos archivos deben pertenecer a la misma partida.
	if datos_jugador.run_id != datos_expedicion.run_id:
		return false

	# Verificar que la expedición pueda reconstruirse.
	var expedicion_prueba := EstadoExpedicion.new()

	return expedicion_prueba.cargar_datos_guardado(datos_expedicion)
