extends Node3D
## Escena principal de la plantilla.
##
## Aquí podéis poner la lógica general del juego (puntuación, tiempo,
## cambiar de nivel...). La parte de arrancar la realidad virtual ya la
## hace el nodo StartXR (de XR Tools), no hace falta tocarla.


func _ready() -> void:
	# Renderizado foveado: la zona central de cada ojo se dibuja a máxima
	# resolución y los bordes a menos. En las Pico 4 da bastantes FPS gratis.
	# (El nivel se ajusta en Proyecto > Configuración > XR > OpenXR.)
	get_viewport().vrs_mode = Viewport.VRS_XR


func _on_start_xr_xr_started() -> void:
	print("Plantilla XR: gafas listas, ¡a jugar!")


func _on_puzzle_cubos_resuelto() -> void:
	# Todas las cajas en su sitio: se enciende el botón ABRIR.
	$Mundo/Escape/Boton.activo = true
	var cartel: Cartel = $Mundo/Escape/CartelBoton
	cartel.texto = "¡Correcto! Pulsa ABRIR con el dedo"
	cartel.color_fondo = Color(0.1, 0.45, 0.15)


func _on_puzzle_cubos_deshecho() -> void:
	# Si quitan una caja, el botón se vuelve a apagar.
	$Mundo/Escape/Boton.activo = false
	var cartel: Cartel = $Mundo/Escape/CartelBoton
	cartel.texto = "Resuelve el puzzle de las cajas para activar el botón"
	cartel.color_fondo = Color(0.15, 0.25, 0.45)


func _on_zona_salida_jugador_entro() -> void:
	# Ejemplo de cambiar un cartel desde código: basta con cambiar su "texto".
	var cartel: Cartel = $Mundo/Escape/CartelSalida
	cartel.texto = "¡HAS ESCAPADO!"
	cartel.color_fondo = Color(0.85, 0.6, 0.05)
