
extends GdUnitTestSuite

var fuente: Player
var objetivo: CombatEntity


func before_test() -> void:
	fuente = auto_free(Player.new())
	fuente.max_hp = 100
	fuente.hp = 100
	fuente.bloqueo = 0

	objetivo = auto_free(CombatEntity.new())
	objetivo.max_hp = 100
	objetivo.hp = 100
	objetivo.bloqueo = 0


# ============================================================
# DAÑO DIRECTO
# ============================================================

func test_daño_directo() -> void:
	var efecto := DamageEffectData.new()
	efecto.cantidad = 15

	efecto.aplicar(fuente, objetivo)

	assert_int(objetivo.hp).is_equal(85)
	assert_int(fuente.hp).is_equal(100)


func test_daño_respeta_bloqueo() -> void:
	var efecto := DamageEffectData.new()
	efecto.cantidad = 15
	efecto.ignora_bloqueo = false

	objetivo.bloqueo = 10

	efecto.aplicar(fuente, objetivo)

	assert_int(objetivo.hp).is_equal(95)
	assert_int(objetivo.bloqueo).is_equal(0)


func test_daño_ignora_bloqueo() -> void:
	var efecto := DamageEffectData.new()
	efecto.cantidad = 15
	efecto.ignora_bloqueo = true

	objetivo.bloqueo = 10

	efecto.aplicar(fuente, objetivo)

	assert_int(objetivo.hp).is_equal(85)
	assert_int(objetivo.bloqueo).is_equal(10)


func test_daño_respeta_inmunidad() -> void:
	var efecto := DamageEffectData.new()
	efecto.cantidad = 15
	efecto.ignora_bloqueo = true

	objetivo.inmune = true

	efecto.aplicar(fuente, objetivo)

	assert_int(objetivo.hp).is_equal(100)


# ============================================================
# DAÑO CONDICIONAL
# ============================================================

func test_daño_condicional_vida_alta() -> void:
	var efecto := ConditionalDamageEffectData.new()
	efecto.dano_base = 6
	efecto.dano_adicional = 3
	efecto.umbral_vida = 0.5

	fuente.hp = 80

	efecto.aplicar(fuente, objetivo)

	assert_int(objetivo.hp).is_equal(94)


func test_daño_condicional_vida_baja() -> void:
	var efecto := ConditionalDamageEffectData.new()
	efecto.dano_base = 6
	efecto.dano_adicional = 3
	efecto.umbral_vida = 0.5

	fuente.hp = 49

	efecto.aplicar(fuente, objetivo)

	assert_int(objetivo.hp).is_equal(91)


func test_daño_condicional_exactamente_en_umbral() -> void:
	var efecto := ConditionalDamageEffectData.new()
	efecto.dano_base = 6
	efecto.dano_adicional = 3
	efecto.umbral_vida = 0.5

	fuente.hp = 50

	efecto.aplicar(fuente, objetivo)

	assert_int(objetivo.hp).is_equal(94)


func test_daño_condicional_ignora_bloqueo() -> void:
	var efecto := ConditionalDamageEffectData.new()
	efecto.dano_base = 6
	efecto.dano_adicional = 3
	efecto.umbral_vida = 0.5
	efecto.ignora_bloqueo = true

	fuente.hp = 30
	objetivo.bloqueo = 20

	efecto.aplicar(fuente, objetivo)

	assert_int(objetivo.hp).is_equal(91)
	assert_int(objetivo.bloqueo).is_equal(20)


# ============================================================
# BLOQUEO
# ============================================================

func test_bloqueo_se_aplica_a_fuente() -> void:
	var efecto := BlockEffectData.new()
	efecto.cantidad = 10

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.bloqueo).is_equal(10)
	assert_int(objetivo.bloqueo).is_equal(0)


func test_bloqueo_se_acumula() -> void:
	var efecto := BlockEffectData.new()
	efecto.cantidad = 10

	fuente.bloqueo = 5

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.bloqueo).is_equal(15)


func test_bloqueo_con_bonus_defensa() -> void:
	var efecto := BlockEffectData.new()
	efecto.cantidad = 10

	fuente.bonus_defensa = 1.5

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.bloqueo).is_equal(15)


func test_bloqueo_con_penalizacion_defensa() -> void:
	var efecto := BlockEffectData.new()
	efecto.cantidad = 10

	fuente.bonus_defensa = 0.5

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.bloqueo).is_equal(5)


func test_bonus_defensa_no_modifica_bloqueo_acumulado() -> void:
	var efecto := BlockEffectData.new()
	efecto.cantidad = 10

	fuente.bloqueo = 20
	fuente.bonus_defensa = 1.5

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.bloqueo).is_equal(35)


