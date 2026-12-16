class_name Gun
extends XRToolsPickable
## Fusil arcade. Gatillo: disparar. Botón A/X o B/Y: recargar.

@export var damage := 34.0
@export var fire_interval := 0.12
@export var magazine_size := 30
@export var reload_time := 1.4
@export var automatic := true
@export var spread_degrees := 1.2
@export var max_range := 80.0

@onready var muzzle: Marker3D = $Muzzle
@onready var sight: Marker3D = $Sight
@onready var flash: MeshInstance3D = $Muzzle/Flash
@onready var flash_light: OmniLight3D = $Muzzle/FlashLight
@onready var ammo_label: Label3D = $AmmoLabel

var ammo := 30
var _trigger := false
var _cooldown := 0.0
var _reloading := false
var _home: Transform3D
var _controller: XRController3D


func _ready() -> void:
	super()
	ammo = magazine_size
	_home = global_transform
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1, 0.75, 0.3)
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fm.albedo_texture = _flash_texture()
	flash.material_override = fm
	flash.visible = false
	flash_light.visible = false
	picked_up.connect(_on_picked)
	dropped.connect(_on_dropped)
	action_pressed.connect(func(_p) -> void: _trigger = true)
	action_released.connect(func(_p) -> void: _trigger = false)
	_update_label()


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if global_position.y < -2.0:
		_respawn()
	if not is_picked_up():
		_trigger = false
		return
	if _trigger and _cooldown <= 0.0 and not _reloading:
		_shoot()
		if not automatic:
			_trigger = false


func _on_picked(_p) -> void:
	_controller = get_picked_up_by_controller()
	if _controller and not _controller.button_pressed.is_connected(_on_button):
		_controller.button_pressed.connect(_on_button)


func _on_dropped(_p) -> void:
	if _controller and _controller.button_pressed.is_connected(_on_button):
		_controller.button_pressed.disconnect(_on_button)
	_controller = null
	_trigger = false
	get_tree().create_timer(10.0).timeout.connect(func() -> void:
		if is_instance_valid(self) and not is_picked_up():
			_respawn())


func _on_button(button: String) -> void:
	if button == "ax_button" or button == "by_button":
		reload()


func reload() -> void:
	if _reloading or ammo == magazine_size:
		return
	_reloading = true
	Sfx.play("reload", global_position)
	ammo_label.text = "..."
	await get_tree().create_timer(reload_time).timeout
	ammo = magazine_size
	_reloading = false
	Sfx.play("click", global_position)
	_update_label()


func _shoot() -> void:
	if ammo <= 0:
		_cooldown = 0.3
		Sfx.play("click", muzzle.global_position)
		reload()
		return
	ammo -= 1
	_cooldown = fire_interval
	_update_label()
	Sfx.play("shot", muzzle.global_position, 0.0, 1.0)
	_flash_muzzle()
	if _controller:
		_controller.trigger_haptic_pulse("haptic", 0.0, 0.8, 0.06, 0.0)

	# El rayo sale de la línea de la mira: el punto rojo marca dónde impacta.
	var origin := sight.global_position
	var dir := -sight.global_basis.z
	var spread := deg_to_rad(spread_degrees)
	dir = dir.rotated(sight.global_basis.x, randf_range(-spread, spread))
	dir = dir.rotated(sight.global_basis.y, randf_range(-spread, spread)).normalized()
	_hitscan(origin, dir)
	# retroceso físico leve
	if not is_picked_up():
		apply_central_impulse(-dir * 0.5)


func _hitscan(origin: Vector3, dir: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_range, 1 | 128)
	q.collide_with_areas = true
	q.collide_with_bodies = true
	q.exclude = [get_rid()]
	var r := space.intersect_ray(q)
	var end := origin + dir * max_range
	if r:
		end = r.position
		var c = r.collider
		if c is Hitbox:
			c.hit(damage, r.position, dir)
		else:
			Gore.impact(r.position, r.normal)
	_tracer(muzzle.global_position, end)


func _tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.2:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.006, 0.006, 1.0)
	bm.material = Mats.plain(Color(1, 0.9, 0.5), 0.5, 0.0, 3.0)
	mi.mesh = bm
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var b := Basis.looking_at((to - from).normalized(), Vector3.UP)
	mi.global_transform = Transform3D(b.scaled(Vector3(1, 1, length)), (from + to) * 0.5)
	get_tree().create_timer(0.05).timeout.connect(mi.queue_free)


func _flash_muzzle() -> void:
	flash.visible = true
	flash_light.visible = true
	flash.rotation.z = randf() * TAU
	get_tree().create_timer(0.04).timeout.connect(func() -> void:
		flash.visible = false
		flash_light.visible = false)


func _update_label() -> void:
	ammo_label.text = str(ammo)
	ammo_label.modulate = Color(1, 0.3, 0.2) if ammo <= magazine_size / 5 else Color(0.5, 1, 0.6)


## Estrella de fogonazo generada (64x64).
func _flash_texture() -> Texture2D:
	const S := 64
	var img := Image.create(S, S, false, Image.FORMAT_LA8)
	var c := Vector2(S / 2.0, S / 2.0)
	for y in S:
		for x in S:
			var d := Vector2(x, y) - c
			var ang := d.angle()
			var spikes := 0.55 + 0.45 * absf(cos(ang * 3.0))
			var v := 1.0 if d.length() < S * 0.48 * spikes else 0.0
			img.set_pixel(x, y, Color(1, 1, 1, v))
	return ImageTexture.create_from_image(img)


func _respawn() -> void:
	if is_picked_up():
		return
	freeze = true
	global_transform = _home
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = false
