# Genera las escenas de armas cuerpo a cuerpo. Uso: powershell -File tools/make_weapon_scenes.ps1
$dir = Join-Path (Split-Path $PSScriptRoot -Parent) 'scenes\weapons'

# nombre, tipo de modelo, masa, exports, hold(size,pos z/y), blade(size,pos), guard(size,pos)
$defs = @(
  @{ name='sword'; type=2; mass=1.2; props="damage_per_speed = 13.0`ncan_sever = true";
     hold='Vector3(0.05, 0.11, 0.72)'; holdPos='0, 0, -0.25';
     blade='Vector3(0.05, 0.09, 0.52)'; bladePos='0, 0, -0.34';
     guard='Vector3(0.06, 0.12, 0.66)'; guardPos='0, 0, -0.3' },
  @{ name='mace'; type=3; mass=3.0; props="damage_per_speed = 16.0`ncan_sever = false`nblunt = true`nknockback = 2.0";
     hold='Vector3(0.18, 0.18, 0.75)'; holdPos='0, 0, -0.26';
     blade='Vector3(0.22, 0.22, 0.22)'; bladePos='0, 0, -0.52';
     guard='Vector3(0.08, 0.08, 0.6)'; guardPos='0, 0, -0.25' },
  @{ name='axe'; type=4; mass=2.2; props="damage_per_speed = 15.0`ncan_sever = true`nknockback = 1.3";
     hold='Vector3(0.05, 0.2, 0.75)'; holdPos='0, 0.04, -0.25';
     blade='Vector3(0.06, 0.2, 0.2)'; bladePos='0, 0.08, -0.5';
     guard='Vector3(0.06, 0.08, 0.6)'; guardPos='0, 0, -0.25' },
  @{ name='spear'; type=5; mass=1.6; props="damage_per_speed = 18.0`ncan_sever = false`nmin_speed = 2.2";
     hold='Vector3(0.05, 0.06, 1.9)'; holdPos='0, 0, -0.38';
     blade='Vector3(0.06, 0.07, 0.3)'; bladePos='0, 0, -1.2';
     guard='Vector3(0.05, 0.05, 1.5)'; guardPos='0, 0, -0.3' }
)

foreach ($d in $defs) {
  $t = @"
[gd_scene load_steps=8 format=3]

[ext_resource type="Script" path="res://scripts/weapons/melee_weapon.gd" id="1"]
[ext_resource type="PackedScene" path="res://addons/godot-xr-tools/objects/grab_points/grab_point_snap.tscn" id="2"]
[ext_resource type="Script" path="res://scripts/weapons/weapon_model.gd" id="3"]

[sub_resource type="BoxShape3D" id="Hold"]
size = $($d.hold)

[sub_resource type="BoxShape3D" id="BladeShape"]
size = $($d.blade)

[sub_resource type="BoxShape3D" id="GuardShape"]
size = $($d.guard)

[node name="$((Get-Culture).TextInfo.ToTitleCase($d.name))" type="RigidBody3D"]
collision_layer = 4
collision_mask = 21
mass = $($d.mass)
freeze_mode = 1
script = ExtResource("1")
$($d.props)

[node name="CollisionShape3D" type="CollisionShape3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, $($d.holdPos))
shape = SubResource("Hold")

[node name="Model" type="Node3D" parent="."]
script = ExtResource("3")
type = $($d.type)

[node name="GrabPointSnap" parent="." instance=ExtResource("2")]

[node name="Blade" type="Area3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, $($d.bladePos))
collision_layer = 0
collision_mask = 128
monitorable = false

[node name="CollisionShape3D" type="CollisionShape3D" parent="Blade"]
shape = SubResource("BladeShape")

[node name="Guard" type="Area3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, $($d.guardPos))
collision_layer = 256
collision_mask = 0
monitoring = false

[node name="CollisionShape3D" type="CollisionShape3D" parent="Guard"]
shape = SubResource("GuardShape")
"@
  [IO.File]::WriteAllText((Join-Path $dir "$($d.name).tscn"), $t.Replace("`r`n", "`n"))
}
Get-ChildItem $dir -Filter *.tscn | Select-Object Name