# ============================================================
# BLOQUEO CONDICIONAL
# ============================================================

func test_bloqueo_condicional_registra_bonus() -> void:
	var efecto := ConditionalBlockEffectData.new()
	efecto.cantidad = 8
	efecto.bonus_sin_daño = 3

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.bloqueo).is_equal(8)
	assert_int(fuente.bonus_escudo_pendiente).is_equal(3)
	assert_int(objetivo.bloqueo).is_equal(0)


func test_bloqueo_condicional_acumula_bonus() -> void:
	var efecto := ConditionalBlockEffectData.new()
	efecto.cantidad = 8
	efecto.bonus_sin_daño = 3

	efecto.aplicar(fuente, objetivo)
	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.bloqueo).is_equal(16)
	assert_int(fuente.bonus_escudo_pendiente).is_equal(6)


func test_bloqueo_condicional_con_bonus_defensa() -> void:
	var efecto := ConditionalBlockEffectData.new()
	efecto.cantidad = 8
	efecto.bonus_sin_daño = 3

	fuente.bonus_defensa = 1.5

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.bloqueo).is_equal(12)
	assert_int(fuente.bonus_escudo_pendiente).is_equal(3)

# ============================================================
# CURACIÓN
# ============================================================

func test_curacion_normal() -> void:
	var efecto := HealEffectData.new()
	efecto.cantidad = 10
	efecto.curacion_condicional = false
	efecto.curacion_adicional = 4

	fuente.hp = 30
	objetivo.hp = 50

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.hp).is_equal(40)
	assert_int(objetivo.hp).is_equal(50)


func test_curacion_no_supera_vida_maxima() -> void:
	var efecto := HealEffectData.new()
	efecto.cantidad = 10

	fuente.hp = 95

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.hp).is_equal(100)


func test_curacion_condicional_vida_baja() -> void:
	var efecto := HealEffectData.new()
	efecto.cantidad = 4
	efecto.curacion_condicional = true
	efecto.curacion_adicional = 4
	efecto.umbral_vida = 0.5

	fuente.hp = 30

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.hp).is_equal(38)


func test_curacion_condicional_vida_alta() -> void:
	var efecto := HealEffectData.new()
	efecto.cantidad = 4
	efecto.curacion_condicional = true
	efecto.curacion_adicional = 4
	efecto.umbral_vida = 0.5

	fuente.hp = 70

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.hp).is_equal(74)


func test_curacion_condicional_exactamente_en_umbral() -> void:
	var efecto := HealEffectData.new()
	efecto.cantidad = 4
	efecto.curacion_condicional = true
	efecto.curacion_adicional = 4
	efecto.umbral_vida = 0.5

	fuente.hp = 50

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.hp).is_equal(54)


func test_curacion_con_vida_maxima_invalida() -> void:
	var efecto := HealEffectData.new()
	efecto.cantidad = 10

	fuente.max_hp = 0
	fuente.hp = 0

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.hp).is_equal(0)


# ============================================================
# APLICACIÓN DE ESTADOS
# ============================================================

func test_aplicar_veneno_al_objetivo() -> void:
	var efecto := EstadoEffectData.new()
	efecto.tipo = CombatEntity.TipoEstado.VENENO
	efecto.cantidad = 3
	efecto.aplicar_a_uno_mismo = false

	efecto.aplicar(fuente, objetivo)

	assert_int(
		objetivo.estados.get(CombatEntity.TipoEstado.VENENO, 0)
	).is_equal(3)

	assert_bool(
		fuente.tiene_estado(CombatEntity.TipoEstado.VENENO)
	).is_false()


func test_aplicar_sangrado_a_fuente() -> void:
	var efecto := EstadoEffectData.new()
	efecto.tipo = CombatEntity.TipoEstado.SANGRADO
	efecto.cantidad = 4
	efecto.aplicar_a_uno_mismo = true

	efecto.aplicar(fuente, objetivo)

	assert_int(
		fuente.estados.get(CombatEntity.TipoEstado.SANGRADO, 0)
	).is_equal(4)

	assert_bool(
		objetivo.tiene_estado(CombatEntity.TipoEstado.SANGRADO)
	).is_false()


func test_acumular_estados_mediante_efectos() -> void:
	var efecto := EstadoEffectData.new()
	efecto.tipo = CombatEntity.TipoEstado.VENENO
	efecto.cantidad = 3
	efecto.aplicar_a_uno_mismo = false

	efecto.aplicar(fuente, objetivo)
	efecto.aplicar(fuente, objetivo)

	assert_int(
		objetivo.estados.get(CombatEntity.TipoEstado.VENENO, 0)
	).is_equal(6)

	assert_int(objetivo.hp).is_equal(100)


