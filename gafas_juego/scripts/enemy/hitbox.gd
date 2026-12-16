class_name Hitbox
extends Area3D
## Zona golpeable de un enemigo. Capa de física 8.

var enemy: Enemy
var part_name := ""
var damage_mult := 1.0


func hit(damage: float, point: Vector3, dir: Vector3) -> void:
	if is_instance_valid(enemy):
		enemy.take_hit(self, damage, point, dir)
