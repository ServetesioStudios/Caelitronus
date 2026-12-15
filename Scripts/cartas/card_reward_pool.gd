
class_name CardRewardPool
extends RefCounted

const CANTIDAD_OPCIONES: int = 3
const RUTA_CARTAS_NORMALES: String = "res://Data/cartas/normales"

var cartas: Array[CardData] = []


# ============================================================
# CARGA DEL CATÁLOGO
# ============================================================

func cargar_catalogo(ruta: String) -> void:
	cartas.clear()
	_cargar_cartas_recursivamente(ruta)


func _cargar_cartas_recursivamente(ruta: String) -> void:
	for entrada in ResourceLoader.list_directory(ruta):
		var ruta_completa := ruta.path_join(entrada)

		# Explorar las subcarpetas.
		if entrada.ends_with("/"):
			_cargar_cartas_recursivamente(ruta_completa)
			continue

		# Ignorar archivos que no sean recursos de texto.
		if not entrada.ends_with(".tres"):
			continue

		var carta := load(ruta_completa) as CardData

		# Añadir únicamente cartas válidas y diferentes.
		if carta != null and not cartas.has(carta):
			cartas.append(carta)


# ============================================================
# GENERACIÓN DE RECOMPENSAS
# ============================================================

func generar_opciones() -> Array[CardData]:
	var disponibles := _obtener_cartas_disponibles()

	return _seleccionar_opciones(disponibles)


# ============================================================
# CAMBIO DE RECOMPENSA
# ============================================================

func puede_cambiar_recompensa(
	opciones_actuales: Array[CardData]) -> bool:

	var disponibles := _obtener_cartas_disponibles(
		opciones_actuales)

	return disponibles.size() >= CANTIDAD_OPCIONES


func generar_cambio(
	opciones_actuales: Array[CardData]) -> Array[CardData]:

	var disponibles := _obtener_cartas_disponibles(
		opciones_actuales)

	# El cambio requiere tres cartas completamente nuevas.
	if disponibles.size() < CANTIDAD_OPCIONES:
		return []

	return _seleccionar_opciones(disponibles)


# ============================================================
# FUNCIONES AUXILIARES
# ============================================================

func _obtener_cartas_disponibles(
	excluidas: Array[CardData] = []) -> Array[CardData]:

	var disponibles: Array[CardData] = []

	for carta in cartas:
		# Ignorar recursos nulos.
		if carta == null:
			continue

		# Ignorar cartas excluidas de la generación.
		if excluidas.has(carta):
			continue

		# Evitar duplicados dentro del catálogo disponible.
		if disponibles.has(carta):
			continue

		disponibles.append(carta)

	return disponibles


func _seleccionar_opciones(
	disponibles: Array[CardData]) -> Array[CardData]:

	# Mezclar las referencias sin modificar el catálogo original.
	disponibles.shuffle()

	# Limitar la recompensa a la cantidad disponible.
	disponibles.resize(
		mini(CANTIDAD_OPCIONES, disponibles.size())
	)

	return disponibles
