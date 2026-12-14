
extends GdUnitTestSuite


func test_rechazar_costo_cero() -> void:
	var costo := CardCostData.new()

	assert_bool(costo.es_costo_valido()).is_false()


func test_aceptar_un_eter_generico() -> void:
	var costo := CardCostData.new()
	costo.generico = 1

	assert_bool(costo.es_costo_valido()).is_true()


func test_aceptar_dos_eteres_genericos() -> void:
	var costo := CardCostData.new()
	costo.generico = 2

	assert_bool(costo.es_costo_valido()).is_true()


func test_rechazar_tres_eteres_genericos() -> void:
	var costo := CardCostData.new()
	costo.generico = 3

	assert_bool(costo.es_costo_valido()).is_false()


func test_aceptar_costo_de_dos_colores() -> void:
	var costo := CardCostData.new()
	costo.rojo = 1
	costo.violeta = 1

	assert_bool(costo.es_costo_valido()).is_true()
	assert_int(costo.obtener_costo_total()).is_equal(2)


func test_rechazar_dos_eteres_del_mismo_color() -> void:
	var costo := CardCostData.new()
	costo.rojo = 2

	assert_bool(costo.es_costo_valido()).is_false()


func test_rechazar_costo_total_superior_a_dos() -> void:
	var costo := CardCostData.new()
	costo.rojo = 1
	costo.verde = 1
	costo.generico = 1

	assert_bool(costo.es_costo_valido()).is_false()


func test_rechazar_costo_negativo() -> void:
	var costo := CardCostData.new()
	costo.generico = -1

	assert_bool(costo.es_costo_valido()).is_false()
