class_name SurfaceGraph
extends RefCounted
## The surfaces a crawling body can walk on, built from a TileMapLayer.
##
## Every exposed tile face (a solid cell next to an empty one) is linked with its
## neighbours into closed loops: a crawler that can't jump or fall can only ever move
## forward or backward along the loop it is on.
##
## Each loop is turned into a path for the crawler's *center*: straight segments
## along runs of faces (offset by half the body height), joined by corner segments
## (outside corner: pivot around the corner; inside corner: short slide).
## A position on a loop is its arc length `s` along that path.

## One straight run or corner of a loop's path.
class Segment:
	var straight := true
	var a := Vector2.ZERO        # center at start
	var b := Vector2.ZERO        # center at end
	var rot_a := 0.0
	var rot_b := 0.0
	var n_a := Vector2.UP        # surface normal at start / end
	var n_b := Vector2.UP
	var pivot := Vector2.ZERO    # outside corners rotate around this point
	var outside := false
	var s0 := 0.0                # arc length where the segment starts
	var length := 0.0

class Loop:
	var segments: Array[Segment] = []
	var length := 0.0

var loops: Array[Loop] = []

static var _cache := {}

## Shared graph for `tm` and a body whose box is `half` (x: along surface, y: away from it).
static func for_tilemap(tm: TileMapLayer, half: Vector2) -> SurfaceGraph:
	var key := "%d:%s" % [tm.get_instance_id(), half]
	if not _cache.has(key) or not is_instance_valid(tm):
		var g := SurfaceGraph.new()
		g._build(tm, half)
		_cache[key] = g
	return _cache[key]

# ---------------------------------------------------------------- queries

## Center position, rotation and surface normal at arc length `s` on `loop`.
## `straight` is false while going around a corner.
func pose_at(loop: int, s: float) -> Dictionary:
	var lp := loops[loop]
	s = fposmod(s, lp.length)
	var seg := _segment_at(lp, s)
	var k := 0.0 if seg.length <= 0.0 else clampf((s - seg.s0) / seg.length, 0.0, 1.0)
	var pos: Vector2
	if seg.straight or not seg.outside:
		pos = seg.a.lerp(seg.b, k)
	else:
		pos = seg.pivot + (seg.a - seg.pivot).rotated(_turn(seg) * k)
	return {
		pos = pos,
		rot = seg.rot_a + _turn(seg) * k,
		n = seg.n_a if k < 0.5 else seg.n_b,
		straight = seg.straight,
	}

