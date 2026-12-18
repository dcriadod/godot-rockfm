class_name Court
extends RefCounted
## Medidas reglamentarias de una pista de tenis (ITF) y comprobaciones de dentro/fuera.
## Ejes: la red está en z = 0. El jugador juega en z > 0 (mirando a -Z) y el rival en z < 0.

const HALF_LENGTH := 11.885  ## de la red a la línea de fondo
const SINGLES_HALF := 4.115  ## media anchura de individuales
const DOUBLES_HALF := 5.485
const SERVICE := 6.40  ## de la red a la línea de saque
const NET_CENTER := 0.914
const NET_POST := 1.07
const POST_X := 6.4  ## postes a 0,914 m por fuera de la línea de dobles
const BALL_R := 0.0335
const LINE_W := 0.05
## Muros del recinto (zona de juego exterior)
const WALL_X := 10.5
const WALL_Z := 18.3

const PLAYER := 0
const RIVAL := 1


## Altura de la red en x: 0,914 m en el centro y 1,07 m en los postes (la cinta cuelga).
static func net_height(x: float) -> float:
	var t := clampf(absf(x) / POST_X, 0.0, 1.0)
	return NET_CENTER + (NET_POST - NET_CENTER) * t * t


## Lado de la pista de un punto: 0 = jugador (z > 0), 1 = rival.
static func side_of(p: Vector3) -> int:
	return PLAYER if p.z > 0.0 else RIVAL


## La bola bota dentro de individuales (la línea es buena: basta con que la bola la toque).
static func in_singles(p: Vector3) -> bool:
	return absf(p.x) <= SINGLES_HALF + BALL_R and absf(p.z) <= HALF_LENGTH + BALL_R


## Cuadro de saque al que debe ir el saque de "server" desde el lado deuce (true) o ventaja.
## El cuadro deuce de cada jugador es el de su derecha. Jugador mira a -Z: derecha = +X.
## Rival mira a +Z: su derecha = -X.
static func service_box_ok(p: Vector3, server: int, deuce: bool) -> bool:
	var receiver := RIVAL if server == PLAYER else PLAYER
	if side_of(p) != receiver:
		return false
	if absf(p.z) > SERVICE + BALL_R or absf(p.x) > SINGLES_HALF + BALL_R:
		return false
	# cuadro del receptor: derecha del receptor si es deuce
	var right_sign := 1.0 if receiver == PLAYER else -1.0
	var want := right_sign if deuce else -right_sign
	return p.x * want >= -BALL_R


## Centro del cuadro de saque objetivo (para apuntar).
static func service_box_center(server: int, deuce: bool) -> Vector3:
	var receiver := RIVAL if server == PLAYER else PLAYER
	var right_sign := 1.0 if receiver == PLAYER else -1.0
	var x := (right_sign if deuce else -right_sign) * SINGLES_HALF * 0.5
	var z := SERVICE * 0.55 * (1.0 if receiver == PLAYER else -1.0)
	return Vector3(x, 0, z)


## Posición del que saca: detrás de la línea de fondo, a su derecha si es deuce.
static func serve_spot(server: int, deuce: bool) -> Vector3:
	var right_sign := 1.0 if server == PLAYER else -1.0
	var x := (right_sign if deuce else -right_sign) * 0.8
	var z := (HALF_LENGTH + 0.35) * (1.0 if server == PLAYER else -1.0)
	return Vector3(x, 0, z)


## Posición del que resta.
static func receive_spot(receiver: int, deuce: bool) -> Vector3:
	var right_sign := 1.0 if receiver == PLAYER else -1.0
	var x := (right_sign if deuce else -right_sign) * 2.6
	var z := (HALF_LENGTH + 0.6) * (1.0 if receiver == PLAYER else -1.0)
	return Vector3(x, 0, z)
