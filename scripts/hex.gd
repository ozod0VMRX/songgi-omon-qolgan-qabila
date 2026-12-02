class_name Hex
extends RefCounted
## Olti burçak kataklar matematikasi (axial koordinatalar, tekis tepali hex).

const SIZE := 1.0
const DIRS := [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]

static func dist(a: Vector2i, b: Vector2i) -> int:
	var dq := a.x - b.x
	var dr := a.y - b.y
	return (absi(dq) + absi(dr) + absi(dq + dr)) / 2

static func neighbors(c: Vector2i) -> Array:
	var out := []
	for d in DIRS:
		out.append(c + d)
	return out

static func to_world(c: Vector2i) -> Vector3:
	var x := SIZE * 1.5 * c.x
	var z := SIZE * sqrt(3.0) * (c.y + c.x / 2.0)
	return Vector3(x, 0, z)

static func from_world(p: Vector3) -> Vector2i:
	var q := (2.0 / 3.0 * p.x) / SIZE
	var r := (-1.0 / 3.0 * p.x + sqrt(3.0) / 3.0 * p.z) / SIZE
	return round_axial(q, r)

static func round_axial(q: float, r: float) -> Vector2i:
	var s := -q - r
	var rq := roundf(q)
	var rr := roundf(r)
	var rs := roundf(s)
	var dq := absf(rq - q)
	var dr := absf(rr - r)
	var ds := absf(rs - s)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))

## Markazdan radius ichidagi barça kataklar
static func area(center: Vector2i, radius: int) -> Array:
	var out := []
	for q in range(-radius, radius + 1):
		for r in range(maxi(-radius, -q - radius), mini(radius, -q + radius) + 1):
			out.append(center + Vector2i(q, r))
	return out
