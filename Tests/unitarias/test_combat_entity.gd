
extends GdUnitTestSuite

var entidad: CombatEntity


func before_test() -> void:
	entidad = auto_free(CombatEntity.new())
	entidad.max_hp = 100
	entidad.hp = 100
	entidad.bloqueo = 0


# ============================================================
# ESTADÍSTICAS
# ============================================================

func test_aplicar_stats() -> void:
	var stats := Stats.new()
	stats.max_hp = 80
	stats.daño = 12
	stats.defensa = 5
	stats.esquive = 8
	stats.velocidad = 10
	stats.fe = 6
	stats.poder = 9

	entidad.aplicar_stats(stats)

	assert_int(entidad.max_hp).is_equal(80)
	assert_int(entidad.hp).is_equal(80)
	assert_int(entidad.daño).is_equal(12)
	assert_int(entidad.defensa).is_equal(5)
	assert_int(entidad.esquive).is_equal(8)
	assert_int(entidad.velocidad).is_equal(10)
	assert_int(entidad.fe).is_equal(6)
	assert_int(entidad.poder).is_equal(9)


# ============================================================
# DAÑO Y BLOQUEO
# ============================================================

func test_recibir_daño_directo() -> void:
	entidad.recibir_daño(20)

	assert_int(entidad.hp).is_equal(80)


func test_bloqueo_absorbe_daño_parcial() -> void:
	entidad.bloqueo = 10

	entidad.recibir_daño(20)

	assert_int(entidad.hp).is_equal(90)
	assert_int(entidad.bloqueo).is_equal(0)


func test_bloqueo_absorbe_daño_completo() -> void:
	entidad.bloqueo = 30

	entidad.recibir_daño(20)

	assert_int(entidad.hp).is_equal(100)
	assert_int(entidad.bloqueo).is_equal(10)


func test_daño_ignora_bloqueo() -> void:
	entidad.bloqueo = 30

	entidad.recibir_daño(20, true)

	assert_int(entidad.hp).is_equal(80)
	assert_int(entidad.bloqueo).is_equal(30)


func test_daño_letal_no_deja_vida_negativa() -> void:
	entidad.recibir_daño(150)

	assert_int(entidad.hp).is_equal(0)


func test_registrar_daño_recibido() -> void:
	entidad.recibir_daño(10)

	assert_bool(entidad.recibio_daño).is_true()


# ============================================================
# INMUNIDAD
# ============================================================

func test_inmunidad_impide_daño() -> void:
	entidad.inmune = true
	entidad.bloqueo = 30

	entidad.recibir_daño(20)

	assert_int(entidad.hp).is_equal(100)
	assert_int(entidad.bloqueo).is_equal(30)
	assert_bool(entidad.recibio_daño).is_false()


# ============================================================
# REDUCCIÓN DEL PRÓXIMO ATAQUE
# ============================================================

func test_reducir_proximo_ataque() -> void:
	entidad.reduccion_proximo_ataque = 10

	entidad.recibir_daño(25, false, true)

	assert_int(entidad.hp).is_equal(85)
	assert_int(entidad.reduccion_proximo_ataque).is_equal(0)


func test_reduccion_se_consume_una_sola_vez() -> void:
	entidad.reduccion_proximo_ataque = 10

	entidad.recibir_daño(20, false, true)
	entidad.recibir_daño(20, false, true)

	assert_int(entidad.hp).is_equal(70)


func test_reduccion_no_se_consume_con_daño_no_ataque() -> void:
	entidad.reduccion_proximo_ataque = 10

	entidad.recibir_daño(20, false, false)

	assert_int(entidad.hp).is_equal(80)
	assert_int(entidad.reduccion_proximo_ataque).is_equal(10)


func test_reduccion_se_aplica_antes_del_bloqueo() -> void:
	entidad.reduccion_proximo_ataque = 5
	entidad.bloqueo = 10

	entidad.recibir_daño(20, false, true)

	assert_int(entidad.hp).is_equal(95)
	assert_int(entidad.bloqueo).is_equal(0)
	assert_int(entidad.reduccion_proximo_ataque).is_equal(0)


# ============================================================
# SACRIFICIO DE VIDA
# ============================================================

func test_sacrificar_vida() -> void:
	entidad.sacrificar_vida(20)

	assert_int(entidad.hp).is_equal(80)


func test_sacrificio_ignora_bloqueo() -> void:
	entidad.bloqueo = 30

	entidad.sacrificar_vida(20)

	assert_int(entidad.hp).is_equal(80)
	assert_int(entidad.bloqueo).is_equal(30)


