
extends GdUnitTestSuite

var expedicion: EstadoExpedicion


func before_test() -> void:
	expedicion = EstadoExpedicion.new()


# ============================================================
# CAMBIOS DE RECOMPENSA
# ============================================================

func test_cambio_disponible_en_zona_nueva() -> void:
	expedicion.guardar_enemigos("zona_eirene", [])

	assert_bool(
		expedicion.puede_cambiar_recompensa("zona_eirene")
	).is_true()


func test_permitir_un_solo_cambio_por_zona() -> void:
	expedicion.guardar_enemigos("zona_eirene", [])

	assert_bool(
		expedicion.registrar_cambio_recompensa("zona_eirene")
	).is_true()

	assert_bool(
		expedicion.puede_cambiar_recompensa("zona_eirene")
	).is_false()

	# Rechazar un segundo cambio en la misma zona.
	assert_bool(
		expedicion.registrar_cambio_recompensa("zona_eirene")
	).is_false()


func test_cambios_independientes_por_zona() -> void:
	expedicion.guardar_enemigos("zona_eirene", [])
	expedicion.guardar_enemigos("zona_prueba", [])

	assert_bool(
		expedicion.registrar_cambio_recompensa("zona_eirene")
	).is_true()

	assert_bool(
		expedicion.puede_cambiar_recompensa("zona_eirene")
	).is_false()

	assert_bool(
		expedicion.puede_cambiar_recompensa("zona_prueba")
	).is_true()

	assert_bool(
		expedicion.registrar_cambio_recompensa("zona_prueba")
	).is_true()

	assert_bool(
		expedicion.puede_cambiar_recompensa("zona_prueba")
	).is_false()


func test_rechazar_cambio_en_zona_invalida() -> void:
	assert_bool(
		expedicion.puede_cambiar_recompensa("")
	).is_false()

	assert_bool(
		expedicion.registrar_cambio_recompensa("")
	).is_false()

	assert_bool(
		expedicion.puede_cambiar_recompensa("zona_inexistente")
	).is_false()

	assert_bool(
		expedicion.registrar_cambio_recompensa("zona_inexistente")
	).is_false()

	assert_int(
		expedicion.cambios_recompensa_por_zona.size()
	).is_equal(0)
