@tool
class_name Sala
extends Node3D
## Habitación cerrada con una puerta de entrada y otra de salida.
##
## Construye el suelo, las paredes y un techo invisible según el tamaño que
## pongas en el Inspector, y coloca las puertas, la zona de entrada y los
## puntos de enganche "Entrada" y "Salida" (Marker3D).
##
## Medidas, vistas desde dentro con la entrada a la espalda:
## - El suelo interior va de -ancho/2 a ancho/2 en X y de -largo/2 a largo/2 en Z.
## - La entrada está en la pared de +Z; el jugador avanza hacia -Z.
## - Los marcadores están en la cara de fuera de la pared y su eje -Z apunta
##   en el sentido de la marcha. Así una CadenaPuzzles solo tiene que hacer
##   coincidir la "Salida" de una sala con la "Entrada" de la siguiente.

## Se emite al cambiar el tamaño o la pared de salida (la cadena se recoloca).
signal cambiada

enum ParedSalida { FONDO, IZQUIERDA, DERECHA }

const GROSOR := 0.2
const ANCHO_HUECO := 1.2
const ALTO_HUECO := 2.1
## Distancia desde la pared de entrada hasta la zona que cierra la puerta.
## Tiene que ser bastante mayor que el ancho de la puerta (1,2 m) para que, al
## cerrarse, no golpee al jugador.
const FONDO_ZONA_ENTRADA := 2.5

const TEXTURA_PARED := preload("res://texturas/pared.png")
const TEXTURA_SUELO := preload("res://texturas/suelo_baldosas.png")

## Ancho interior de la sala en metros (eje X).
@export_range(3.0, 20.0, 0.1, "suffix:m") var ancho: float = 6.0:
	set(valor):
		ancho = valor
		_actualizar()

## Largo interior de la sala en metros, de la entrada al fondo (eje Z).
@export_range(4.0, 20.0, 0.1, "suffix:m") var largo: float = 6.0:
	set(valor):
		largo = valor
		_actualizar()

## Alto de las paredes en metros.
@export_range(2.5, 6.0, 0.1, "suffix:m") var alto: float = 3.0:
	set(valor):
		alto = valor
		_actualizar()

## Pared donde está la puerta de salida. Con IZQUIERDA o DERECHA la cadena
## gira y la siguiente sala aparece hacia ese lado.
@export var pared_salida: ParedSalida = ParedSalida.FONDO:
	set(valor):
		pared_salida = valor
		_actualizar()

@export var color_paredes: Color = Color(0.86, 0.8, 0.7):
	set(valor):
		color_paredes = valor
		_actualizar()

@export var color_suelo: Color = Color(0.55, 0.55, 0.6):
	set(valor):
		color_suelo = valor
		_actualizar()

# Nodo con la geometría generada. No se guarda en la escena: se rehace al abrirla.
var _estructura: StaticBody3D


func _ready() -> void:
	_actualizar()


## Transformación de la entrada, relativa a la sala.
func transform_entrada() -> Transform3D:
	return $Entrada.transform


## Transformación de la salida, relativa a la sala.
func transform_salida() -> Transform3D:
	return $Salida.transform


func _actualizar() -> void:
	if not is_node_ready():
		return
	_colocar_marcadores()
	_colocar_puertas()
	_colocar_zona_entrada()
	_construir_estructura()
	cambiada.emit()


func _colocar_marcadores() -> void:
	$Entrada.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, largo / 2.0 + GROSOR))
	match pared_salida:
		ParedSalida.FONDO:
			$Salida.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, -(largo / 2.0 + GROSOR)))
		ParedSalida.IZQUIERDA:
			$Salida.transform = Transform3D(
					Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(-(ancho / 2.0 + GROSOR), 0, 0))
		ParedSalida.DERECHA:
			$Salida.transform = Transform3D(
					Basis(Vector3.UP, deg_to_rad(-90.0)), Vector3(ancho / 2.0 + GROSOR, 0, 0))


func _colocar_puertas() -> void:
	# Las dos puertas se abren hacia dentro de su propia sala. Así la puerta de
	# salida de una sala no choca con la de entrada de la siguiente.
	# El ángulo (+100 y -100) está puesto en puzzle_base.tscn y no aquí, porque
	# la puerta lo necesita en su _ready, que va antes que el de la sala.
	var entrada: Transform3D = $Entrada.transform
	var puerta_entrada: Puerta = $PuertaEntrada
	puerta_entrada.ancho = ANCHO_HUECO
	puerta_entrada.alto = ALTO_HUECO
	puerta_entrada.transform = entrada * Transform3D(
			Basis.IDENTITY, Vector3(-ANCHO_HUECO / 2.0, 0, -GROSOR / 2.0))

	var salida: Transform3D = $Salida.transform
	var puerta_salida: Puerta = $PuertaSalida
	puerta_salida.ancho = ANCHO_HUECO
	puerta_salida.alto = ALTO_HUECO
	puerta_salida.transform = salida * Transform3D(
			Basis.IDENTITY, Vector3(-ANCHO_HUECO / 2.0, 0, GROSOR / 2.0))


