
extends GdUnitTestSuite

const ROBO_VIDA = preload(
	"res://Scripts/enemigos/enemigo_robo_vida_temporal.gd"
)

var manager: CombatManager
var jugador: Player
var enemigo


func before_test() -> void:
	manager = auto_free(CombatManager.new())
	add_child(manager)

	jugador = auto_free(Player.new())
	jugador.max_hp = 100
	jugador.hp = 100
	jugador.esquive = 0

	enemigo = auto_free(ROBO_VIDA.new())
	enemigo.max_hp = 90
	enemigo.hp = 40
	enemigo.daño = 10
	enemigo.porcentaje_robo_vida = 0.5

	manager.player = jugador
	manager.enemigos.append(enemigo)

	enemigo.intencion_actual = IntentData.new()
	enemigo.intencion_actual.tipo = IntentData.Tipo.ATACAR
	enemigo.intencion_actual.valor = 20


# ============================================================
# ROBO DE VIDA
# ============================================================

func test_robo_de_vida_ignora_bloqueo() -> void:
	jugador.bloqueo = 20
	enemigo.activar_habilidad()

	await manager._ejecutar_accion_enemigo(enemigo)

	assert_int(jugador.hp).is_equal(100)
	assert_int(jugador.bloqueo).is_equal(0)
	assert_int(enemigo.hp).is_equal(50)


func test_robo_de_vida_no_supera_vida_maxima() -> void:
	enemigo.hp = 85
	enemigo.activar_habilidad()

	await manager._ejecutar_accion_enemigo(enemigo)

	assert_int(jugador.hp).is_equal(80)
	assert_int(enemigo.hp).is_equal(90)


func test_inmunidad_impide_robo_de_vida() -> void:
	jugador.inmune = true
	enemigo.activar_habilidad()

	await manager._ejecutar_accion_enemigo(enemigo)

	assert_int(jugador.hp).is_equal(100)
	assert_int(enemigo.hp).is_equal(40)


func test_no_roba_vida_tras_expirar_habilidad() -> void:
	enemigo.activar_habilidad()

	for i in range(enemigo.duracion_turnos):
		enemigo.procesar_estados()

	await manager._ejecutar_accion_enemigo(enemigo)

	assert_bool(enemigo.robo_vida).is_false()
	assert_int(jugador.hp).is_equal(80)
	assert_int(enemigo.hp).is_equal(40)


# ============================================================
# DEFENSA
# ============================================================

func test_enemigo_gana_bloqueo_al_defenderse() -> void:
	enemigo.intencion_actual.tipo = IntentData.Tipo.DEFENDER
	enemigo.intencion_actual.valor = 5

	await manager._ejecutar_accion_enemigo(enemigo)

	assert_int(enemigo.bloqueo).is_equal(5)
	assert_int(jugador.hp).is_equal(100)
