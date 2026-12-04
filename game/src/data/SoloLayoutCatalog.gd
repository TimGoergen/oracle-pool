class_name SoloLayoutCatalog
extends RefCounted

## Catalog of 12 Solo Clear table layouts:
## - 5 classic pool racks (8-Ball, 9-Ball, 10-Ball, 7-Ball Hexagon, 6-Ball Triangle)
## - 7 symmetrical open-table setups (Cosmic Ring, Crosshair, X-Formation,
##   Twin Diamonds, Hourglass, Rail Corridor, Pocket Guards)
## Every layout guarantees zero ball overlap (>= BALL_DIAMETER) and comfortable rail clearance.

const LAYOUT_IDS: Array[String] = [
	"eight_ball_rack",
	"nine_ball_diamond",
	"ten_ball_rack",
	"seven_ball_hex",
	"six_ball_sprint",
	"cosmic_ring",
	"crosshair",
	"x_formation",
	"twin_diamonds",
	"hourglass",
	"rail_corridor",
	"pocket_guards",
]

const LAYOUT_META: Dictionary = {
	"eight_ball_rack": {"name": "8-Ball Rack", "clustered": true, "symmetrical": false},
	"nine_ball_diamond": {"name": "9-Ball Diamond", "clustered": true, "symmetrical": false},
	"ten_ball_rack": {"name": "10-Ball Rack", "clustered": true, "symmetrical": false},
	"seven_ball_hex": {"name": "7-Ball Hexagon", "clustered": true, "symmetrical": false},
	"six_ball_sprint": {"name": "6-Ball Sprint", "clustered": true, "symmetrical": false},
	"cosmic_ring": {"name": "Cosmic Ring", "clustered": false, "symmetrical": true},
	"crosshair": {"name": "Crosshair", "clustered": false, "symmetrical": true},
	"x_formation": {"name": "X-Formation", "clustered": false, "symmetrical": true},
	"twin_diamonds": {"name": "Twin Diamonds", "clustered": false, "symmetrical": true},
	"hourglass": {"name": "Hourglass", "clustered": false, "symmetrical": true},
	"rail_corridor": {"name": "Rail Corridor", "clustered": false, "symmetrical": true},
	"pocket_guards": {"name": "Pocket Guards", "clustered": false, "symmetrical": true},
}


static func is_valid_layout(layout_id: String) -> bool:
	return LAYOUT_META.has(layout_id)


static func get_layout_name(layout_id: String) -> String:
	var meta: Dictionary = LAYOUT_META.get(layout_id, {}) as Dictionary
	return String(meta.get("name", "Solo Clear"))


static func is_clustered_rack(layout_id: String) -> bool:
	var meta: Dictionary = LAYOUT_META.get(layout_id, {}) as Dictionary
	return bool(meta.get("clustered", true))


static func is_symmetrical_setup(layout_id: String) -> bool:
	var meta: Dictionary = LAYOUT_META.get(layout_id, {}) as Dictionary
	return bool(meta.get("symmetrical", false))


## Picks a random layout ID from LAYOUT_IDS, avoiding repeating `exclude_id` back-to-back.
static func pick_random_layout_id(exclude_id: String = "") -> String:
	var candidates: Array[String] = []
	for lid in LAYOUT_IDS:
		if lid != exclude_id:
			candidates.append(lid)
	if candidates.is_empty():
		return LAYOUT_IDS[0]
	var idx: int = randi_range(0, candidates.size() - 1)
	return candidates[idx]


