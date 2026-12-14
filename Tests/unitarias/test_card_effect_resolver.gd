
extends GdUnitTestSuite


# ============================================================
# EFECTO AUXILIAR PARA TESTING
# ============================================================

class EfectoDePrueba extends EffectData:

	var accion: Callable

	func ejecutar(
		_contexto: CardEffectContext,
		_fuente: CombatEntity,
		_objetivo: CombatEntity) -> void:

		await accion.call()


# ============================================================
# CONFIGURACIÓN
# ============================================================

var resolver: CardEffectResolver
var deck_manager: DeckManager
var fuente: Player
var objetivo: CombatEntity


func before_test() -> void:
	deck_manager = auto_free(DeckManager.new())
	resolver = auto_free(CardEffectResolver.new())

	resolver.configurar(deck_manager)

	fuente = auto_free(Player.new())
	fuente.max_hp = 100
	fuente.hp = 100

	objetivo = auto_free(CombatEntity.new())
	objetivo.max_hp = 100
	objetivo.hp = 100


func _crear_carta(efectos: Array) -> CardData:
	var carta := CardData.new()
	carta.efectos.assign(efectos)

	return carta


func _crear_daño(cantidad: int) -> DamageEffectData:
	var efecto := DamageEffectData.new()
	efecto.cantidad = cantidad

	return efecto


# ============================================================
# EJECUCIÓN DE EFECTOS
# ============================================================

func test_ejecutar_carta_con_un_efecto() -> void:
	var carta := _crear_carta([
		_crear_daño(15)
	])

	var resultado: bool = await resolver.ejecutar_carta(
		carta, fuente, objetivo
	)

	assert_bool(resultado).is_true()
	assert_int(objetivo.hp).is_equal(85)
	assert_bool(resolver.ejecutando).is_false()
	assert_bool(resolver.contexto.cancelado).is_false()


func test_respetar_orden_de_efectos() -> void:
	fuente.hp = 52

	var sacrificio := SacrificeHealthEffectData.new()
	sacrificio.cantidad = 4

	var daño_condicional := ConditionalDamageEffectData.new()
	daño_condicional.dano_base = 6
	daño_condicional.dano_adicional = 3
	daño_condicional.umbral_vida = 0.5

	var carta := _crear_carta([
		sacrificio,
		daño_condicional
	])

	var resultado: bool = await resolver.ejecutar_carta(
		carta, fuente, objetivo
	)

	assert_bool(resultado).is_true()
	assert_int(fuente.hp).is_equal(48)
	assert_int(objetivo.hp).is_equal(91)


func test_omitir_efecto_nulo() -> void:
	var carta := _crear_carta([
		_crear_daño(5),
		null,
		_crear_daño(10)
	])

	var resultado: bool = await resolver.ejecutar_carta(
		carta, fuente, objetivo
	)

	assert_bool(resultado).is_true()
	assert_int(objetivo.hp).is_equal(85)
	assert_bool(resolver.ejecutando).is_false()


# ============================================================
# EJECUCIÓN ASÍNCRONA
# ============================================================

func test_esperar_finalizacion_de_cada_efecto() -> void:
	var registro: Array[int] = []
	var estados: Array[bool] = []

	var primer_efecto := EfectoDePrueba.new()

	primer_efecto.accion = func():
		registro.append(1)

		await get_tree().process_frame

		estados.append(resolver.ejecutando)
		registro.append(2)

	var segundo_efecto := EfectoDePrueba.new()

	segundo_efecto.accion = func():
		registro.append(3)

	var carta := _crear_carta([
		primer_efecto,
		segundo_efecto
	])

	var resultado: bool = await resolver.ejecutar_carta(
		carta, fuente, objetivo
	)

	assert_bool(resultado).is_true()
	assert_array(registro).is_equal([1, 2, 3])
	assert_array(estados).is_equal([true])
	assert_bool(resolver.ejecutando).is_false()


func test_rechazar_ejecucion_simultanea() -> void:
	var resultados: Array[bool] = []
	var estados: Array[bool] = []

	var segunda_carta := _crear_carta([
		_crear_daño(50)
	])

	var efecto := EfectoDePrueba.new()

	efecto.accion = func():
		await get_tree().process_frame

		estados.append(resolver.ejecutando)

		resultados.append(
			await resolver.ejecutar_carta(
				segunda_carta, fuente, objetivo
			)
		)

		estados.append(resolver.ejecutando)

	var primera_carta := _crear_carta([
		efecto,
		_crear_daño(10)
	])

	var ejecutar := func():
		resultados.append(
			await resolver.ejecutar_carta(
				primera_carta, fuente, objetivo
			)
		)

	await assert_error(ejecutar).is_push_warning(
		"Ya hay una carta ejecutándose."
	)

	assert_array(resultados).is_equal([false, true])
	assert_array(estados).is_equal([true, true])
	assert_int(objetivo.hp).is_equal(90)
	assert_bool(resolver.ejecutando).is_false()


