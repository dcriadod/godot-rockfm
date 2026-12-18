class_name BallPhysics
extends RefCounted
## Física de la pelota de tenis (la misma para la bola real y para las predicciones de la IA):
## gravedad, rozamiento del aire, efecto Magnus (liftado y cortado), bote en tierra batida con
## fricción y giro, choque con la red (y cinta) y con los muros.
## Valores de una pelota reglamentaria: 57 g, 6,7 cm de diámetro.

const G := 9.81
const DRAG := 0.0206  ## 0,5·ρ·Cd·A/m (aire a nivel del mar)
const MAGNUS := 0.0014  ## aceleración por (ω × v)
const SPIN_DECAY := 0.25  ## 1/s
const BOUNCE_E := 0.76  ## coeficiente de restitución vertical (tierra batida)
const FRICTION := 0.62
const R := Court.BALL_R

enum { NONE = 0, BOUNCE = 1, NET = 2, NET_CORD = 4, WALL = 8 }

var p := Vector3.ZERO
var v := Vector3.ZERO
var w := Vector3.ZERO  ## giro (rad/s)
var rng_seed := 0  ## la red decide el rebote con un número fijo para que la predicción coincida


func _init(pos := Vector3.ZERO, vel := Vector3.ZERO, spin := Vector3.ZERO) -> void:
	p = pos
	v = vel
	w = spin


func copy() -> BallPhysics:
	var b := BallPhysics.new(p, v, w)
	b.rng_seed = rng_seed
	return b


## Avanza dt segundos. Devuelve los eventos ocurridos (bits).
func step(dt: float) -> int:
	var events := NONE
	var speed := v.length()
	var acc := Vector3(0, -G, 0) - DRAG * speed * v + MAGNUS * w.cross(v)
	var prev := p
	v += acc * dt
	p += v * dt
	w *= 1.0 - SPIN_DECAY * dt
	# red: cruza el plano z = 0
	if signf(prev.z) != signf(p.z) and prev.z != 0.0:
		var t := prev.z / (prev.z - p.z)
		var c := prev.lerp(p, t)
		if absf(c.x) < Court.POST_X:
			var h := Court.net_height(c.x)
			if c.y - R < h:
				if c.y > h - R * 0.6 and v.y > -3.0:
					# toca la cinta: pierde velocidad y salta un poco
					events |= NET_CORD
					v *= 0.45
					v.y = absf(v.y) * 0.5 + 0.8 + float(rng_seed % 5) * 0.15
					p.y = maxf(p.y, h + R)
				else:
					events |= NET
					p.z = signf(prev.z) * (R + 0.02)
					v = Vector3(v.x * 0.3, v.y * 0.3, -v.z * 0.12)
	# suelo
	if p.y < R and v.y < 0.0:
		events |= BOUNCE
		p.y = R
		_bounce()
	# muros del recinto
	if absf(p.x) > Court.WALL_X:
		p.x = signf(p.x) * Court.WALL_X
		v.x *= -0.4
		events |= WALL
	if absf(p.z) > Court.WALL_Z:
		p.z = signf(p.z) * Court.WALL_Z
		v.z *= -0.4
		events |= WALL
	return events


## Bote: restitución vertical y fricción con el suelo que cambia la velocidad y el giro.
## Esfera hueca (I = 2/3·m·r²): como mucho llega a rodar sin deslizar.
func _bounce() -> void:
	var vy := -v.y
	v.y = vy * BOUNCE_E
	var vh := Vector3(v.x, 0, v.z)
	var contact := w.cross(Vector3(0, -R, 0))  # velocidad del punto de contacto por el giro
	var u := vh + contact
	var ul := u.length()
	if ul < 1e-4:
		return
	var j := minf(FRICTION * (1.0 + BOUNCE_E) * vy, ul / 2.5)
	var dir := u / ul
	v -= dir * j
	w += Vector3.UP.cross(-dir) * (1.5 * j / R) * -1.0
	if vy < 0.3:
		v.y = 0.0  # ya rueda


func is_rolling() -> bool:
	return p.y <= R + 0.002 and absf(v.y) < 0.3


## Trayectoria futura: lista de {t, p, v, ev}. Se para al segundo bote, en un muro o al pasar max_t.
static func predict(from: BallPhysics, max_t := 3.0, dt := 1.0 / 120.0, max_bounces := 2) -> Array:
	var b := from.copy()
	var out := []
	var t := 0.0
	var bounces := 0
	while t < max_t:
		var ev := b.step(dt)
		t += dt
		out.append({"t": t, "p": b.p, "v": b.v, "ev": ev})
		if ev & BOUNCE:
			bounces += 1
			if bounces >= max_bounces:
				break
		if ev & WALL:
			break
	return out


## Primer bote de una trayectoria (o null). Devuelve también si la red la paró.
static func first_bounce(from: BallPhysics, max_t := 3.0) -> Dictionary:
	var b := from.copy()
	var t := 0.0
	var dt := 1.0 / 120.0
	var net := false
	while t < max_t:
		var ev := b.step(dt)
		t += dt
		if ev & NET:
			net = true
		if ev & BOUNCE:
			return {"p": b.p, "t": t, "net": net}
		if ev & WALL:
			break
	return {}


## Velocidad de salida para que la bola, lanzada desde "from" a "speed" m/s con efecto "topspin"
## (rad/s, negativo = cortado), bote en "target". Ajusta el ángulo de salida por bisección.
## Devuelve {v, w}.
static func solve_shot(from: Vector3, target: Vector3, speed: float, topspin: float) -> Dictionary:
	var flat := Vector3(target.x - from.x, 0, target.z - from.z)
	var dist := flat.length()
	var dir := flat / maxf(dist, 0.001)
	var spin_axis := Vector3.UP.cross(dir)  # liftado: giro hacia delante
	var w := spin_axis * topspin
	var lo := deg_to_rad(-16.0)
	var hi := deg_to_rad(40.0)
	var best := {}
	var best_err := 1e9
	for i in 22:
		var ang := (lo + hi) * 0.5
		var v := dir * cos(ang) * speed + Vector3.UP * sin(ang) * speed
		var fb := first_bounce(BallPhysics.new(from, v, w), 4.0)
		var reach := -1.0
		if not fb.is_empty() and not fb.net:
			reach = Vector3(fb.p.x - from.x, 0, fb.p.z - from.z).dot(dir)
		var err := absf(reach - dist) if reach >= 0.0 else 1e6
		if err < best_err:
			best_err = err
			best = {"v": v, "w": w, "err": err}
		if reach < 0.0 or reach < dist:
			lo = ang  # se queda corta o choca con la red: más alto
		else:
			hi = ang
	# si con esa velocidad no llega, prueba más despacio (bola alta y larga)
	if best_err > 0.6 and speed > 8.0:
		var slower := solve_shot(from, target, speed * 0.8, topspin * 0.8)
		if slower.err < best_err:
			return slower
	return best
