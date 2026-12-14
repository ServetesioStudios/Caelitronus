
extends GdUnitTestSuite

const AUTOCURACION = preload(
	"res://Scripts/enemigos/enemigo_autocuracion_por_contador.gd"
)

const CURACION_UMBRAL = preload(
	"res://Scripts/enemigos/enemigo_curacion_por_umbral.gd"
)

const ROBO_VIDA = preload(
	"res://Scripts/enemigos/enemigo_robo_vida_temporal.gd"
)

const PADRE_ESPINA = preload(
	"res://Scripts/enemigos/boss_padre_espina.gd"
)


# ============================================================
# ENTIDADES DE PRUEBA
# ============================================================

func _crear_lazaro():
	var enemigo = auto_free(AUTOCURACION.new())

	enemigo.max_hp = 70
	enemigo.hp = 70
	enemigo.daño = 10
	enemigo.fe = 12
	enemigo.incremento_por_ataque = 6
	enemigo.porcentaje_curacion = 1.0

	return enemigo


func _crear_eirene():
	var enemigo = auto_free(AUTOCURACION.new())

	enemigo.max_hp = 120
	enemigo.hp = 120
	enemigo.daño = 20
	enemigo.fe = 20
	enemigo.incremento_por_ataque = 6
	enemigo.porcentaje_curacion = 1.0

	return enemigo


func _crear_sagrado():
	var enemigo = auto_free(CURACION_UMBRAL.new())

	enemigo.max_hp = 70
	enemigo.hp = 70
	enemigo.daño = 15
	enemigo.umbral_hp_porcentaje = 0.45
	enemigo.porcentaje_curacion = 0.15
	enemigo.bonus_defensa_habilidad = 1.3
	enemigo.duracion_turnos = 3

	return enemigo


func _crear_oscuro():
	var enemigo = auto_free(ROBO_VIDA.new())

	enemigo.max_hp = 90
	enemigo.hp = 90
	enemigo.daño = 10
	enemigo.fe = 12
	enemigo.bonus_daño_habilidad = 1.25
	enemigo.duracion_turnos = 3
	enemigo.turnos_cooldown = 5
	enemigo.porcentaje_robo_vida = 0.5

	return enemigo


func _crear_padre_espina() -> Boss:
	var nodo := Node2D.new()
	nodo.set_script(PADRE_ESPINA)

	var enemigo: Boss = auto_free(nodo)

	enemigo.max_hp = 300
	enemigo.hp = 300
	enemigo.daño = 12
	enemigo.fe = 28

	enemigo.cooldown_turnos = 3
	enemigo.duracion_buff_turnos = 2
	enemigo.bonus_daño_habilidad = 1.3
	enemigo.veneno_aplicado = 3
	enemigo.umbral_fase_desesperacion = 0.25
	enemigo.bonus_daño_fase_desesperacion = 1.2

	return enemigo


# ============================================================
# MONAGUILLO LÁZARO
# ============================================================

func test_lazaro_no_cura_antes_del_umbral() -> void:
	var enemigo = _crear_lazaro()

	enemigo.al_atacar()
	enemigo.decidir_intencion()

	assert_int(enemigo.contador).is_equal(6)

	assert_bool(
		enemigo.intencion_actual.tipo == IntentData.Tipo.HABILIDAD
	).is_false()


func test_lazaro_activa_habilidad_al_alcanzar_umbral() -> void:
	var enemigo = _crear_lazaro()

	enemigo.al_atacar()
	enemigo.al_atacar()
	enemigo.decidir_intencion()

	assert_int(enemigo.contador).is_equal(12)

	assert_int(enemigo.intencion_actual.tipo).is_equal(
		IntentData.Tipo.HABILIDAD
	)

	assert_int(enemigo.intencion_actual.valor).is_equal(12)


func test_lazaro_contador_no_supera_fe() -> void:
	var enemigo = _crear_lazaro()

	for i in range(10):
		enemigo.al_atacar()

	assert_int(enemigo.contador).is_equal(12)


func test_lazaro_curacion_reinicia_contador() -> void:
	var enemigo = _crear_lazaro()
	enemigo.hp = 30
	enemigo.contador = 12

	enemigo.activar_habilidad()

	assert_int(enemigo.hp).is_equal(42)
	assert_int(enemigo.contador).is_equal(0)


func test_lazaro_curacion_no_supera_vida_maxima() -> void:
	var enemigo = _crear_lazaro()
	enemigo.hp = 65
	enemigo.contador = 12

	enemigo.activar_habilidad()

	assert_int(enemigo.hp).is_equal(70)