## Arc length on `loop` whose center is closest to `point`.
func closest_s(loop: int, point: Vector2) -> float:
	var best_s := 0.0
	var best_d := INF
	for seg in loops[loop].segments:
		var k := 0.0
		if seg.length > 0.0:
			if seg.straight:
				var ab := seg.b - seg.a
				k = clampf((point - seg.a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			else:
				k = 0.5
		var d := point.distance_squared_to(seg.a.lerp(seg.b, k))
		if d < best_d:
			best_d = d
			best_s = seg.s0 + seg.length * k
	return best_s

## Where to stop for target arc length `s`: only on a straight run where at least
## `min_contact` px of the body's side is on the surface (never hanging over an edge
## or part-way round a corner). If `s` isn't such a spot, picks whichever of the two
## nearest ones (before / after the corner) is closer to `point`.
func stop_s(loop: int, s: float, point: Vector2, min_contact: float) -> float:
	var lp := loops[loop]
	s = fposmod(s, lp.length)
	var count := lp.segments.size()
	var i := _segment_index(lp, s)
	var back: float   # last valid spot before the corner
	var fwd: float    # first valid spot after it
	if lp.segments[i].straight:
		back = _valid_end(lp, i, min_contact)
		if s <= back:
			return s
		fwd = lp.segments[(i + 2) % count].s0
	else:
		back = _valid_end(lp, posmod(i - 1, count), min_contact)
		fwd = lp.segments[(i + 1) % count].s0
	var p_back: Vector2 = pose_at(loop, back).pos
	var p_fwd: Vector2 = pose_at(loop, fwd).pos
	var d_back := p_back.distance_squared_to(point)
	var d_fwd := p_fwd.distance_squared_to(point)
	return back if d_back <= d_fwd else fwd

## End of the part of straight segment `i` with at least `min_contact` px of contact.
## Before an outside corner the body walks off the edge, so contact drops 1:1 near the end.
func _valid_end(lp: Loop, i: int, min_contact: float) -> float:
	var seg := lp.segments[i]
	var cut := min_contact if lp.segments[(i + 1) % lp.segments.size()].outside else 0.0
	return seg.s0 + maxf(seg.length - cut, 0.0)

## Find which loop a body with center `point` standing on a surface with normal `n`
## is on. Returns [loop, s], or [-1, 0.0] if none is close.
func locate(point: Vector2, n: Vector2, max_dist := 8.0) -> Array:
	var best := [-1, 0.0]
	var best_d := max_dist * max_dist
	for li in loops.size():
		for seg in loops[li].segments:
			if not seg.straight or not seg.n_a.is_equal_approx(n):
				continue
			var ab := seg.b - seg.a
			var k := 0.0 if ab == Vector2.ZERO else clampf((point - seg.a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			var d := point.distance_squared_to(seg.a.lerp(seg.b, k))
			if d < best_d:
				best_d = d
				best = [li, seg.s0 + seg.length * k]
	return best

func loop_length(loop: int) -> float:
	return loops[loop].length

# ---------------------------------------------------------------- building

func _build(tm: TileMapLayer, half: Vector2) -> void:
	# 1) Exposed faces, oriented so that walking along a face its outward normal n
	#    is on the left of the walking direction t = (-n.y, n.x), in grid corners.
	var starts := {}   # Vector2i corner -> Array of face indices starting there
	var faces: Array = []
	for cell: Vector2i in tm.get_used_cells():
		for n: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if tm.get_cell_source_id(cell + n) != -1:
				continue
			var a: Vector2i
			var b: Vector2i
			match n:
				Vector2i.UP:    a = cell;                    b = cell + Vector2i(1, 0)
				Vector2i.DOWN:  a = cell + Vector2i(1, 1);   b = cell + Vector2i(0, 1)
				Vector2i.LEFT:  a = cell + Vector2i(0, 1);   b = cell
				Vector2i.RIGHT: a = cell + Vector2i(1, 0);   b = cell + Vector2i(1, 1)
			starts.get_or_add(a, []).append(faces.size())
			faces.append({a = a, b = b, n = n})

	# 2) Link faces into loops. At an ambiguous corner prefer: inside turn, straight, outside turn.
	var used := {}
	for first in faces.size():
		if used.has(first):
			continue
		var chain: Array = []
		var f: int = first
		while not used.has(f):
			used[f] = true
			chain.append(faces[f])
			var n: Vector2i = faces[f].n
			var t := Vector2i(-n.y, n.x)
			var next := -1
			for want: Vector2i in [-t, n, t]:
				for cand: int in starts.get(faces[f].b, []):
					if faces[cand].n == want:
						next = cand
						break
				if next != -1:
					break
			if next == -1:
				break   # open chain (shouldn't happen for tile outlines)
			f = next
		if chain.size() >= 4:
			_add_loop(tm, chain, half)

## Turn a chain of faces into a center path.
func _add_loop(tm: TileMapLayer, chain: Array, half: Vector2) -> void:
	# Merge consecutive faces with the same normal into runs; start at a corner.
	var start := 0
	for i in chain.size():
		if chain[i].n != chain[i - 1].n:
			start = i
			break
	var runs: Array = []   # {n, t, k0, k1} with world corner points
	for j in chain.size():
		var face: Dictionary = chain[(start + j) % chain.size()]
		var a := _corner(tm, face.a)
		var b := _corner(tm, face.b)
		if runs.is_empty() or runs[-1].n != Vector2(face.n):
			var n := Vector2(face.n)
			runs.append({n = n, t = Vector2(-n.y, n.x), k0 = a, k1 = b})
		else:
			runs[-1].k1 = b

	var lp := Loop.new()
	var h := half.y + 0.5   # keep a hair off the surface
	var w := half.x
	var count := runs.size()
	for i in count:
		var r: Dictionary = runs[i]
		var nxt: Dictionary = runs[(i + 1) % count]
		var outside_next: bool = nxt.n.is_equal_approx(r.t)
		# Straight segment: from half a width past the previous corner, to half a
		# width before an inside corner / past an outside corner.
		var foot_a: Vector2 = r.k0 + r.t * w
		var foot_b: Vector2 = r.k1 + r.t * w if outside_next else r.k1 - r.t * w
		if (foot_b - foot_a).dot(r.t) < 0.0:
			foot_b = foot_a
		var seg := Segment.new()
		seg.a = foot_a + r.n * h
		seg.b = foot_b + r.n * h
		seg.n_a = r.n
		seg.n_b = r.n
		seg.rot_a = r.n.angle() + PI / 2.0
		seg.rot_b = seg.rot_a
		seg.length = seg.a.distance_to(seg.b)
		_append(lp, seg)

		# Corner segment to the next run.
		var nxt_a: Vector2 = nxt.k0 + nxt.t * w + nxt.n * h
		var c := Segment.new()
		c.straight = false
		c.outside = outside_next
		c.a = seg.b
		c.b = nxt_a
		c.pivot = r.k1
		c.n_a = r.n
		c.n_b = nxt.n
		c.rot_a = seg.rot_a
		c.rot_b = nxt.n.angle() + PI / 2.0
		c.length = (c.a - c.pivot).length() * PI / 2.0 if c.outside else c.a.distance_to(c.b)
		_append(lp, c)
	loops.append(lp)

func _append(lp: Loop, seg: Segment) -> void:
	seg.s0 = lp.length
	lp.segments.append(seg)
	lp.length += seg.length

## World position of grid corner `p` (top-left corner of cell p).
static func _corner(tm: TileMapLayer, p: Vector2i) -> Vector2:
	return tm.to_global(Vector2(p) * Vector2(tm.tile_set.tile_size))

static func _turn(seg: Segment) -> float:
	return wrapf(seg.rot_b - seg.rot_a, -PI, PI)

static func _segment_at(lp: Loop, s: float) -> Segment:
	return lp.segments[_segment_index(lp, s)]

static func _segment_index(lp: Loop, s: float) -> int:
	# Binary search on s0.
	var lo := 0
	var hi := lp.segments.size() - 1
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if lp.segments[mid].s0 <= s:
			lo = mid
		else:
			hi = mid - 1
	return lo
