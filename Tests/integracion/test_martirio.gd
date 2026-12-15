
extends GdUnitTestSuite

const MARTIRIO = preload(
	"res://Data/cartas/normales/rojo/golpe_rojo_consumeVida.tres"
)

var resolver: CardEffectResolver
var deck_manager: DeckManager
var combat_manager: CombatManager

var jugador: Player
var enemigo: Enemy

var resultados: Array[bool] = []


# ============================================================
# CONFIGURACIÓN
# ============================================================

func before_test() -> void:
	deck_manager = auto_free(DeckManager.new())
	resolver = auto_free(CardEffectResolver.new())
	combat_manager = auto_free(CombatManager.new())

	resolver.configurar(deck_manager)

	jugador = auto_free(Player.new())
	jugador.max_hp = 100
	jugador.hp = 100

	enemigo = auto_free(Enemy.new())
	enemigo.max_hp = 100
	enemigo.hp = 100

	combat_manager.player = jugador
	combat_manager.enemigos.append(enemigo)
	combat_manager.estado = CombatManager.Estado.TURNO_JUGADOR

	resultados.clear()

	combat_manager.combate_terminado.connect(
		func(victoria: bool):
			resultados.append(victoria)
	)


# ============================================================
# EJECUCIÓN NORMAL
# ============================================================

func test_martirio_daño_y_sacrificio() -> void:
	var completado: bool = await resolver.ejecutar_carta(
		MARTIRIO, jugador, enemigo
	)

	assert_bool(completado).is_true()
	assert_int(jugador.hp).is_equal(96)
	assert_int(enemigo.hp).is_equal(82)

	assert_bool(
		combat_manager.verificar_fin_combate()
	).is_false()

	assert_array(resultados).is_empty()


func test_martirio_respeta_bloqueo_enemigo() -> void:
	jugador.bloqueo = 10
	enemigo.bloqueo = 10

	var completado: bool = await resolver.ejecutar_carta(
		MARTIRIO, jugador, enemigo
	)

	assert_bool(completado).is_true()

	assert_int(jugador.hp).is_equal(96)
	assert_int(jugador.bloqueo).is_equal(10)

	assert_int(enemigo.hp).is_equal(92)
	assert_int(enemigo.bloqueo).is_equal(0)


# ============================================================
# RESULTADOS DEL COMBATE
# ============================================================

func test_martirio_provoca_victoria() -> void:
	enemigo.hp = 18

	var completado: bool = await resolver.ejecutar_carta(
		MARTIRIO, jugador, enemigo
	)

	assert_bool(completado).is_true()
	assert_int(jugador.hp).is_equal(96)

	assert_bool(
		combat_manager.verificar_fin_combate()
	).is_true()

	assert_int(combat_manager.estado).is_equal(
		CombatManager.Estado.VICTORIA
	)

	assert_array(resultados).is_equal([true])


func test_martirio_provoca_derrota() -> void:
	jugador.hp = 4

	var completado: bool = await resolver.ejecutar_carta(
		MARTIRIO, jugador, enemigo
	)

	assert_bool(completado).is_true()

	assert_int(jugador.hp).is_equal(0)
	assert_int(enemigo.hp).is_equal(82)

	assert_bool(
		combat_manager.verificar_fin_combate()
	).is_true()

	assert_int(combat_manager.estado).is_equal(
		CombatManager.Estado.DERROTA
	)

	assert_array(resultados).is_equal([false])


func test_martirio_muerte_simultanea_es_derrota() -> void:
	jugador.hp = 4
	enemigo.hp = 18

	var completado: bool = await resolver.ejecutar_carta(
		MARTIRIO, jugador, enemigo
	)

	assert_bool(completado).is_true()
	assert_int(jugador.hp).is_equal(0)

	if is_instance_valid(enemigo):
		assert_int(enemigo.hp).is_equal(0)

	assert_bool(
		combat_manager.verificar_fin_combate()
	).is_true()

	assert_int(combat_manager.estado).is_equal(
		CombatManager.Estado.DERROTA
	)

	assert_array(resultados).is_equal([false])

	# Verificar nuevamente no debe duplicar el resultado.
	combat_manager.verificar_fin_combate()

	assert_array(resultados).has_size(1)
