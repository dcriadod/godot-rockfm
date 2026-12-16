class_name Knife
extends XRToolsPickable
## Cuchillo. Hace daño según la velocidad de la hoja al cruzar un enemigo.

@export var min_speed := 1.6
@export var base_damage := 45.0
@export var max_damage := 140.0

@onready var blade: Area3D = $Blade
@onready var tip: Marker3D = $Blade/Tip

var _home: Transform3D
var _prev_tip := Vector3.ZERO
var _tip_velocity := Vector3.ZERO
var _cooldowns := {}  # Hitbox -> tiempo restante
var _controller: XRController3D


func _ready() -> void:
	super()
	_home = global_transform
	_prev_tip = tip.global_position
	blade.area_entered.connect(_on_blade_area)
	picked_up.connect(func(_p) -> void: _controller = get_picked_up_by_controller())
	dropped.connect(_on_dropped)


func _physics_process(delta: float) -> void:
	_tip_velocity = (tip.global_position - _prev_tip) / maxf(delta, 0.0001)
	_prev_tip = tip.global_position
	for k in _cooldowns.keys():
		_cooldowns[k] -= delta
		if _cooldowns[k] <= 0.0 or not is_instance_valid(k):
			_cooldowns.erase(k)
	if global_position.y < -2.0:
		_respawn()
	# golpe continuo si la hoja ya se solapa con un enemigo
	if is_picked_up():
		for a in blade.get_overlapping_areas():
			_on_blade_area(a)


func _on_dropped(_p) -> void:
	_controller = null
	get_tree().create_timer(10.0).timeout.connect(func() -> void:
		if is_instance_valid(self) and not is_picked_up():
			_respawn())


func _on_blade_area(area: Area3D) -> void:
	if not is_picked_up() or not area is Hitbox:
		return
	if _cooldowns.has(area):
		return
	var speed := _tip_velocity.length()
	if speed < min_speed:
		return
	_cooldowns[area] = 0.35
	var dmg := clampf(base_damage * (speed / 3.0), base_damage, max_damage)
	var dir := _tip_velocity.normalized()
	var point := tip.global_position
	(area as Hitbox).hit(dmg, point, dir)
	Sfx.play("stab", point)
	if _controller:
		_controller.trigger_haptic_pulse("haptic", 0.0, 1.0, 0.12, 0.0)


func _respawn() -> void:
	if is_picked_up():
		return
	freeze = true
	global_transform = _home
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = false
