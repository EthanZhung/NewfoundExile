extends RefCounted

# All coordinates are relative to CORE_TILE. Quadrant order is NW, NE, SW, SE.
const QUADRANTS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1),
]
const PLAZA := 0
const FIRST_BRIDGE := 1
const FIRST_ARENA := 5
const PLAZA_RADIUS := 10
# The existing diagonal paving doubles as a clear six-tile landing before the bridge.
const BRIDGE_START := 17
const RING_RADIUS := 34
const ISLAND_OFFSET := 20
const SECTOR_OFFSET := 17
const ISLAND_HALF_SIZE := 11
const ISLAND_BEVEL_LIMIT := 15
const SECTOR_START := 21
# A staircase edge consumes half a cell on either side. The remaining strip
# spans 12 / sqrt(2) tiles perpendicular to travel, clearing the 8-tile minimum.
const BRIDGE_HALF_SPAN := 6

## Stone laid over the gaps around the plaza so the furniture stands on something. Looks only:
## these cells stay out of build(), keep their barrier and can never be walked on.
static func terrace() -> Dictionary:
	var cells := {}
	for side in [-1, 1]:
		cells[Vector2i(2 * side, -9)] = true
		for x in range(1, 4):
			cells[Vector2i(x * side, -10)] = true
			cells[Vector2i(x * side, 10)] = true
		cells[Vector2i(2 * side, 9)] = true
		for x in range(2, 5):
			cells[Vector2i(x * side, 11)] = true
			cells[Vector2i(x * side, 12)] = true
		for reach in [[9, 2], [10, 2], [11, 1], [12, 0]]:
			for y in range(-reach[1], reach[1] + 1):
				if reach[0] + absi(y) > PLAZA_RADIUS:
					cells[Vector2i(reach[0] * side, y)] = true
	return cells

static func center(second: bool, index: int) -> Vector2i:
	return QUADRANTS[index] * (SECTOR_OFFSET if second else ISLAND_OFFSET)

static func build(second: bool) -> Dictionary:
	var cells := {}
	for y in range(-PLAZA_RADIUS, PLAZA_RADIUS + 1):
		var span := PLAZA_RADIUS - absi(y)
		for x in range(-span, span + 1):
			cells[Vector2i(x, y)] = PLAZA

	# Each bevelled field has 417 cells before its chest. Each sector has
	# 624 cells, with open sky between adjacent sectors along the axes.
	var entrance := SECTOR_START if second else 2 * ISLAND_OFFSET - ISLAND_BEVEL_LIMIT
	for y in range(1, RING_RADIUS + 1):
		for x in range(1, RING_RADIUS + 1):
			if x + y <= PLAZA_RADIUS:
				continue
			var offset := Vector2i(x, y)
			var region := FIRST_ARENA
			if x + y < entrance:
				if absi(x - y) > BRIDGE_HALF_SPAN:
					continue
				region = PLAZA if x + y < BRIDGE_START else FIRST_BRIDGE
			elif second:
				if mini(x, y) < 3 or offset.length_squared() > RING_RADIUS * RING_RADIUS:
					continue
			else:
				var delta := (offset - Vector2i.ONE * ISLAND_OFFSET).abs()
				if maxi(delta.x, delta.y) > ISLAND_HALF_SIZE or delta.x + delta.y > ISLAND_BEVEL_LIMIT:
					continue
			for index in range(QUADRANTS.size()):
				cells[offset * QUADRANTS[index]] = PLAZA if region == PLAZA else region + index
	return cells
