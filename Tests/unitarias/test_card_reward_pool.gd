extends GdUnitTestSuite

var pool: CardRewardPool


func before_test() -> void:
	pool = CardRewardPool.new()


# ============================================================
# FUNCIONES AUXILIARES
# ============================================================

func _crear_catalogo(cantidad: int) -> void:
	pool.cartas.clear()

	for i in range(cantidad):
		var carta := CardData.new()
		carta.nombre = "Carta %d" % i

		pool.cartas.append(carta)


# ============================================================
# GENERACIÓN INICIAL
# ============================================================

func test_generar_tres_cartas_diferentes() -> void:
	_crear_catalogo(7)

	var opciones := pool.generar_opciones()

	assert_array(opciones).has_size(3)

	for carta in opciones:
		assert_bool(pool.cartas.has(carta)).is_true()
		assert_int(opciones.count(carta)).is_equal(1)


func test_generar_cartas_con_catalogo_insuficiente() -> void:
	_crear_catalogo(2)

	var opciones := pool.generar_opciones()

	assert_array(opciones).has_size(2)

	for carta in pool.cartas:
		assert_bool(opciones.has(carta)).is_true()


func test_generar_recompensa_con_catalogo_vacio() -> void:
	assert_array(pool.generar_opciones()).is_empty()


func test_ignorar_cartas_nulas_y_duplicadas() -> void:
	_crear_catalogo(2)

	pool.cartas.append(null)
	pool.cartas.append(pool.cartas[0])
	pool.cartas.append(pool.cartas[1])

	var opciones := pool.generar_opciones()

	assert_array(opciones).has_size(2)
	assert_bool(opciones.has(null)).is_false()

	for carta in opciones:
		assert_int(opciones.count(carta)).is_equal(1)


# ============================================================
# CAMBIO DE RECOMPENSA
# ============================================================

func test_generar_cambio_sin_repetir_cartas() -> void:
	_crear_catalogo(7)

	var anteriores: Array[CardData] = [
		pool.cartas[0],
		pool.cartas[1],
		pool.cartas[2]
	]

	assert_bool(
		pool.puede_cambiar_recompensa(anteriores)
	).is_true()

	var nuevas := pool.generar_cambio(anteriores)

	assert_array(nuevas).has_size(3)

	for carta in nuevas:
		assert_bool(anteriores.has(carta)).is_false()
		assert_bool(pool.cartas.has(carta)).is_true()
		assert_int(nuevas.count(carta)).is_equal(1)


func test_permitir_cambio_con_seis_cartas() -> void:
	_crear_catalogo(6)

	var anteriores: Array[CardData] = [
		pool.cartas[0],
		pool.cartas[1],
		pool.cartas[2]
	]

	assert_bool(
		pool.puede_cambiar_recompensa(anteriores)
	).is_true()

	var nuevas := pool.generar_cambio(anteriores)

	assert_array(nuevas).has_size(3)

	for i in range(3, 6):
		assert_bool(nuevas.has(pool.cartas[i])).is_true()


func test_rechazar_cambio_con_alternativas_insuficientes() -> void:
	_crear_catalogo(5)

	var anteriores: Array[CardData] = [
		pool.cartas[0],
		pool.cartas[1],
		pool.cartas[2]
	]

	assert_bool(
		pool.puede_cambiar_recompensa(anteriores)
	).is_false()

	assert_array(
		pool.generar_cambio(anteriores)
	).is_empty()


func test_duplicados_no_aumentan_alternativas() -> void:
	_crear_catalogo(5)

	var anteriores: Array[CardData] = [
		pool.cartas[0],
		pool.cartas[1],
		pool.cartas[2]
	]

	pool.cartas.append(pool.cartas[3])
	pool.cartas.append(pool.cartas[4])
	pool.cartas.append(null)

	assert_bool(
		pool.puede_cambiar_recompensa(anteriores)
	).is_false()

	assert_array(
		pool.generar_cambio(anteriores)
	).is_empty()


# ============================================================
# INTEGRIDAD DEL CATÁLOGO
# ============================================================

func test_generar_recompensas_no_modifica_catalogo() -> void:
	_crear_catalogo(7)

	var catalogo_original := pool.cartas.duplicate()

	var opciones := pool.generar_opciones()
	var opciones_originales := opciones.duplicate()

	pool.generar_cambio(opciones)

	assert_array(pool.cartas).is_equal(catalogo_original)
	assert_array(opciones).is_equal(opciones_originales)


func test_opciones_son_independientes_del_catalogo() -> void:
	_crear_catalogo(3)

	var opciones := pool.generar_opciones()

	assert_array(opciones).has_size(3)

	opciones.clear()

	assert_array(pool.cartas).has_size(3)


# ============================================================
# CATÁLOGO REAL DE RECOMPENSAS
# ============================================================

func test_cargar_catalogo_normal() -> void:
	pool.cargar_catalogo(
		CardRewardPool.RUTA_CARTAS_NORMALES)

	var rutas_esperadas: Array[String] = [
		"rojo/golpe_rojo_masDanoPocaVida.tres",
		"rojo/golpe_rojo_consumeVida.tres",
		"verde/defensa_verde_fuerte.tres",
		"verde/defensa_verde_masEscudoSiNoTomaDano.tres",
		"violeta/cura_violeta_MasCuraConPocaVida.tres",
		"rosa/robo_rosa.tres",
		"mixta/daño_cura_rojo_violeta.tres"
	]

	var rutas_actuales: Array[String] = []

	for carta in pool.cartas:
		assert_bool(carta != null).is_true()

		if carta != null:
			rutas_actuales.append(carta.resource_path)

	assert_array(rutas_actuales).has_size(7)

	for ruta in rutas_esperadas:
		var ruta_completa := (
			CardRewardPool.RUTA_CARTAS_NORMALES.path_join(ruta)
		)

		assert_bool(
			rutas_actuales.has(ruta_completa)
		).is_true()


func test_catalogo_normal_permite_cualquier_cambio() -> void:
	pool.cargar_catalogo(
		CardRewardPool.RUTA_CARTAS_NORMALES)

	var cantidad := pool.cartas.size()

	assert_int(cantidad).is_equal(7)

	# Comprobar todas las combinaciones posibles
	# de tres cartas iniciales.
	for i in range(cantidad - 2):
		for j in range(i + 1, cantidad - 1):
			for k in range(j + 1, cantidad):
				var anteriores: Array[CardData] = [
					pool.cartas[i],
					pool.cartas[j],
					pool.cartas[k]
				]

				assert_bool(
					pool.puede_cambiar_recompensa(
						anteriores)
				).is_true()

				var nuevas := pool.generar_cambio(
					anteriores)

				assert_array(nuevas).has_size(3)

				for carta in nuevas:
					assert_bool(
						anteriores.has(carta)
					).is_false()

					assert_bool(
						pool.cartas.has(carta)
					).is_true()

					assert_int(
						nuevas.count(carta)
					).is_equal(1)


func test_recargar_catalogo_no_acumula_cartas() -> void:
	pool.cargar_catalogo("res://Data/cartas/basicas")

	assert_array(pool.cartas).has_size(4)

	pool.cargar_catalogo(
		CardRewardPool.RUTA_CARTAS_NORMALES)

	assert_array(pool.cartas).has_size(7)

	pool.cargar_catalogo(
		CardRewardPool.RUTA_CARTAS_NORMALES)

	assert_array(pool.cartas).has_size(7)
