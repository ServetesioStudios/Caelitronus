
extends GdUnitTestSuite

var manager: EtherManager


func before_test() -> void:
	manager = auto_free(EtherManager.new())

	manager.eteres.assign([
		EtherManager.ColorEter.ROJO,
		EtherManager.ColorEter.VIOLETA,
		EtherManager.ColorEter.VERDE,
		EtherManager.ColorEter.ROSA,
		EtherManager.ColorEter.CELESTE
	])


func test_generar_cinco_eteres() -> void:
	var perfil := EtherProfileData.new()

	manager.iniciar_combate(perfil)
	manager.iniciar_turno()

	assert_array(manager.eteres).has_size(5)
	assert_bool(
		manager.eteres.has(EtherManager.ETER_VACIO)
	).is_false()


func test_finalizar_turno_limpia_eteres() -> void:
	manager.finalizar_turno()

	assert_array(manager.eteres).is_empty()


func test_pagar_eter_especifico() -> void:
	var costo := CardCostData.new()
	costo.rojo = 1

	var indices: Array[int] = []

	assert_bool(manager.pagar_carta(costo, indices)).is_true()

	assert_int(manager.eteres[0]).is_equal(
		EtherManager.ETER_VACIO
	)


func test_pagar_eter_generico() -> void:
	var costo := CardCostData.new()
	costo.generico = 1

	var indices: Array[int] = [2]

	assert_bool(manager.pagar_carta(costo, indices)).is_true()

	assert_int(manager.eteres[2]).is_equal(
		EtherManager.ETER_VACIO
	)


func test_pagar_costo_mixto() -> void:
	var costo := CardCostData.new()
	costo.rojo = 1
	costo.generico = 1

	var indices: Array[int] = [2]

	assert_bool(manager.pagar_carta(costo, indices)).is_true()

	assert_int(manager.eteres[0]).is_equal(
		EtherManager.ETER_VACIO
	)

	assert_int(manager.eteres[2]).is_equal(
		EtherManager.ETER_VACIO
	)


func test_rechazar_eter_especifico_no_disponible() -> void:
	manager.eteres[0] = EtherManager.ETER_VACIO

	var costo := CardCostData.new()
	costo.rojo = 1

	assert_bool(manager.puede_pagar(costo)).is_false()


func test_rechazar_consumo_duplicado() -> void:
	var costo := CardCostData.new()
	costo.rojo = 1
	costo.generico = 1

	var estado_anterior := manager.eteres.duplicate()
	var indices: Array[int] = [0]

	assert_bool(manager.pagar_carta(costo, indices)).is_false()
	assert_array(manager.eteres).is_equal(estado_anterior)


func test_rechazar_indice_invalido() -> void:
	var costo := CardCostData.new()
	costo.generico = 1

	var estado_anterior := manager.eteres.duplicate()
	var indices: Array[int] = [99]

	assert_bool(manager.pagar_carta(costo, indices)).is_false()
	assert_array(manager.eteres).is_equal(estado_anterior)


func test_restaurar_eteres() -> void:
	var estado_anterior := manager.eteres.duplicate()

	manager.eteres[0] = EtherManager.ETER_VACIO
	manager.restaurar_eteres_sin_notificar(estado_anterior)

	assert_array(manager.eteres).is_equal(estado_anterior)