## Builds deterministic BallState list (index 0 = cue ball, rest = numbered object balls)
## for the requested layout inside `bounds` (standard 1.27m x 2.54m portrait felt).
static func build_ball_states(layout_id: String, bounds: Rect2) -> Array[BallState]:
	var lid: String = layout_id if is_valid_layout(layout_id) else "eight_ball_rack"
	var x0: float = bounds.position.x
	var y0: float = bounds.position.y
	var w: float = bounds.size.x
	var h: float = bounds.size.y
	var cx: float = x0 + w * 0.5
	var r: float = BilliardsPhysics.BALL_RADIUS
	var sx: float = r * 2.0 + 0.0005
	var sy: float = r * sqrt(3.0) + 0.0005

	var balls: Array[BallState] = []

	match lid:
		"eight_ball_rack":
			balls.append(BallState.new(0, Vector2(cx, y0 + h * 0.75)))
			var apex := Vector2(cx, y0 + h * 0.25)
			var order: Array[int] = [1, 9, 2, 10, 8, 3, 11, 4, 12, 5, 13, 6, 14, 7, 15]
			var idx: int = 0
			for row in range(5):
				for col in range(row + 1):
					var ox: float = (float(col) - float(row) * 0.5) * sx
					var oy: float = -float(row) * sy
					balls.append(BallState.new(order[idx], apex + Vector2(ox, oy)))
					idx += 1

		"nine_ball_diamond":
			balls.append(BallState.new(0, Vector2(cx, y0 + h * 0.75)))
			var apex := Vector2(cx, y0 + h * 0.28)
			var diamond: Array = [
				[1, 0.0, 0.0],
				[2, -0.5, -1.0], [3, 0.5, -1.0],
				[4, -1.0, -2.0], [9, 0.0, -2.0], [5, 1.0, -2.0],
				[6, -0.5, -3.0], [7, 0.5, -3.0],
				[8, 0.0, -4.0],
			]
			for entry in diamond:
				var bid: int = int(entry[0])
				var pos := apex + Vector2(float(entry[1]) * sx, float(entry[2]) * sy)
				balls.append(BallState.new(bid, pos))

		"ten_ball_rack":
			balls.append(BallState.new(0, Vector2(cx, y0 + h * 0.75)))
			var apex := Vector2(cx, y0 + h * 0.26)
			# Championship 10-ball: 1 at apex, 10 in center of row 3, 2 & 3 at rear corners
			var order: Array[int] = [1, 4, 5, 6, 10, 7, 2, 8, 9, 3]
			var idx: int = 0
			for row in range(4):
				for col in range(row + 1):
					var ox: float = (float(col) - float(row) * 0.5) * sx
					var oy: float = -float(row) * sy
					balls.append(BallState.new(order[idx], apex + Vector2(ox, oy)))
					idx += 1

		"seven_ball_hex":
			balls.append(BallState.new(0, Vector2(cx, y0 + h * 0.75)))
			var center := Vector2(cx, y0 + h * 0.30)
			balls.append(BallState.new(7, center))
			var ring_r: float = sx
			var ring_ids: Array[int] = [1, 2, 3, 4, 5, 6]
			for i in range(6):
				var ang: float = -PI * 0.5 + float(i) * (TAU / 6.0)
				balls.append(BallState.new(ring_ids[i], center + Vector2(cos(ang), sin(ang)) * ring_r))

		"six_ball_sprint":
			balls.append(BallState.new(0, Vector2(cx, y0 + h * 0.75)))
			var apex := Vector2(cx, y0 + h * 0.28)
			var order: Array[int] = [1, 2, 3, 4, 6, 5]
			var idx: int = 0
			for row in range(3):
				for col in range(row + 1):
					var ox: float = (float(col) - float(row) * 0.5) * sx
					var oy: float = -float(row) * sy
					balls.append(BallState.new(order[idx], apex + Vector2(ox, oy)))
					idx += 1

		"cosmic_ring":
			# 10 balls arranged in a clean symmetrical ellipse centered on the upper-mid table
			balls.append(BallState.new(0, Vector2(cx, y0 + h * 0.80)))
			var ring_center := Vector2(cx, y0 + h * 0.40)
			var rx: float = w * 0.33
			var ry: float = h * 0.22
			for i in range(10):
				var ang: float = -PI * 0.5 + float(i) * (TAU / 10.0)
				balls.append(BallState.new(i + 1, ring_center + Vector2(cos(ang) * rx, sin(ang) * ry)))

		"crosshair":
			# 9 balls forming a crisp symmetrical '+' around upper-mid table center
			balls.append(BallState.new(0, Vector2(cx, y0 + h * 0.82)))
			var mid_y: float = y0 + h * 0.42
			var step_x: float = w * 0.165
			var step_y: float = h * 0.115
			var pts: Array[Vector2] = [
				Vector2(cx, mid_y), # center
				Vector2(cx - step_x, mid_y), Vector2(cx + step_x, mid_y),
				Vector2(cx - step_x * 2.0, mid_y), Vector2(cx + step_x * 2.0, mid_y),
				Vector2(cx, mid_y - step_y), Vector2(cx, mid_y + step_y),
				Vector2(cx, mid_y - step_y * 2.0), Vector2(cx, mid_y + step_y * 2.0),
			]
			for i in range(pts.size()):
				balls.append(BallState.new(i + 1, pts[i]))

		"x_formation":
			# 9 balls forming a bold symmetrical 'X' pointing toward all 4 table corners
			balls.append(BallState.new(0, Vector2(cx, y0 + h * 0.83)))
			var mid_y: float = y0 + h * 0.44
			var dx1: float = w * 0.15
			var dy1: float = h * 0.105
			var dx2: float = w * 0.30
			var dy2: float = h * 0.21
			var pts: Array[Vector2] = [
				Vector2(cx, mid_y),
				Vector2(cx - dx1, mid_y - dy1), Vector2(cx + dx1, mid_y - dy1),
				Vector2(cx - dx1, mid_y + dy1), Vector2(cx + dx1, mid_y + dy1),
				Vector2(cx - dx2, mid_y - dy2), Vector2(cx + dx2, mid_y - dy2),
				Vector2(cx - dx2, mid_y + dy2), Vector2(cx + dx2, mid_y + dy2),
			]
			for i in range(pts.size()):
				balls.append(BallState.new(i + 1, pts[i]))

		"twin_diamonds":
			# Two mirrored 4-ball mini-diamonds flanking left & right halves of the table (8 balls)
			balls.append(BallState.new(0, Vector2(cx, y0 + h * 0.78)))
			var left_c := Vector2(x0 + w * 0.27, y0 + h * 0.38)
			var right_c := Vector2(x0 + w * 0.73, y0 + h * 0.38)
			var d_off_x: float = sx * 0.75
			var d_off_y: float = sy * 0.85
			var pts: Array[Vector2] = [
				left_c + Vector2(0.0, -d_off_y),
				left_c + Vector2(-d_off_x, 0.0),
				left_c + Vector2(d_off_x, 0.0),
				left_c + Vector2(0.0, d_off_y),
				right_c + Vector2(0.0, -d_off_y),
				right_c + Vector2(-d_off_x, 0.0),
				right_c + Vector2(d_off_x, 0.0),
				right_c + Vector2(0.0, d_off_y),
			]
			for i in range(pts.size()):
				balls.append(BallState.new(i + 1, pts[i]))

		"hourglass":
			# 10 balls: wide top pair + upper inner pair + narrow center waist + lower inner + wide bottom pair
			balls.append(BallState.new(0, Vector2(cx, y0 + h * 0.84)))
			var mid_y: float = y0 + h * 0.44
			var pts: Array[Vector2] = [
				Vector2(cx - w * 0.30, mid_y - h * 0.24), Vector2(cx + w * 0.30, mid_y - h * 0.24),
				Vector2(cx - w * 0.19, mid_y - h * 0.12), Vector2(cx + w * 0.19, mid_y - h * 0.12),
				Vector2(cx - w * 0.09, mid_y),            Vector2(cx + w * 0.09, mid_y),
				Vector2(cx - w * 0.19, mid_y + h * 0.12), Vector2(cx + w * 0.19, mid_y + h * 0.12),
				Vector2(cx - w * 0.30, mid_y + h * 0.24), Vector2(cx + w * 0.30, mid_y + h * 0.24),
			]
			for i in range(pts.size()):
				balls.append(BallState.new(i + 1, pts[i]))

		"rail_corridor":
			# 10 balls arranged in two clean mirrored vertical lanes along left & right channels
			balls.append(BallState.new(0, Vector2(cx, y0 + h * 0.80)))
			var lx: float = x0 + w * 0.23
			var rx: float = x0 + w * 0.77
			var row_fracs: Array[float] = [0.18, 0.31, 0.44, 0.57, 0.70]
			var bid: int = 1
			for frac in row_fracs:
				balls.append(BallState.new(bid, Vector2(lx, y0 + h * frac)))
				bid += 1
				balls.append(BallState.new(bid, Vector2(rx, y0 + h * frac)))
				bid += 1

		"pocket_guards":
			# 10 balls: 6 symmetrically guarding each pocket mouth + 4 in a crisp center diamond
			balls.append(BallState.new(0, Vector2(cx, y0 + h * 0.74)))
			var mid_y: float = y0 + h * 0.50
			var pts: Array[Vector2] = [
				# 4 corner pocket guards
				Vector2(x0 + w * 0.19, y0 + h * 0.12), Vector2(x0 + w * 0.81, y0 + h * 0.12),
				Vector2(x0 + w * 0.19, y0 + h * 0.88), Vector2(x0 + w * 0.81, y0 + h * 0.88),
				# 2 side pocket guards
				Vector2(x0 + w * 0.17, mid_y),         Vector2(x0 + w * 0.83, mid_y),
				# 4 center diamond balls
				Vector2(cx, y0 + h * 0.28),            Vector2(cx, y0 + h * 0.50),
				Vector2(cx - w * 0.16, y0 + h * 0.39), Vector2(cx + w * 0.16, y0 + h * 0.39),
			]
			for i in range(pts.size()):
				balls.append(BallState.new(i + 1, pts[i]))

	return balls
