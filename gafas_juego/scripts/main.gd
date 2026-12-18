extends Node3D
## Escena principal del juego (basada en la plantilla XR del profesor).
##
## La parte de arrancar la realidad virtual la hace el nodo StartXR (de XR Tools):
## activa OpenXR, pide 90 Hz a las Pico 4 y pone la física al mismo ritmo que la
## pantalla (menos tirones = menos mareo). Aquí queda la lógica general del juego.


func _ready() -> void:
	# Renderizado foveado: la zona central de cada ojo se dibuja a máxima
	# resolución y los bordes a menos. En las Pico 4 da bastantes FPS gratis.
	# (El nivel se ajusta en Proyecto > Configuración > XR > OpenXR.)
	get_viewport().vrs_mode = Viewport.VRS_XR

	# Mostrar el récord sobre el muro del fondo, por encima de la acción.
	var board := Label3D.new()
	board.text = "RÉCORD  %d puntos\nOla máx. %d   Bajas máx. %d" % [Game.best_score, Game.best_wave, Game.best_kills]
	board.font_size = 64
	board.pixel_size = 0.006
	board.outline_size = 12
	board.modulate = Color(1, 0.85, 0.35)
	board.position = Vector3(0, 4.6, -12.1)  # delante de la columna del fondo
	add_child(board)


func _on_start_xr_xr_started() -> void:
	print("Gafas listas: ¡a la arena! (%d Hz de física)" % Engine.physics_ticks_per_second)


func _on_start_xr_failed() -> void:
	# Sin gafas (en el PC) se ve en modo normal.
	push_warning("OpenXR no disponible: se ejecuta sin visor")
	Engine.physics_ticks_per_second = 72
