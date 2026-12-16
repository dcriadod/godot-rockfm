extends Node3D
## Inicializa OpenXR para Pico 4 y ajusta opciones de confort y rendimiento.

## Frecuencia preferida. Las Pico 4 admiten 72 y 90 Hz; más Hz = menos mareo, más carga.
const PREFERRED_REFRESH := 90.0

var xr_interface: OpenXRInterface


func _ready() -> void:
	xr_interface = XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr_interface and xr_interface.is_initialized():
		print("OpenXR inicializado")
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		xr_interface.session_begun.connect(_on_session_begun)
	else:
		push_warning("OpenXR no disponible: se ejecuta sin visor")
		Engine.physics_ticks_per_second = 72

	# Mostrar el récord sobre la mesa de armas
	var board := Label3D.new()
	board.text = "RÉCORD  %d puntos\nOla máx. %d   Bajas máx. %d" % [Game.best_score, Game.best_wave, Game.best_kills]
	board.font_size = 64
	board.pixel_size = 0.0008
	board.outline_size = 12
	board.modulate = Color(1, 0.85, 0.35)
	# Tumbado en el borde de la mesa e inclinado hacia el jugador, sin tapar la vista.
	board.position = Vector3(0, 0.95, -1.3)
	board.rotation.x = deg_to_rad(-55)
	add_child(board)


func _on_session_begun() -> void:
	var rate := xr_interface.display_refresh_rate
	var available := xr_interface.get_available_display_refresh_rates()
	if PREFERRED_REFRESH in available:
		xr_interface.display_refresh_rate = PREFERRED_REFRESH
		rate = PREFERRED_REFRESH
	elif available.size() > 0:
		rate = available.max()
		xr_interface.display_refresh_rate = rate
	if rate <= 0.0:
		rate = 72.0
	# La física al mismo ritmo que la pantalla evita tirones (que también marean).
	Engine.physics_ticks_per_second = int(rate)
	print("Refresco: %d Hz" % rate)