# ============================================================
# BONIFICACIÓN DE ESQUIVE
# ============================================================

func test_buff_esquive_a_fuente() -> void:
	var efecto := EsquiveBuffEffectData.new()
	efecto.cantidad = 15
	efecto.duracion_turnos = 3
	efecto.aplicar_a_uno_mismo = true

	fuente.esquive = 10

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.esquive_efectivo()).is_equal(25)
	assert_int(fuente.esquive_buff_turnos).is_equal(3)
	assert_int(objetivo.esquive_buff_valor).is_equal(0)


func test_buff_esquive_al_objetivo() -> void:
	var efecto := EsquiveBuffEffectData.new()
	efecto.cantidad = 15
	efecto.duracion_turnos = 3
	efecto.aplicar_a_uno_mismo = false

	efecto.aplicar(fuente, objetivo)

	assert_int(objetivo.esquive_buff_valor).is_equal(15)
	assert_int(objetivo.esquive_buff_turnos).is_equal(3)
	assert_int(fuente.esquive_buff_valor).is_equal(0)


func test_buff_esquive_reemplaza_anterior() -> void:
	var efecto := EsquiveBuffEffectData.new()
	efecto.cantidad = 15
	efecto.duracion_turnos = 3
	efecto.aplicar_a_uno_mismo = true

	fuente.esquive_buff_valor = 5
	fuente.esquive_buff_turnos = 1

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.esquive_buff_valor).is_equal(15)
	assert_int(fuente.esquive_buff_turnos).is_equal(3)


# ============================================================
# REDUCCIÓN DEL PRÓXIMO ATAQUE
# ============================================================

func test_efecto_otorga_bloqueo_y_reduccion() -> void:
	var efecto := NextAttackReductionEffectData.new()
	efecto.cantidad_escudo = 15
	efecto.reduccion_ataque = 3

	fuente.bloqueo = 5

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.bloqueo).is_equal(20)
	assert_int(fuente.reduccion_proximo_ataque).is_equal(3)
	assert_int(objetivo.bloqueo).is_equal(0)
	assert_int(objetivo.reduccion_proximo_ataque).is_equal(0)


func test_reduccion_reemplaza_proteccion_anterior() -> void:
	var efecto := NextAttackReductionEffectData.new()
	efecto.cantidad_escudo = 15
	efecto.reduccion_ataque = 3

	fuente.reduccion_proximo_ataque = 2

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.reduccion_proximo_ataque).is_equal(3)


func test_reduccion_protege_del_proximo_ataque() -> void:
	var efecto := NextAttackReductionEffectData.new()
	efecto.cantidad_escudo = 15
	efecto.reduccion_ataque = 3

	efecto.aplicar(fuente, objetivo)

	fuente.recibir_daño(20, false, true)

	assert_int(fuente.hp).is_equal(98)
	assert_int(fuente.bloqueo).is_equal(0)
	assert_int(fuente.reduccion_proximo_ataque).is_equal(0)

	fuente.recibir_daño(20, false, true)

	assert_int(fuente.hp).is_equal(78)

func test_reduccion_ataque_con_bonus_defensa() -> void:
	var efecto := NextAttackReductionEffectData.new()
	efecto.cantidad_escudo = 15
	efecto.reduccion_ataque = 3

	fuente.bonus_defensa = 1.5

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.bloqueo).is_equal(22)
	assert_int(fuente.reduccion_proximo_ataque).is_equal(3)
	
# ============================================================
# SACRIFICIO DE VIDA
# ============================================================

func test_sacrificio_afecta_solo_a_fuente() -> void:
	var efecto := SacrificeHealthEffectData.new()
	efecto.cantidad = 4

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.hp).is_equal(96)
	assert_int(objetivo.hp).is_equal(100)


func test_sacrificio_ignora_bloqueo_e_inmunidad() -> void:
	var efecto := SacrificeHealthEffectData.new()
	efecto.cantidad = 4

	fuente.bloqueo = 20
	fuente.inmune = true

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.hp).is_equal(96)
	assert_int(fuente.bloqueo).is_equal(20)


func test_sacrificio_puede_matar_al_jugador() -> void:
	var efecto := SacrificeHealthEffectData.new()
	efecto.cantidad = 4

	fuente.hp = 4

	efecto.aplicar(fuente, objetivo)

	assert_int(fuente.hp).is_equal(0)
	assert_int(objetivo.hp).is_equal(100)
