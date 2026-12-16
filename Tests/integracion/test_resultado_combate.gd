extends GdUnitTestSuite

const RESULTADO_SCENE = preload(
	"res://Scenes/ui/resultado_combate.tscn")


func test_reintentar_confirmacion() -> void:
	var pantalla = auto_free(RESULTADO_SCENE.instantiate())

	add_child(pantalla)

	pantalla.configurar(
		GameManager.ResultadoEncuentro.VICTORIA)

	var acciones: Array[int] = []

	pantalla.accion_solicitada.connect(
		func():
			acciones.append(1))

	# Solicitar la primera confirmación.
	pantalla.btn_accion.pressed.emit()

	assert_bool(
		pantalla.btn_accion.disabled
	).is_true()

	assert_array(acciones).has_size(1)

	# Evitar solicitudes duplicadas.
	pantalla.btn_accion.pressed.emit()

	assert_array(acciones).has_size(1)

	# Simular un fallo de confirmación.
	pantalla.mostrar_error_confirmacion()

	assert_bool(
		pantalla.btn_accion.disabled
	).is_false()

	assert_str(
		pantalla.label_accion.text
	).is_equal("Reintentar")

	assert_str(
		pantalla.label_mensaje.text
	).is_equal("No se pudo confirmar")

	# Permitir un nuevo intento.
	pantalla.btn_accion.pressed.emit()

	assert_bool(
		pantalla.btn_accion.disabled
	).is_true()

	assert_array(acciones).has_size(2)