func test_sacrificio_ignora_inmunidad() -> void:
	entidad.inmune = true

	entidad.sacrificar_vida(20)

	assert_int(entidad.hp).is_equal(80)


func test_sacrificio_puede_ser_letal() -> void:
	entidad.hp = 4

	entidad.sacrificar_vida(10)

	assert_int(entidad.hp).is_equal(0)


func test_rechazar_sacrificio_negativo() -> void:
	entidad.sacrificar_vida(-10)

	assert_int(entidad.hp).is_equal(100)


# ============================================================
# ESTADOS
# ============================================================

func test_acumular_estado() -> void:
	entidad.aplicar_estado(
		CombatEntity.TipoEstado.VENENO, 3
	)

	entidad.aplicar_estado(
		CombatEntity.TipoEstado.VENENO, 2
	)

	assert_int(
		entidad.estados[CombatEntity.TipoEstado.VENENO]
	).is_equal(5)


func test_sangrado_ignora_bloqueo() -> void:
	entidad.bloqueo = 10

	entidad.aplicar_estado(
		CombatEntity.TipoEstado.SANGRADO, 5
	)

	entidad.procesar_estados()

	assert_int(entidad.hp).is_equal(95)
	assert_int(entidad.bloqueo).is_equal(10)

	assert_int(
		entidad.estados[CombatEntity.TipoEstado.SANGRADO]
	).is_equal(4)


func test_veneno_es_absorbido_por_bloqueo() -> void:
	entidad.bloqueo = 3

	entidad.aplicar_estado(
		CombatEntity.TipoEstado.VENENO, 5
	)

	entidad.procesar_estados()

	assert_int(entidad.hp).is_equal(98)
	assert_int(entidad.bloqueo).is_equal(0)

	assert_int(
		entidad.estados[CombatEntity.TipoEstado.VENENO]
	).is_equal(4)


func test_estado_expira() -> void:
	entidad.aplicar_estado(
		CombatEntity.TipoEstado.VENENO, 1
	)

	entidad.procesar_estados()

	assert_bool(
		entidad.tiene_estado(CombatEntity.TipoEstado.VENENO)
	).is_false()


func test_procesar_ambos_estados() -> void:
	entidad.aplicar_estado(
		CombatEntity.TipoEstado.SANGRADO, 5
	)

	entidad.aplicar_estado(
		CombatEntity.TipoEstado.VENENO, 3
	)

	entidad.procesar_estados()

	assert_int(entidad.hp).is_equal(92)


# ============================================================
# ESQUIVE
# ============================================================

func test_esquive_efectivo() -> void:
	entidad.esquive = 10
	entidad.esquive_buff_valor = 15

	assert_int(entidad.esquive_efectivo()).is_equal(25)


func test_expiracion_buff_esquive() -> void:
	entidad.esquive = 10
	entidad.esquive_buff_valor = 15
	entidad.esquive_buff_turnos = 2

	entidad.procesar_estados()

	assert_int(entidad.esquive_buff_turnos).is_equal(1)
	assert_int(entidad.esquive_efectivo()).is_equal(25)

	entidad.procesar_estados()

	assert_int(entidad.esquive_buff_turnos).is_equal(0)
	assert_int(entidad.esquive_efectivo()).is_equal(10)


func test_daño_absorbido_por_bloqueo_se_registra() -> void:
	entidad.bloqueo = 20

	entidad.recibir_daño(10)

	assert_int(entidad.hp).is_equal(100)
	assert_int(entidad.bloqueo).is_equal(10)
	assert_bool(entidad.recibio_daño).is_true()


func test_reduccion_completa_no_registra_daño() -> void:
	entidad.reduccion_proximo_ataque = 10

	entidad.recibir_daño(5, false, true)

	assert_int(entidad.hp).is_equal(100)
	assert_int(entidad.reduccion_proximo_ataque).is_equal(0)
	assert_bool(entidad.recibio_daño).is_false()


func test_sacrificio_no_registra_daño_recibido() -> void:
	entidad.sacrificar_vida(4)

	assert_int(entidad.hp).is_equal(96)
	assert_bool(entidad.recibio_daño).is_false()


func test_bonus_defensa_no_genera_escudo_negativo() -> void:
	entidad.bloqueo = 10
	entidad.bonus_defensa = -0.5

	entidad.ganar_bloqueo(20)

	assert_int(entidad.bloqueo).is_equal(10)
