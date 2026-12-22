class_name Hex
## Axial, pointy-top hex helpers.

const DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1),
	Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1),
]
const SIZE := 1.0
const SQRT3 := 1.7320508

static func to_world(cell: Vector2i) -> Vector2:
	return Vector2(SQRT3 * (cell.x + cell.y * 0.5), 1.5 * cell.y) * SIZE

static func from_world(at: Vector2) -> Vector2i:
	var q := (SQRT3 / 3.0 * at.x - at.y / 3.0) / SIZE
	var r := (2.0 / 3.0 * at.y) / SIZE
	var x := roundf(q)
	var z := roundf(r)
	var y := roundf(-q - r)
	var dx := absf(x - q)
	var dz := absf(z - r)
	var dy := absf(y + q + r)
	if dx > dy and dx > dz:
		x = -y - z
	elif dz >= dy:
		z = -x - y
	return Vector2i(int(x), int(z))

static func distance(a: Vector2i, b: Vector2i) -> int:
	var d := a - b
	return maxi(maxi(absi(d.x), absi(d.y)), absi(d.x + d.y))

static func neighbor(cell: Vector2i, dir: int) -> Vector2i:
	return cell + DIRS[posmod(dir, 6)]

## Direction index when `to` lies on a straight line from `from`, otherwise -1.
static func line_dir(from: Vector2i, to: Vector2i) -> int:
	var steps := distance(from, to)
	if steps == 0:
		return -1
	for dir in 6:
		if from + DIRS[dir] * steps == to:
			return dir
	return -1

## Closest of the six directions, also for cells that are not on a line.
static func toward(from: Vector2i, to: Vector2i) -> int:
	var want := (to_world(to) - to_world(from)).normalized()
	var best := 0
	var score := -2.0
	for dir in 6:
		var dot := want.dot(to_world(DIRS[dir]).normalized())
		if dot > score + 0.001:
			score = dot
			best = dir
	return best

static func angle(dir: int) -> float:
	var v := to_world(DIRS[posmod(dir, 6)])
	return atan2(-v.y, v.x)
