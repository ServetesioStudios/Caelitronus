extends GdUnitTestSuite

var deck_data: DeckData


func before_test() -> void:
	deck_data = DeckData.new()


# ============================================================
# GENERACIÓN DEL MAZO
# ============================================================

func test_crear_mazo_con_cantidades_correctas() -> void:
	var carta_a := CardData.new()
	var carta_b := CardData.new()

	deck_data.cartas[carta_a] = 2
	deck_data.cartas[carta_b] = 3

	var mazo := deck_data.crear_mazo()

	assert_array(mazo).has_size(5)
	assert_int(mazo.count(carta_a)).is_equal(2)
	assert_int(mazo.count(carta_b)).is_equal(3)


# ============================================================
# VALIDACIÓN DE CONFIGURACIONES
# ============================================================

func test_rechazar_mazo_vacio() -> void:
	assert_array(deck_data.crear_mazo()).is_empty()


func test_rechazar_cantidad_cero() -> void:
	var carta_a := CardData.new()
	var carta_b := CardData.new()

	deck_data.cartas[carta_a] = 2
	deck_data.cartas[carta_b] = 0

	assert_array(deck_data.crear_mazo()).is_empty()


func test_rechazar_cantidad_negativa() -> void:
	var carta_a := CardData.new()
	var carta_b := CardData.new()

	deck_data.cartas[carta_a] = 2
	deck_data.cartas[carta_b] = -1

	assert_array(deck_data.crear_mazo()).is_empty()


func test_rechazar_carta_nula() -> void:
	var carta := CardData.new()

	deck_data.cartas[carta] = 2
	deck_data.cartas[null] = 1

	assert_array(deck_data.crear_mazo()).is_empty()


# ============================================================
# INTEGRIDAD DEL MAZO
# ============================================================

func test_generar_mazos_independientes() -> void:
	var carta := CardData.new()

	deck_data.cartas[carta] = 3

	var mazo_a := deck_data.crear_mazo()
	var mazo_b := deck_data.crear_mazo()

	assert_array(mazo_a).has_size(3)
	assert_array(mazo_b).has_size(3)

	mazo_a.clear()

	# Modificar un mazo no afecta al otro.
	assert_array(mazo_b).has_size(3)

	# Tampoco afecta a la plantilla original.
	assert_int(deck_data.cartas.size()).is_equal(1)
	assert_int(deck_data.cartas[carta]).is_equal(3)

	var mazo_c := deck_data.crear_mazo()

	assert_array(mazo_c).has_size(3)