# ============================================================
# EIRENE
# ============================================================

func test_eirene_requiere_cuatro_ataques_para_curarse() -> void:
	var enemigo = _crear_eirene()

	for i in range(3):
		enemigo.al_atacar()

	enemigo.decidir_intencion()

	assert_int(enemigo.contador).is_equal(18)

	assert_bool(
		enemigo.intencion_actual.tipo == IntentData.Tipo.HABILIDAD
	).is_false()

	enemigo.al_atacar()
	enemigo.decidir_intencion()

	assert_int(enemigo.contador).is_equal(20)

	assert_int(enemigo.intencion_actual.tipo).is_equal(
		IntentData.Tipo.HABILIDAD
	)


func test_eirene_recupera_vida_segun_fe() -> void:
	var enemigo = _crear_eirene()
	enemigo.hp = 60
	enemigo.contador = 20

	enemigo.activar_habilidad()

	assert_int(enemigo.hp).is_equal(80)
	assert_int(enemigo.contador).is_equal(0)


# ============================================================
# MONAGUILLO SAGRADO
# ============================================================

func test_sagrado_no_cura_por_encima_del_umbral() -> void:
	var enemigo = _crear_sagrado()
	enemigo.hp = 32

	enemigo.decidir_intencion()

	assert_bool(
		enemigo.intencion_actual.tipo == IntentData.Tipo.HABILIDAD
	).is_false()


func test_sagrado_cura_por_debajo_del_umbral() -> void:
	var enemigo = _crear_sagrado()
	enemigo.hp = 31

	enemigo.decidir_intencion()

	assert_int(enemigo.intencion_actual.tipo).is_equal(
		IntentData.Tipo.HABILIDAD
	)

	assert_int(enemigo.intencion_actual.valor).is_equal(10)


func test_sagrado_no_cura_exactamente_en_el_umbral() -> void:
	var enemigo = _crear_sagrado()
	enemigo.max_hp = 100
	enemigo.hp = 45

	enemigo.decidir_intencion()

	assert_bool(
		enemigo.intencion_actual.tipo == IntentData.Tipo.HABILIDAD
	).is_false()


func test_sagrado_curacion_y_bloqueo_temporal() -> void:
	var enemigo = _crear_sagrado()
	enemigo.hp = 10

	enemigo.activar_habilidad()

	assert_int(enemigo.hp).is_equal(20)
	assert_float(enemigo.bonus_defensa).is_equal(1.3)
	assert_int(enemigo.turnos_restantes_buff).is_equal(3)

	enemigo.decidir_intencion()

	assert_bool(
		enemigo.intencion_actual.tipo == IntentData.Tipo.HABILIDAD
	).is_false()


func test_sagrado_recupera_habilidad_al_expirar_buff() -> void:
	var enemigo = _crear_sagrado()
	enemigo.hp = 10

	enemigo.activar_habilidad()

	for i in range(2):
		enemigo.procesar_estados()

	enemigo.decidir_intencion()

	assert_int(enemigo.turnos_restantes_buff).is_equal(1)

	assert_bool(
		enemigo.intencion_actual.tipo == IntentData.Tipo.HABILIDAD
	).is_false()

	enemigo.procesar_estados()
	enemigo.decidir_intencion()

	assert_int(enemigo.turnos_restantes_buff).is_equal(0)
	assert_float(enemigo.bonus_defensa).is_equal(1.0)

	assert_int(enemigo.intencion_actual.tipo).is_equal(
		IntentData.Tipo.HABILIDAD
	)


# ============================================================
# MONAGUILLO OSCURO
# ============================================================

func test_oscuro_comienza_con_intencion_de_habilidad() -> void:
	var enemigo = _crear_oscuro()

	enemigo.decidir_intencion()

	assert_int(enemigo.intencion_actual.tipo).is_equal(
		IntentData.Tipo.HABILIDAD
	)


func test_oscuro_activa_robo_de_vida() -> void:
	var enemigo = _crear_oscuro()

	enemigo.activar_habilidad()

	assert_bool(enemigo.robo_vida).is_true()
	assert_float(enemigo.bonus_daño).is_equal(1.25)
	assert_int(enemigo.turnos_restantes_buff).is_equal(3)
	assert_int(enemigo.turnos_restantes_cooldown).is_equal(5)

	enemigo.decidir_intencion()

	assert_int(enemigo.intencion_actual.tipo).is_equal(
		IntentData.Tipo.ATACAR
	)


