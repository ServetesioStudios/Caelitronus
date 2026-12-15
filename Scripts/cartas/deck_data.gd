class_name DeckData
extends Resource

## Key: carta que se añadirá al mazo.
## Value: cantidad de copias de esa carta.
@export var cartas: Dictionary[CardData, int] = {}


# ============================================================
# GENERACIÓN DEL MAZO
# ============================================================

func crear_mazo() -> Array[CardData]:
	var mazo: Array[CardData] = []

	for carta in cartas:
		var cantidad: int = cartas[carta]

		if carta == null or cantidad < 1:
			return []

		for i in range(cantidad):
			mazo.append(carta)

	return mazo