# ============================================================
# CANCELACIÓN
# ============================================================

func test_cancelar_resolver_inactivo() -> void:
	resolver.cancelar_ejecucion()

	assert_bool(resolver.ejecutando).is_false()
	assert_bool(resolver.contexto.cancelado).is_false()


func test_cancelar_durante_una_espera() -> void:
	var estados: Array[bool] = []

	var efecto := EfectoDePrueba.new()

	efecto.accion = func():
		await get_tree().process_frame

		estados.append(resolver.ejecutando)

		resolver.cancelar_ejecucion()

		estados.append(resolver.ejecutando)

	var carta := _crear_carta([
		_crear_daño(10),
		efecto,
		_crear_daño(20)
	])

	var resultado: bool = await resolver.ejecutar_carta(
		carta, fuente, objetivo
	)

	assert_bool(resultado).is_false()
	assert_bool(resolver.contexto.cancelado).is_true()
	assert_bool(resolver.ejecutando).is_false()

	assert_array(estados).is_equal([true, true])

	# El daño anterior a la cancelación se conserva.
	# El efecto posterior no debe ejecutarse.
	assert_int(objetivo.hp).is_equal(90)


func test_recuperar_resolver_despues_de_cancelacion() -> void:
	var efecto := EfectoDePrueba.new()

	efecto.accion = func():
		resolver.cancelar_ejecucion()

	var primera_carta := _crear_carta([
		efecto
	])

	var primera_ejecucion: bool = await resolver.ejecutar_carta(
		primera_carta, fuente, objetivo
	)

	assert_bool(primera_ejecucion).is_false()
	assert_bool(resolver.contexto.cancelado).is_true()
	assert_bool(resolver.ejecutando).is_false()

	var segunda_carta := _crear_carta([
		_crear_daño(15)
	])

	var segunda_ejecucion: bool = await resolver.ejecutar_carta(
		segunda_carta, fuente, objetivo
	)

	assert_bool(segunda_ejecucion).is_true()
	assert_bool(resolver.contexto.cancelado).is_false()
	assert_bool(resolver.ejecutando).is_false()
	assert_int(objetivo.hp).is_equal(85)


# ============================================================
# REFERENCIAS Y CONFIGURACIÓN INVÁLIDAS
# ============================================================

func test_rechazar_fuente_nula() -> void:
	var carta := _crear_carta([
		_crear_daño(15)
	])

	var resultado: bool = await resolver.ejecutar_carta(
		carta, null, objetivo
	)

	assert_bool(resultado).is_false()
	assert_bool(resolver.contexto.cancelado).is_true()
	assert_bool(resolver.ejecutando).is_false()
	assert_int(objetivo.hp).is_equal(100)


func test_rechazar_objetivo_nulo() -> void:
	var carta := _crear_carta([
		_crear_daño(15)
	])

	var resultado: bool = await resolver.ejecutar_carta(
		carta, fuente, null
	)

	assert_bool(resultado).is_false()
	assert_bool(resolver.contexto.cancelado).is_true()
	assert_bool(resolver.ejecutando).is_false()


func test_rechazar_ejecucion_sin_contexto() -> void:
	resolver.contexto = null

	var carta := _crear_carta([
		_crear_daño(15)
	])

	var resultados: Array[bool] = []

	var ejecutar := func():
		resultados.append(
			await resolver.ejecutar_carta(
				carta, fuente, objetivo
			)
		)

	await assert_error(ejecutar).is_push_error(
		"CardEffectResolver no tiene contexto configurado."
	)

	assert_array(resultados).is_equal([false])
	assert_bool(resolver.ejecutando).is_false()
	assert_int(objetivo.hp).is_equal(100)


func test_rechazar_carta_nula() -> void:
	var resultados: Array[bool] = []

	var ejecutar := func():
		resultados.append(
			await resolver.ejecutar_carta(
				null, fuente, objetivo
			)
		)

	await assert_error(ejecutar).is_push_error(
		"CardEffectResolver: carta no válida."
	)

	assert_array(resultados).is_equal([false])
	assert_bool(resolver.ejecutando).is_false()


# ============================================================
# SACRIFICIO LETAL
# ============================================================

func test_completar_efectos_tras_sacrificio_letal() -> void:
	fuente.hp = 4

	var sacrificio := SacrificeHealthEffectData.new()
	sacrificio.cantidad = 4

	var carta := _crear_carta([
		sacrificio,
		_crear_daño(12)
	])

	var resultado: bool = await resolver.ejecutar_carta(
		carta, fuente, objetivo
	)

	assert_bool(resultado).is_true()
	assert_int(fuente.hp).is_equal(0)
	assert_int(objetivo.hp).is_equal(88)
	assert_bool(resolver.contexto.cancelado).is_false()
	assert_bool(resolver.ejecutando).is_false()