func test_oscuro_robo_de_vida_expira_antes_del_cooldown() -> void:
	var enemigo = _crear_oscuro()

	enemigo.activar_habilidad()

	for i in range(2):
		enemigo.procesar_estados()

	assert_bool(enemigo.robo_vida).is_true()

	enemigo.procesar_estados()

	assert_bool(enemigo.robo_vida).is_false()
	assert_float(enemigo.bonus_daño).is_equal(1.0)
	assert_int(enemigo.turnos_restantes_buff).is_equal(0)
	assert_int(enemigo.turnos_restantes_cooldown).is_equal(2)


func test_oscuro_recupera_habilidad_tras_cooldown() -> void:
	var enemigo = _crear_oscuro()

	enemigo.activar_habilidad()

	for i in range(5):
		enemigo.procesar_estados()

	enemigo.decidir_intencion()

	assert_int(enemigo.turnos_restantes_cooldown).is_equal(0)

	assert_int(enemigo.intencion_actual.tipo).is_equal(
		IntentData.Tipo.HABILIDAD
	)


# ============================================================
# PADRE ESPINA
# ============================================================

func test_padre_espina_intencion_inicial() -> void:
	var enemigo := _crear_padre_espina()

	enemigo.decidir_intencion()

	assert_int(enemigo.intencion_actual.tipo).is_equal(
		IntentData.Tipo.HABILIDAD
	)

	assert_int(enemigo.intencion_actual.valor).is_equal(3)


func test_padre_espina_activa_bonificacion() -> void:
	var enemigo := _crear_padre_espina()

	enemigo.activar_habilidad()

	assert_float(enemigo.bonus_daño).is_equal(1.3)
	assert_int(enemigo.turnos_restantes_buff).is_equal(2)
	assert_int(enemigo.turnos_restantes_cooldown).is_equal(3)


func test_padre_espina_aplica_veneno() -> void:
	var enemigo := _crear_padre_espina()
	var objetivo: CombatEntity = auto_free(CombatEntity.new())

	enemigo.aplicar_efecto_habilidad_a_objetivo(objetivo)

	assert_int(
		objetivo.estados.get(
			CombatEntity.TipoEstado.VENENO, 0
		)
	).is_equal(3)


func test_padre_espina_expiracion_y_cooldown() -> void:
	var enemigo := _crear_padre_espina()

	enemigo.activar_habilidad()
	enemigo.procesar_estados()

	assert_float(enemigo.bonus_daño).is_equal(1.3)

	enemigo.procesar_estados()

	assert_float(enemigo.bonus_daño).is_equal(1.0)
	assert_int(enemigo.turnos_restantes_cooldown).is_equal(1)

	enemigo.decidir_intencion()

	assert_bool(
		enemigo.intencion_actual.tipo == IntentData.Tipo.HABILIDAD
	).is_false()

	enemigo.procesar_estados()
	enemigo.decidir_intencion()

	assert_int(enemigo.intencion_actual.tipo).is_equal(
		IntentData.Tipo.HABILIDAD
	)


func test_padre_espina_fase_desesperacion() -> void:
	var enemigo := _crear_padre_espina()

	enemigo.hp = 76
	enemigo.procesar_estados()

	assert_bool(enemigo.fase_desesperacion).is_false()

	enemigo.hp = 75
	enemigo.procesar_estados()

	assert_bool(enemigo.fase_desesperacion).is_true()
	assert_float(enemigo.bonus_daño).is_equal(1.2)

	# No debe acumular la bonificación cada turno.
	enemigo.procesar_estados()

	assert_float(enemigo.bonus_daño).is_equal(1.2)


func test_sagrado_bonus_defensa_modifica_escudo() -> void:
	var enemigo = _crear_sagrado()
	enemigo.hp = 10
	enemigo.bloqueo = 0

	enemigo.activar_habilidad()

	enemigo.ganar_bloqueo(10)

	assert_int(enemigo.bloqueo).is_equal(13)

	for i in range(3):
		enemigo.procesar_estados()

	# La bonificación expiró.
	assert_float(enemigo.bonus_defensa).is_equal(1.0)

	# El escudo obtenido anteriormente se conserva.
	assert_int(enemigo.bloqueo).is_equal(13)

	enemigo.ganar_bloqueo(10)

	assert_int(enemigo.bloqueo).is_equal(23)