func _colocar_zona_entrada() -> void:
	var zona: ZonaMeta = $ZonaEntrada
	zona.tamano = Vector3(ancho - 0.4, 2.0, 1.0)
	zona.position = Vector3(0, 1.0, largo / 2.0 - FONDO_ZONA_ENTRADA)


func _construir_estructura() -> void:
	if is_instance_valid(_estructura):
		_estructura.free()
	_estructura = StaticBody3D.new()
	_estructura.name = "Estructura"
	# Sin owner: no aparece en el árbol de escena ni se guarda en el .tscn.
	add_child(_estructura)

	var mat_pared := _material(TEXTURA_PARED, color_paredes, 0.5)
	var mat_suelo := _material(TEXTURA_SUELO, color_suelo, 0.25)

	# Suelo: cubre también el grosor de las paredes, con la cara de arriba en y = 0.
	var ancho_total := ancho + GROSOR * 2.0
	var largo_total := largo + GROSOR * 2.0
	_caja(Vector3(0, -0.1, 0), Vector3(ancho_total, 0.2, largo_total), mat_suelo)

	# Paredes de entrada y fondo (a lo largo de X), que tapan también las esquinas.
	var z_pared := largo / 2.0 + GROSOR / 2.0
	_pared_x(z_pared, ancho_total, true, mat_pared)
	_pared_x(-z_pared, ancho_total, pared_salida == ParedSalida.FONDO, mat_pared)

	# Paredes laterales (a lo largo de Z).
	var x_pared := ancho / 2.0 + GROSOR / 2.0
	_pared_z(-x_pared, largo, pared_salida == ParedSalida.IZQUIERDA, mat_pared)
	_pared_z(x_pared, largo, pared_salida == ParedSalida.DERECHA, mat_pared)

	# Techo invisible: solo colisión. No quita la luz del cielo, pero impide
	# teletransportarse por encima de las paredes y lanzar cajas a otra sala.
	var techo := CollisionShape3D.new()
	var forma_techo := BoxShape3D.new()
	forma_techo.size = Vector3(ancho_total, 0.2, largo_total)
	techo.shape = forma_techo
	techo.position = Vector3(0, alto + 0.1, 0)
	_estructura.add_child(techo)


# Pared paralela al eje X, centrada en x = 0.
func _pared_x(z: float, longitud: float, con_hueco: bool, mat: Material) -> void:
	if not con_hueco:
		_caja(Vector3(0, alto / 2.0, z), Vector3(longitud, alto, GROSOR), mat)
		return
	var lado := (longitud - ANCHO_HUECO) / 2.0
	var x_lado := ANCHO_HUECO / 2.0 + lado / 2.0
	_caja(Vector3(-x_lado, alto / 2.0, z), Vector3(lado, alto, GROSOR), mat)
	_caja(Vector3(x_lado, alto / 2.0, z), Vector3(lado, alto, GROSOR), mat)
	var alto_dintel := alto - ALTO_HUECO
	_caja(Vector3(0, ALTO_HUECO + alto_dintel / 2.0, z),
			Vector3(ANCHO_HUECO, alto_dintel, GROSOR), mat)


# Pared paralela al eje Z, centrada en z = 0.
func _pared_z(x: float, longitud: float, con_hueco: bool, mat: Material) -> void:
	if not con_hueco:
		_caja(Vector3(x, alto / 2.0, 0), Vector3(GROSOR, alto, longitud), mat)
		return
	var lado := (longitud - ANCHO_HUECO) / 2.0
	var z_lado := ANCHO_HUECO / 2.0 + lado / 2.0
	_caja(Vector3(x, alto / 2.0, -z_lado), Vector3(GROSOR, alto, lado), mat)
	_caja(Vector3(x, alto / 2.0, z_lado), Vector3(GROSOR, alto, lado), mat)
	var alto_dintel := alto - ALTO_HUECO
	_caja(Vector3(x, ALTO_HUECO + alto_dintel / 2.0, 0),
			Vector3(GROSOR, alto_dintel, ANCHO_HUECO), mat)


func _caja(centro: Vector3, tamano: Vector3, mat: Material) -> void:
	var malla := MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = tamano
	caja.material = mat
	malla.mesh = caja
	malla.position = centro
	_estructura.add_child(malla)

	var colision := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamano
	colision.shape = forma
	colision.position = centro
	_estructura.add_child(colision)


func _material(textura: Texture2D, color: Color, escala_uv: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = textura
	mat.roughness = 0.9
	mat.uv1_scale = Vector3.ONE * escala_uv
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat
