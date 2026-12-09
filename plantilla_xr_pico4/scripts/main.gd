extends Node3D
## Escena principal de la plantilla.
##
## Aquí podéis poner la lógica general del juego (puntuación, tiempo,
## cambiar de nivel...). Los puzzles están en Mundo/Cadena: cada uno es una
## escena heredada de escenas/puzzles/puzzle_base.tscn y la cadena los coloca
## uno detrás de otro. La parte de arrancar la realidad virtual ya la
## hace el nodo StartXR (de XR Tools), no hace falta tocarla.


func _ready() -> void:
	# Renderizado foveado: la zona central de cada ojo se dibuja a máxima
	# resolución y los bordes a menos. En las Pico 4 da bastantes FPS gratis.
	# (El nivel se ajusta en Proyecto > Configuración > XR > OpenXR.)
	get_viewport().vrs_mode = Viewport.VRS_XR


func _on_start_xr_xr_started() -> void:
	print("Plantilla XR: gafas listas, ¡a jugar!")


func _on_zona_salida_jugador_entro() -> void:
	# Ejemplo de cambiar un cartel desde código: basta con cambiar su "texto".
	var cartel: Cartel = $Mundo/Cadena/Final/CartelSalida
	cartel.texto = "¡HAS ESCAPADO!"
	cartel.color_fondo = Color(0.85, 0.6, 0.05)
