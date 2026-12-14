
extends GdUnitTestSuite

var manager: DeckManager


func before_test() -> void:
	manager = auto_free(DeckManager.new())


func test_iniciar_mazo() -> void:
	var carta := CardData.new()
	var mazo: Array[CardData] = [carta, carta]

	manager.iniciar_mazo(mazo)

	assert_array(manager.mazo_robo).has_size(2)
	assert_array(manager.mano).is_empty()
	assert_array(manager.mazo_descarte).is_empty()


func test_robar_cartas() -> void:
	var carta := CardData.new()
	var mazo: Array[CardData] = [carta, carta, carta]

	manager.iniciar_mazo(mazo)
	await manager.robar_cartas(2)

	assert_array(manager.mano).has_size(2)
	assert_array(manager.mazo_robo).has_size(1)


func test_jugar_carta_envia_al_descarte() -> void:
	var carta := CardData.new()
	manager.mano.append(carta)

	assert_bool(manager.jugar_carta(0, carta)).is_true()
	assert_array(manager.mano).is_empty()
	assert_array(manager.mazo_descarte).has_size(1)
	assert_object(manager.mazo_descarte[0]).is_same(carta)


func test_reciclar_descarte() -> void:
	var carta := CardData.new()
	manager.mazo_descarte.append(carta)

	await manager.robar_cartas(1)

	assert_array(manager.mano).has_size(1)
	assert_object(manager.mano[0]).is_same(carta)
	assert_array(manager.mazo_descarte).is_empty()


func test_descartar_mano() -> void:
	var carta := CardData.new()

	manager.mano.append(carta)
	manager.mano.append(carta)

	manager.descartar_mano()

	assert_array(manager.mano).is_empty()
	assert_array(manager.mazo_descarte).has_size(2)


func test_jugar_carta_sin_notificar() -> void:
	var carta := CardData.new()
	manager.mano.append(carta)

	var emisiones: Array = []

	manager.mano_actualizada.connect(
		func(mano_actualizada):
			emisiones.append(mano_actualizada.duplicate())
	)

	assert_bool(
		manager.jugar_carta(0, carta, false)
	).is_true()

	assert_array(emisiones).is_empty()


func test_jugar_carta_con_notificacion() -> void:
	var carta := CardData.new()
	manager.mano.append(carta)

	var emisiones: Array = []

	manager.mano_actualizada.connect(
		func(mano_actualizada):
			emisiones.append(mano_actualizada.duplicate())
	)

	assert_bool(
		manager.jugar_carta(0, carta)
	).is_true()

	assert_array(emisiones).has_size(1)
