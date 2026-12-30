class_name Buildings
extends RefCounted
## 성, 탑, 건물을 비스듬한 입체 도형으로 조립한다. 레벨이 오르면 층, 탑, 장식이 늘어난다.
## 새 건물 그림: paint()에 id와 같은 이름의 함수 b_<id>(l) 를 만든다. 없으면 천막이 그려진다.
## 팔레트 문자열 "abc" = 밝은 면(위), 왼쪽 면, 오른쪽 면

const W := 64
const H := 84
const CX := 32
const CY := 66  # 바닥 칸의 가운데가 놓이는 높이

const S := 0.86  # 건물 전체 크기

static var img: Image

static func paint(id: String, lvl: int = 1) -> Image:
	img = Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	var made := false
	for m in _names():
		if m == "b_" + id: made = true
	if made: Callable(Buildings, "b_" + id).call(lvl)
	else: b_default(lvl)
	return img

static var _list: Array = []
static func _names() -> Array:
	if _list.is_empty(): _list = (Buildings as GDScript).get_script_method_list().map(func(m): return m.name)
	return _list

# ---------------------------------------------------------------- 도형

static func col(ch: String) -> Color: return Art.PAL[ch]

static func at(x: float, y: float, z: float) -> Vector2:
	return Vector2(CX + (x - y) * S, CY + ((x + y) / 2.0 - z) * S)

static func px(p: Vector2, ch: String, w: int = 1, h: int = 1) -> void:
	img.fill_rect(Rect2i(int(roundf(p.x)), int(roundf(p.y)), w, h), col(ch))

static func poly(pts: Array, ch: String) -> void:
	var c := col(ch)
	var top := 999.0
	var bot := -999.0
	for p: Vector2 in pts:
		top = minf(top, p.y)
		bot = maxf(bot, p.y)
	for y in range(maxi(0, floori(top)), mini(img.get_height() - 1, ceili(bot)) + 1):
		var lo := 999.0
		var hi := -999.0
		var yy := clampf(y, top, bot)
		for i in pts.size():
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % pts.size()]
			if (yy < minf(a.y, b.y)) or (yy > maxf(a.y, b.y)): continue
			if absf(a.y - b.y) < 0.01:
				lo = minf(lo, minf(a.x, b.x))
				hi = maxf(hi, maxf(a.x, b.x))
			else:
				var x := a.x + (b.x - a.x) * (yy - a.y) / (b.y - a.y)
				lo = minf(lo, x)
				hi = maxf(hi, x)
		if hi >= lo: img.fill_rect(Rect2i(roundi(lo), y, maxi(1, roundi(hi) - roundi(lo)), 1), c)

static func line(a: Vector2, b: Vector2, ch: String, gap: int = 1, on: int = 1) -> void:
	var n := maxi(1, int(maxf(absf(b.x - a.x), absf(b.y - a.y))))
	for i in n + 1:
		if i % gap < on: px(a.lerp(b, float(i) / n), ch)

static func box(x: float, y: float, w: float, d: float, z: float, h: float, p: String, brick: bool = true) -> void:
	poly([at(x - w, y + d, z), at(x + w, y + d, z), at(x + w, y + d, z + h), at(x - w, y + d, z + h)], p[1])
	poly([at(x + w, y + d, z), at(x + w, y - d, z), at(x + w, y - d, z + h), at(x + w, y + d, z + h)], p[2])
	poly([at(x - w, y - d, z + h), at(x + w, y - d, z + h), at(x + w, y + d, z + h), at(x - w, y + d, z + h)], p[0])
	line(at(x + w, y + d, z + h), at(x - w, y + d, z + h), p[0])
	if brick and h >= 6:
		for k in range(3, int(h), 4):
			line(at(x - w + (k % 8) / 2.0, y + d, z + k), at(x + w - 1, y + d, z + k), p[2], 6, 3)
			line(at(x + w, y + d - 2, z + k), at(x + w, y - d + 1, z + k), "k", 7, 2)

static func roof(x: float, y: float, w: float, d: float, z: float, h: float, p: String) -> void:
	var tip := at(x, y, z + h)
	poly([at(x - w, y - d, z), at(x - w, y + d, z), tip], p[0])
	poly([at(x - w, y + d, z), at(x + w, y + d, z), tip], p[1])
	poly([at(x + w, y + d, z), at(x + w, y - d, z), tip], p[2])
	line(at(x + w, y + d, z), tip, p[0])

static func cyl(x: float, y: float, r: float, z: float, h: float, p: String) -> void:
	r *= S
	h *= S
	var c := at(x, y, z)
	var rx := int(r * 1.35)
	for i in range(-rx, rx + 1):
		var arc := int(sqrt(maxf(0, 1.0 - float(i * i) / (rx * rx + 0.5))) * rx * 0.5)
		img.fill_rect(Rect2i(int(c.x) + i, int(c.y) + arc - int(h), 1, int(h) + 1), col(p[0] if i < -rx * 0.45 else (p[1] if i < rx * 0.35 else p[2])))
		img.fill_rect(Rect2i(int(c.x) + i, int(c.y) - int(h) - arc, 1, arc * 2 + 1), col(p[0] if i < rx * 0.5 else p[1]))

static func cone(x: float, y: float, r: float, z: float, h: float, p: String) -> void:
	r *= S
	h = maxf(3, h * S)
	var c := at(x, y, z)
	var rx := r * 1.35 + 1
	for k in int(h):
		var w := int(rx * (1.0 - float(k) / h))
		for i in range(-w, w + 1):
			var dip := int(sqrt(maxf(0, 1.0 - float(i * i) / (rx * rx + 0.5))) * rx * 0.45) if k == 0 else 0
			img.fill_rect(Rect2i(int(c.x) + i, int(c.y) - k, 1, 1 + dip), col(p[0] if i < -w * 0.35 else (p[1] if i < w * 0.4 else p[2])))

static func ball(p: Vector2, r: int, c: String) -> void:
	r = maxi(1, roundi(r * S))
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y > r * r + r * 0.6: continue
			px(p + Vector2(x, y), c[0] if x + y < -r * 0.6 else (c[1] if x + y < r * 0.6 else c[2]))

static func crenel(x: float, y: float, w: float, d: float, z: float, ch: String) -> void:
	for k in range(int(-w), int(w) + 1, 4): px(at(x + k, y + d, z) - Vector2(0, 2), ch, 2, 3)
	for k in range(int(-d), int(d) + 1, 4): px(at(x + w, y + k, z) - Vector2(0, 2), ch, 2, 3)

static func door(x: float, y: float, w: float, h: float, ch: String, frame: String = "k") -> void:
	poly([at(x - w - 1, y, 0), at(x + w + 1, y, 0), at(x + w + 1, y, h), at(x, y, h + 3), at(x - w - 1, y, h)], frame)
	poly([at(x - w, y, 0), at(x + w, y, 0), at(x + w, y, h - 1), at(x - w, y, h - 1)], ch)

static func window(x: float, y: float, z: float, ch: String) -> void:
	px(at(x, y, z) - Vector2(1, 1), "k", 3, 5)
	px(at(x, y, z), ch, 1, 3)

static func flag(p: Vector2, h: int, ch: String) -> void:
	h = maxi(5, roundi(h * S))
	px(p - Vector2(0, h), "W", 1, h)
	px(p - Vector2(-1, h), ch, 6, 2)
	px(p - Vector2(-1, h - 2), ch, 4, 1)

static func flame(p: Vector2, h: int) -> void:
	h = maxi(5, roundi(h * S))
	for r in h:
		var k := float(r) / h
		var w := maxi(0, int((0.95 - absf(k - 0.68) * 1.35) * h * 0.38))
		px(p + Vector2(-w, r - h), "r" if k > 0.8 else "o", w * 2 + 1, 1)
		if w > 1 and k > 0.35: px(p + Vector2(-w + 1, r - h), "y", w * 2 - 1, 1)
		if w > 2 and k > 0.6: px(p + Vector2(-1, r - h), "w", 3, 1)

static func gem(p: Vector2, h: int, c: String) -> void:
	h = maxi(4, roundi(h * S))
	for r in h:
		var w := int((r if r < h * 0.6 else h - r) * 0.55) + 1
		px(p + Vector2(-w, r - h), c[0], w, 1)
		px(p + Vector2(0, r - h), c[1] if r < h * 0.6 else c[2], w, 1)

static func gold_trim(x: float, y: float, w: float, d: float, z: float) -> void:
	line(at(x - w, y + d, z), at(x + w, y + d, z), "y")
	line(at(x + w, y + d, z), at(x + w, y - d, z), "o")

static func pad(ch: String, edge: String, r: float = 14) -> void:
	box(0, 0, r, r, 0, 1, ch + edge + edge, false)

static func glow_dots(c: String, list: Array) -> void:
	for p in list: px(at(p[0], p[1], p[2]), c, 2, 2)

# ---------------------------------------------------------------- 성: 1 본채, 2 양옆 탑, 3 네 모서리 탑과 금장식

static func fort(l: int, wall: String, top: String, kind: String, glow: String, banner: String) -> void:
	var w: float = [9, 11, 13][l - 1]
	var h: float = [9, 12, 14][l - 1]
	var t: float = [0, 18, 24][l - 1]
	if l == 3: _turret(-w, -w, t, wall, top, kind)
	box(0, 0, w, w, 0, h, wall)
	if kind == "crenel" or kind == "cone": crenel(0, 0, w, w, h, wall[0])
	if l == 3: gold_trim(0, 0, w, w, h - 1)
	var kh: float = [10, 13, 18][l - 1]
	box(-1, -1, w * 0.5, w * 0.5, h, kh, wall)
	window(-2, w * 0.5 - 1, h + kh - 5, glow)
	if l > 1: window(-4, w * 0.5 - 1, h + kh - 9, glow)
	_cap(-1, -1, w * 0.5 + 1.5, h + kh, [9, 11, 14][l - 1], top, kind)
	if l > 1:
		_turret(-w, w, t, wall, top, kind)
		_turret(w, -w, t, wall, top, kind)
	door(0, w, 3, 6 + l, glow if l == 3 else "N")
	if l == 3:
		_turret(w, w, t - 5, wall, top, kind)
		flag(at(-w, w, t + 9), 6, banner)
		flag(at(w, -w, t + 9), 6, banner)
	flag(at(-1, -1, h + kh + [8, 10, 13][l - 1]), 5 + l, banner)

static func _turret(x: float, y: float, h: float, wall: String, top: String, kind: String) -> void:
	cyl(x, y, 3.2, 0, h, wall)
	_cap(x, y, 3.4, h, 9, top, kind, true)

static func _cap(x: float, y: float, r: float, z: float, h: float, p: String, kind: String, round_: bool = false) -> void:
	match kind:
		"cone":
			if round_: cone(x, y, r, z, h, p)
			else: roof(x, y, r, r, z, h, p)
		"spike": cone(x, y, r * 0.75, z, h * 1.5, p)
		"dome":
			ball(at(x, y, z + r * 0.7), int(r * 1.2), p)
			px(at(x, y, z + r * 2.0) - Vector2(0, 3), p[0], 1, 4)
		"flat": box(x, y, r, r, z, 3, p, false)

static func b_castle_steel(l: int) -> void: fort(l, "sSD", "cbB", "cone", "y", "r")
static func b_castle_bone(l: int) -> void:
	fort(l, "wWn", "ppP", "spike", "c", "p")
	var p := at(0, [9, 11, 13][l - 1], [15, 19, 22][l - 1])
	ball(p, 3 + l, "wwW")
	px(p + Vector2(-3, -1), "k", 2, 3)
	px(p + Vector2(1, -1), "k", 2, 3)
	px(p + Vector2(-2, 0), "c")
	px(p + Vector2(2, 0), "c")
	px(p + Vector2(-2, 3 + l / 2), "k", 1, 2)
	px(p + Vector2(0, 3 + l / 2), "k", 1, 2)
	px(p + Vector2(2, 3 + l / 2), "k", 1, 2)
static func b_castle_forest(l: int) -> void:
	var h: int = [14, 20, 26][l - 1]
	for r in [[-9, 5], [8, -7], [5, 9], [-8, -6]]: line(at(0, 0, 3), at(r[0], r[1], 0), "N", 1, 1)
	cyl(0, 0, 3 + l * 0.7, 0, h, "nnN")
	for r in [[-8, 6], [7, 6], [8, -5]]:
		line(at(r[0] * 0.4, r[1] * 0.4, 4), at(r[0], r[1], 0), "n")
		line(at(r[0] * 0.4, r[1] * 0.4, 3), at(r[0], r[1], -1), "N")
	var c := at(0, 0, h + 6)
	var big: int = [8, 9, 11][l - 1]
	if l > 1:
		ball(c + Vector2(-13, 4), 6 + l, "gGG")
		ball(c + Vector2(13, 4), 6 + l, "gGG")
	ball(c + Vector2(0, -2), big, "ggG")
	if l == 3:
		ball(c + Vector2(-9, -8), 7, "ggG")
		ball(c + Vector2(9, -8), 7, "ggG")
		ball(c + Vector2(0, -15), 7, "ygG")
	for i in 4 + l * 5: px(c + Vector2(sin(i * 2.4) * (4 + l * 5), cos(i * 3.1) * (4 + l * 2) - l * 2), "y" if i % 3 == 0 else "e", 2, 2 if l > 1 else 1)
	door(1, 4 + l, 2, 5 + l, "y", "N")
	if l == 3: glow_dots("c", [[-10, 8, 3], [10, 2, 4], [2, 13, 2]])
static func b_castle_fire(l: int) -> void:
	var h: int = [17, 24, 31][l - 1]
	var base: float = [10.3, 12, 13][l - 1]
	if l == 3: _turret(-13, -8, 20, "rRN", "yoR", "cone")
	for k in h:
		var w := lerpf(base * 1.6, 5 + l, pow(float(k) / h, 0.7))
		for i in range(-int(w), int(w) + 1):
			var dip := int(sqrt(maxf(0, 1.0 - i * i / (w * w + 1))) * w * 0.35) if k < 2 else 0
			img.fill_rect(Rect2i(CX + i, CY - k, 1, 1 + dip), col("D" if i < -w * 0.45 else ("N" if i < w * 0.35 else "k")))
	var top := Vector2(CX, CY - h)
	px(top + Vector2(-5 - l, 0), "o", 11 + l * 2, 3)
	px(top + Vector2(-3 - l, 0), "y", 7 + l * 2, 2)
	for s in [[-3, 0.6, 0], [2, 0.9, 1], [5, 0.5, 0]].slice(0, l + 0 if l < 3 else 3):
		for k in int(h * s[1]): px(top + Vector2(s[0] + int(sin(k * 0.5) * 1.5) + k * s[0] * 0.05, k + 2), "y" if k < h * 0.25 else ("o" if k < h * 0.6 else "r"), 2, 1)
	flame(top + Vector2(0, 2), [9, 13, 18][l - 1])
	if l > 1:
		_turret(-12, 12, 13 + l * 2, "rRN", "yoR", "cone")
		_turret(12, -12, 13 + l * 2, "rRN", "yoR", "cone")
	door(3, 13, 3, 5 + l, "o")
static func b_castle_frost(l: int) -> void:
	fort(l, "wcC", "wcC", "spike", "w", "b")
	for g in [[-12, 13, 8], [13, 11, 10], [14, -13, 7]].slice(0, l): gem(at(g[0], g[1], 0), g[2] + l * 2, "wcC")
static func b_castle_gold(l: int) -> void: fort(l, "wyo", "yyo", "dome", "r", "r")
static func b_castle_sand(l: int) -> void:
	var steps: int = [3, 4, 6][l - 1]
	for i in steps:
		var w := 14.0 - i * (10.0 / steps)
		box(0, 0, w, w, i * 5, 5, "yfF", false)
		line(at(-w, w, i * 5 + 2), at(w, w, i * 5 + 2), "F", 5, 3)
	roof(0, 0, 4, 4, steps * 5, 6 + l, "wyo")
	ball(at(0, 0, steps * 5 + 9 + l * 2), 1 + l, "wyo")
	if l > 1: for p in [[-15, 14], [14, -15]]:
		box(p[0], p[1], 1.5, 1.5, 0, 14 + l * 3, "yfF", false)
		roof(p[0], p[1], 2, 2, 14 + l * 3, 4, "wyo")
	door(0, 14, 3, 6, "C" if l == 3 else "k", "o")
static func b_castle_storm(l: int) -> void:
	fort(l, "SDB", "bBP", "spike", "y", "y")
	var p := at(-1, -1, [30, 38, 50][l - 1])
	ball(p, 2 + l, "wyo")
	if l > 1:
		line(p + Vector2(-9, -5), p + Vector2(-3, 0), "y", 3, 2)
		line(p + Vector2(9, -4), p + Vector2(3, 1), "y", 3, 2)
static func b_castle_clock(l: int) -> void:
	fort(l, "fnN", "oNk", "cone", "y", "o")
	var p := at(-1, [5, 6, 7][l - 1], [15, 20, 24][l - 1])
	ball(p, 3 + l, "yyo")
	ball(p, 2 + l, "wwW")
	px(p - Vector2(0, 1 + l), "k", 1, 2 + l)
	px(p, "k", 2 + l / 2, 1)
	if l > 1: ball(at(15, 3, 6), 3, "yoN")
	if l == 3:
		ball(at(-3, 15, 5), 4, "yoN")
		px(at(-3, 15, 5), "k", 2, 2)

# ---------------------------------------------------------------- 탑

static func post(l: int, p: String, r: float = 5.0) -> float:
	var h: float = [14, 21, 29][l - 1]
	box(0, 0, r + 3, r + 3, 0, 3, p)
	box(0, 0, r, r, 3, h, p)
	if l > 1: box(0, 0, r + 1, r + 1, 3 + h * 0.45, 3, p, false)
	box(0, 0, r + 2, r + 2, 3 + h, 3, p, false)
	if l == 3: gold_trim(0, 0, r + 2, r + 2, 4 + h)
	return h + 6

static func b_ballista(l: int) -> void:
	var z := post(l, "sSD")
	crenel(0, 0, 7, 7, z, "s")
	for i in ([0] if l < 3 else [-4, 4]):
		var c := at(i, -i, z + 5)
		line(c + Vector2(-9, -5), c + Vector2(9, 4), "n")
		line(c + Vector2(-9, -4), c + Vector2(9, 5), "N")
		line(c + Vector2(-2, 7), c + Vector2(6, -5), "b" if l == 1 else "y")
		px(c + Vector2(8, 4), "s", 3, 2)
	window(0, 5, 10, "y")
static func b_soultower(l: int) -> void:
	var z := post(l, "SDP")
	for c in [[-6, 6], [6, -6], [6, 6]]: cone(c[0], c[1], 1.2, z, 5 + l * 2, "ppP")
	ball(at(0, 0, z + 5 + l), 4 + l, "wcC")
	px(at(0, 0, z + 6 + l) + Vector2(-2, 0), "k", 1, 2)
	px(at(0, 0, z + 6 + l) + Vector2(2, 0), "k", 1, 2)
	window(0, 5, 10, "c")
static func b_thorntower(l: int) -> void:
	pad("n", "N", 9)
	var h: int = [19, 28, 36][l - 1]
	for s in l + 1:
		for k in h:
			var x := sin(k * 0.28 + s * 2.2) * (3.0 + l)
			px(Vector2(CX + x - 1, CY - k), "g", 2, 1)
			px(Vector2(CX + x + 1, CY - k), "G", 2, 1)
			if k % 7 == s * 2 % 7: px(Vector2(CX + x + (4 if s % 2 else -4), CY - k - 1), "w", 2, 2)
	ball(Vector2(CX, CY - h - 1), 4 + l, "erR")
	px(Vector2(CX - 2, CY - h - 2), "y", 4, 2)
	if l > 1: ball(Vector2(CX - 11, CY - h * 0.55), 3 + l / 3, "erR")
	if l == 3: ball(Vector2(CX + 12, CY - h * 0.7), 4, "erR")
static func b_firetower(l: int) -> void:
	var z := post(l, "DNk")
	for c in [[-5, 5], [5, -5]].slice(0, 0 if l == 1 else 2): flame(at(c[0], c[1], z), 8 + l)
	flame(at(0, 0, z - 2), 12 + l * 3)
	window(0, 5, 9, "o")
	if l > 1: window(0, 5, 17, "o")
static func b_frosttower(l: int) -> void:
	var z := post(l, "wcC", 4.0)
	gem(at(0, 0, z), 12 + l * 4, "wcb")
	for c in [[-6, 6], [6, -6], [7, 7]].slice(0, l): gem(at(c[0] * 1.5, c[1] * 1.5, 0), 7 + l * 2, "wcC")
static func b_cannon(l: int) -> void:
	box(0, 0, 9, 9, 0, 4 + l * 3, "fnN")
	crenel(0, 0, 9, 9, 4 + l * 3, "f")
	if l == 3: gold_trim(0, 0, 9, 9, 12)
	for i in ([0] if l == 1 else [-5, 5]):
		var c := at(i, -i, 9 + l * 3)
		for k in 9 + l:
			px(c + Vector2(k - 5, k / 2.0 - 5), "D", 4, 5)
			px(c + Vector2(k - 5, k / 2.0 - 5), "S", 3, 1)
		px(c + Vector2(4 + l, 1 + l / 2), "k", 3, 4)
		if l > 1: px(c + Vector2(-1, -4), "y", 1, 5)
		ball(c + Vector2(-3, 3), 3, "yon")
static func b_obelisk(l: int) -> void:
	var h: float = [18, 27, 36][l - 1]
	box(0, 0, 8, 8, 0, 3, "yfF")
	if l > 1: box(0, 0, 6, 6, 3, 3, "yfF")
	box(0, 0, 3.5, 3.5, 3, h, "yfF", false)
	for k in range(7, int(h), 5): px(at(0, 3.5, k), "C" if l > 1 else "F", 2, 2)
	roof(0, 0, 3.5, 3.5, h + 3, 7, "wyo")
	ball(at(0, 0, h + 13), 1 + l, "wyo")
	if l == 3: for c in [[-11, 9], [9, -11]]:
		box(c[0], c[1], 1.5, 1.5, 0, 14, "yfF", false)
		roof(c[0], c[1], 2, 2, 14, 4, "wyo")
static func b_sphinx(l: int) -> void:
	box(2, 0, 13, 6, 0, 6 + l, "yfF")
	box(8, 0, 4, 7, 0, 3, "yfF", false)
	var z := 6.0 + l
	box(4, 0, 4.5, 5, z, 9 + l * 2, "yfF", false)
	var p := at(4, 5, z + 6 + l)
	px(p + Vector2(-3, -1), "k", 2, 2)
	px(p + Vector2(2, 1), "k", 2, 2)
	for s in [-1, 1]:
		for k in 8 + l: px(at(4, 0, z + 8 + l * 2) + Vector2(s * (8 + k / 4), k - 1), "C" if k % 3 == 0 else "y", 3, 1)
	box(4, 0, 5, 5.5, z + 9 + l * 2, 3, "yyo", false)
	if l > 1: ball(at(4, 0, z + 17 + l * 3), 2 + l, "wyo")
	if l == 3: gold_trim(2, 0, 13, 6, 8)
static func b_teslatower(l: int) -> void:
	var z := post(l, "SDB", 4.0)
	for k in 2 + l: cyl(0, 0, 4.0 - k * 0.5, z + k * 4, 2, "yoN")
	cyl(0, 0, 1.2, z, 6 + l * 4, "sSD")
	var p := at(0, 0, z + 10 + l * 4)
	ball(p, 3 + l, "wyo")
	for a in l + 1: line(p, p + Vector2.from_angle(a * 2.1 + 0.4) * (8 + l * 2), "y", 3, 2)
static func b_autoturret(l: int) -> void:
	box(0, 0, 8, 8, 0, 4, "fnN")
	cyl(0, 0, 5, 4, 4 + l * 4, "sSD")
	var z := 9.0 + l * 4
	ball(at(0, 0, z + 3), 5 + l, "yon")
	for i in l:
		var c := at(0, 0, z + 5 - i * 4)
		line(c, c + Vector2(13, 6), "S")
		line(c + Vector2(0, 1), c + Vector2(13, 7), "D")
		px(c + Vector2(13, 6), "k", 2, 2)
	px(at(0, 0, z + 3) - Vector2(3, 3), "w", 2, 2)

# ---------------------------------------------------------------- 건물

static func house(x: float, y: float, w: float, h: float, wall: String, top: String, rh: float = 9) -> void:
	box(x, y, w, w, 0, h, wall)
	roof(x, y, w + 2, w + 2, h, rh, top)

static func b_default(l: int) -> void:
	roof(0, 0, 9 + l, 9 + l, 0, 14 + l * 5, "wWn")
	flag(at(0, 0, 13 + l * 5), 6, "r")
static func b_farm(l: int) -> void:
	pad("y", "n")
	for i in range(-12, 13, 4): line(at(i, -13, 1), at(i, 13, 1), "o", 3, 2)
	if l == 3:
		cyl(-9, -7, 4, 0, 22, "sSD")
		cone(-9, -7, 4, 22, 7, "rrR")
	house(-1 if l > 1 else -3, -3, 4.0 + l, 6 + l * 2, "erR", "wWn")
	door(-1, 2 + l, 2, 5, "N", "w")
	if l > 1: house(9, 6, 3, 5, "erR", "wWn", 6)
	for i in l * 3: px(at(-12 + i * 3, 12, 2), "y", 2, 5)
static func b_forge(l: int) -> void:
	pad("S", "D")
	box(-8, -8, 3, 3, 0, 18 + l * 7, "SDk")
	if l == 3: box(7, -9, 2.5, 2.5, 0, 28, "SDk")
	house(-1, -1, 6.0 + l, 7 + l * 2, "sSD", "orR", 7 + l)
	door(-1, 5 + l, 3, 6 + l, "o")
	px(at(-1, 6 + l, 3), "y", 2, 3)
	box(11, 10, 2.5, 1.5, 0, 4, "sSD", false)
	if l > 1:
		flame(at(-8, -8, 17 + l * 7), 6 + l * 2)
		px(at(4, 13, 6), "s", 1, 6)
		px(at(6, 13, 5), "y", 3, 1)
static func b_graveyard(l: int) -> void:
	pad("G", "N")
	var spots := [[-7, 5], [4, 7], [8, -3], [-3, -6], [0, 0], [-10, -3], [9, 9]]
	if l == 3:
		house(-6, -7, 5, 12, "SDP", "ppP", 9)
		door(-6, -2, 2, 7, "c")
	for i in 1 + l * 2:
		var s: Array = spots[i] if l < 3 or i > 0 else [2, 11]
		if l == 3 and i in [3, 5]: continue
		box(s[0], s[1], 2.6, 1, 0, 8 + (i % 2) * 2, "sSD", false)
		px(at(s[0], s[1] + 1, 6), "D", 1, 3)
	if l > 1:
		px(at(12, -10, 18), "N", 1, 18)
		line(at(12, -10, 14), at(12, -10, 17) + Vector2(-6, 0), "N")
		line(at(12, -10, 17), at(12, -10, 17) + Vector2(6, -4), "N")
	glow_dots("c", [[12, 12, 3], [-12, 11, 5], [3, -11, 8]].slice(0, l))
static func b_pit(l: int) -> void:
	pad("n", "N")
	var c := at(0, 0, 1)
	for y in range(-6 - l, 7 + l):
		var w := int((13 + l * 2) * sqrt(1.0 - float(y * y) / ((7 + l) * (7 + l))))
		px(c + Vector2(-w, y), "k", w * 2, 1)
		if w > 4: px(c + Vector2(-w + 3, y + 1), "P", w * 2 - 6, 1)
	for i in l * 2:
		var p := c + Vector2(cos(i * 2.4 + 0.5) * (5 + l * 2), sin(i * 2.4 + 0.5) * 4)
		ball(p, 2 + (1 if i == 0 else 0), "wwW")
		px(p + Vector2(-1, 0), "k")
		px(p + Vector2(1, 0), "k")
	for i in l + 1: px(c + Vector2(-10 + i * 7, -5 - l * 3), "w", 2, 6 + l * 3)
	if l == 3: glow_dots("c", [[-3, 2, 6], [4, -2, 8], [0, 6, 4]])
static func b_spring(l: int) -> void:
	pad("g", "G")
	cyl(0, 0, 7 + l, 0, 4, "sSD")
	cyl(0, 0, 5.5 + l, 3, 1, "cCC")
	if l > 1:
		cyl(0, 0, 1.6, 4, 8, "sSD")
		cyl(0, 0, 4.5, 12, 2, "sSD")
		cyl(0, 0, 3.4, 13.5, 1, "cCC")
	if l == 3:
		cyl(0, 0, 1.3, 14, 7, "sSD")
		cyl(0, 0, 2.8, 21, 2, "yyo")
	var top := at(0, 0, [4, 14, 23][l - 1])
	px(top - Vector2(1, 4 + l), "c", 2, 5 + l)
	for s in [-1, 1]: for k in 5 + l * 2: px(top + Vector2(s * (2 + k * 0.7), -4 - l + k * k * 0.18), "w" if k % 3 == 0 else "c", 1, 2)
	for i in l * 3: px(at(cos(i * 1.9) * 12, sin(i * 1.9) * 12, 2), "e" if i % 2 else "y", 2, 2)
static func b_vines(l: int) -> void:
	pad("G", "N")
	for i in 5 + l * 5:
		var p := at(-11 + (i * 7) % 23, -11 + (i * 11) % 23, 1)
		var h := 4 + l * 3 + i % 4
		for k in h: px(p + Vector2(sin(k * 0.7 + i) * 2, -k), "g" if i % 2 else "G", 2, 1)
		if i % 4 < l: ball(p - Vector2(0, h), 1 + l / 2, "eer" if i % 3 else "wyy")
	if l == 3: ball(at(0, 0, 18), 6, "erR"); px(at(0, 0, 18) - Vector2(3, 0), "w", 7, 2)
static func b_altar(l: int) -> void:
	for i in l + 1: box(0, 0, 13 - i * 3, 13 - i * 3, i * 4, 4, "SDk" if i < l else "orR", i < l)
	flame(at(0, 0, l * 4 + 3), 13 + l * 4)
	for c in [[-12, 12], [12, -12], [12, 12]].slice(0, l):
		box(c[0], c[1], 1, 1, 0, 9 + l * 2, "nNN", false)
		flame(at(c[0], c[1], 8 + l * 2), 7 + l)
static func b_icewell(l: int) -> void:
	pad("w", "c")
	cyl(0, 0, 6 + l * 0.7, 0, 6, "wcC")
	cyl(0, 0, 4.5 + l * 0.7, 6, 0, "bBB")
	for c in [[-10, 9], [10, -8], [11, 9], [-9, -8], [0, 13]].slice(0, l * 2 - 1): gem(at(c[0], c[1], 0), 7 + l * 3, "wcC")
	if l > 1:
		px(at(-7, 7, 22) , "n", 2, 22)
		px(at(7, -7, 22), "n", 2, 22)
		roof(0, 0, 8, 8, 20, 8, "wcC")
	if l == 3: gem(at(0, 0, 28), 14, "wcb")
static func b_market(l: int) -> void:
	pad("f", "F")
	var stalls := [[-6, -5, "wrR"], [6, 5, "ybB"], [-6, 8, "wgG"]]
	if l == 3: stalls = [[-7, -7, "yoR"]] + stalls.slice(1)
	for i in l:
		var s: Array = stalls[i]
		var k := 5.0 if not (l == 3 and i == 0) else 6.5
		box(s[0], s[1], k, k, 0, 4 if k < 6 else 14, "fnN")
		if k < 6: for c in [[-k, k], [k, -k], [k, k]]: px(at(s[0] + c[0], s[1] + c[1], 11), "N", 1, 11)
		roof(s[0], s[1], k + 1.5, k + 1.5, 11 if k < 6 else 14, 6, s[2])
		px(at(s[0], s[1] + k, 5), "y", 2, 2)
		px(at(s[0] + 3, s[1] + k, 5), "e", 2, 2)
static func b_caravan(l: int) -> void:
	pad("f", "F")
	house(-3, -3, 6.0 + l, 9 + l * 5, "wfn", "yoN", 8 + l)
	for f in l + 0:
		window(-6, 3 + l, 7 + f * 5, "y")
		window(0, 3 + l, 7 + f * 5, "y")
	door(-3, 3 + l, 2, 5, "N", "y")
	for i in l * 2: box(11 - (i % 2) * 5, 10 - (i / 2) * 6, 2, 2, 0, 4, "ynN" if i % 2 else "fnN", false)
	if l > 1: flag(at(-3, -3, 17 + l * 6), 7, "y")
	if l == 3: ball(at(11, 11, 6), 3, "wyo")
static func b_dragonvault(l: int) -> void:
	pad("S", "D")
	box(0, 0, 10 + l, 10 + l, 0, 10 + l * 3, "yoN")
	gold_trim(0, 0, 10 + l, 10 + l, 8 + l * 3)
	roof(0, 0, 12 + l, 12 + l, 10 + l * 3, 7 + l * 2, "erR")
	door(0, 10 + l, 4, 8 + l, "y", "k")
	var p := at(0, 0, 16 + l * 5)
	for s in [-1, 1]:
		for k in 6 + l * 3: px(p + Vector2(s * (3 + k), -k * 0.6 + 2), "r", 2, maxi(1, 8 + l - k / 2))
	ball(p - Vector2(0, 3), 3 + l, "erR")
	px(p + Vector2(-2, -4), "y", 2, 2)
	px(p + Vector2(2, -4), "y", 2, 2)
	for i in l * 4: px(at(-13 + i * 2.2, 14, 1), "y" if i % 2 else "w", 2, 2)
static func b_oasis(l: int) -> void:
	pad("y", "F")
	cyl(2, 2, 6 + l, 0, 1, "cCC")
	for c in [[-9, -4], [6, -9], [-7, 9]].slice(0, l):
		var h: int = 15 + l * 3
		for k in h: px(at(c[0], c[1], k) + Vector2(sin(k * 0.12) * 3, 0), "n" if k % 3 else "N", 2, 1)
		var t: Vector2 = at(c[0], c[1], h) + Vector2(sin(h * 0.12) * 3, 0)
		for a in 6: for k in 8: px(t + Vector2(cos(a * 1.05) * k, sin(a * 1.05) * k * 0.4 + k * k * 0.09 - 2), "g" if a % 2 else "G", 2, 1)
		px(t, "o", 3, 2)
	if l == 3: roof(9, 9, 5, 5, 0, 10, "wrR")
static func b_quicksand(l: int) -> void:
	pad("y", "F")
	var c := at(0, 0, 1)
	for r in range(12 + l, 1, -3):
		for i in 40:
			var a := i * TAU / 40
			px(c + Vector2(cos(a) * r * 1.3, sin(a) * r * 0.6), "F" if r % 2 else "o", 2, 1)
	px(c - Vector2(3, 1), "k", 6, 3)
	for i in l: box(-9 + i * 8, 9 - i * 9, 1.8, 1.8, 0, 7 + i * 4, "yfF", false)
	if l > 1:
		ball(c - Vector2(6, 6), 3, "wwW")
		px(c - Vector2(7, 6), "k", 1, 2)
		px(c - Vector2(5, 6), "k", 1, 2)
	if l == 3: for k in 14: px(c + Vector2(sin(k * 0.6) * (2 + k * 0.4) - 1, -k * 1.4), "y" if k % 2 else "o", 3 + k / 4, 1)
static func b_windmill(l: int) -> void:
	pad("g", "G")
	cyl(0, 0, 5 + l * 0.6, 0, 12 + l * 5, "wWn")
	cone(0, 0, 5 + l * 0.6, 12 + l * 5, 7 + l, "bbB")
	var p := at(0, 4, 13 + l * 5)
	var n := 4 if l < 3 else 6
	for a in n:
		var d := Vector2.from_angle(a * TAU / n + 0.4)
		for k in 9 + l * 3:
			px(p + d * k, "N")
			if k > 3: px(p + d * k + d.orthogonal() * 2, "w" if l < 3 else "y", 2, 2)
	px(p - Vector2(1, 1), "k", 3, 3)
	door(0, 5 + l * 0.6, 2, 5, "N")
	if l > 1: house(9, 9, 3, 4, "wWn", "bbB", 5)
static func b_gearworks(l: int) -> void:
	pad("n", "N")
	box(-3, -3, 6.0 + l, 6.0 + l, 0, 8 + l * 4, "fnN")
	box(-3, -3, 7.0 + l, 7.0 + l, 8 + l * 4, 2, "oNk", false)
	box(-8, -8, 2, 2, 8 + l * 4, 9, "SDk", false)
	for i in l:
		var p := at([3, -10, 8][i], [8, 9, -2][i], [6, 9, 14][i])
		var r := 4 + (l if i == 0 else 1)
		for a in 8: px(p + Vector2.from_angle(a * TAU / 8) * (r + 1) - Vector2(1, 1), "o", 3, 3)
		ball(p, r, "yoN")
		ball(p, r / 2, "NkN")
	if l == 3: gold_trim(-3, -3, 10, 10, 21)
static func b_workshop(l: int) -> void:
	pad("S", "D")
	box(-1, -1, 9 + l, 9 + l, 0, 7 + l * 3, "sSD")
	for i in 2 + (1 if l > 1 else 0):
		var x := -7.0 + i * 7
		poly([at(x - 3, 8 + l, 7 + l * 3), at(x + 4, 8 + l, 7 + l * 3), at(x - 3, 8 + l, 13 + l * 3)], "o")
		poly([at(x - 3, 8 + l, 13 + l * 3), at(x + 4, 8 + l, 7 + l * 3), at(x + 4, -10, 7 + l * 3), at(x - 3, -10, 13 + l * 3)], "n")
	door(-1, 8 + l, 4, 6 + l, "y")
	for i in l:
		cyl(-9 + i * 7, -9, 1.6, 6 + l * 3, 12 + i * 2, "SDk")
		px(at(-9 + i * 7, -9, 19 + l * 3 + i * 2) - Vector2(2, 3), "W", 4, 3)

# ---------------------------------------------------------------- 백작, 심해, 용

static func b_castle_blood(l: int) -> void:
	fort(l, "SDk", "rRN", "spike", "r", "r")
	if l > 1: for c in [[-13, 14], [14, -13]]: ball(at(c[0], c[1], 3), 2, "erR")
	ball(at(-1, -1, [36, 45, 60][l - 1]), 2 + l, "wrR")
static func b_bloodtower(l: int) -> void:
	var z := post(l, "SDk")
	for c in [[-6, 6], [6, -6], [6, 6]]: cone(c[0], c[1], 1.2, z, 6 + l * 2, "rRN")
	ball(at(0, 0, z + 5 + l), 3 + l, "erR")
	for i in l: px(at(-4 + i * 4, 5, 4 + i * 2), "r", 1, 5)
	window(0, 5, 10, "r")
static func b_crypt(l: int) -> void:
	pad("D", "k")
	for i in range(1 if l == 1 else 0, 2):
		var x := -9.0 + i * 13
		box(x + 1, 8 - i * 2, 4, 7, 0, 4, "nNk", false)
		line(at(x + 1, 3 - i * 2, 4), at(x + 1, 12 - i * 2, 4), "y")
	box(-3, -6, 6 + l, 4 + l, 0, 7 + l * 3, "SDk")
	roof(-3, -6, 8 + l, 6 + l, 7 + l * 3, 6 + l * 2, "rRN")
	door(-3, -2 + l, 2, 5 + l, "r")
	if l == 3: for c in [[-13, 2], [12, -12]]: cone(c[0], c[1], 1.5, 0, 22, "SDk")
static func b_bloodfountain(l: int) -> void:
	pad("D", "k")
	cyl(0, 0, 7 + l, 0, 4, "SDk")
	cyl(0, 0, 5.5 + l, 3, 1, "rRR")
	cyl(0, 0, 1.8, 4, 6 + l * 4, "sSD")
	cyl(0, 0, 4, 9 + l * 4, 2, "sSD")
	cyl(0, 0, 3, 11 + l * 4, 1, "rRR")
	var top := at(0, 0, 12 + l * 4)
	for s in [-1, 1]: for k in 5 + l * 2: px(top + Vector2(s * (2 + k * 0.7), -2 + k * k * 0.2), "r" if k % 3 else "e", 1, 2)
	if l > 1: ball(top - Vector2(0, 4), 1 + l, "wrR")
	if l == 3: for c in [[-11, 11], [11, -11], [12, 12]]: flame(at(c[0], c[1], 3), 7)
static func b_castle_tide(l: int) -> void:
	fort(l, "wcC", "erR", "dome", "y", "b")
	for c in [[-14, 12], [13, 12], [13, -13]].slice(0, l): coral(at(c[0], c[1], 0), 5 + l * 2, "e")
static func coral(p: Vector2, h: int, c: String) -> void:
	for k in h:
		px(p - Vector2(0, k), c, 2, 1)
		if k > h / 3:
			px(p + Vector2(-(k - h / 3) * 0.7, -k), c, 2, 1)
			px(p + Vector2((k - h / 3) * 0.6 + 1, -k * 0.9), "R", 2, 1)
static func b_tidetower(l: int) -> void:
	var z := post(l, "wcC", 4.0)
	for r in 3 + l:
		for i in 18:
			var a := i * TAU / 18
			px(at(0, 0, z + 2 + r * 3) + Vector2(cos(a + r) * (3 + r * 1.4), sin(a + r) * (1.5 + r * 0.6)), "c" if i % 3 else "w", 2, 1)
	if l > 1: coral(at(7, 7, 0), 7 + l, "e")
	if l == 3: ball(at(0, 0, z + 20), 3, "wcb")
static func b_coralreef(l: int) -> void:
	pad("b", "B")
	for i in 3 + l * 3:
		var p := at(-10 + (i * 8) % 21, -10 + (i * 13) % 22, 1)
		coral(p, 6 + l * 3 + i % 4, ["e", "o", "p"][i % 3])
	if l > 1: ball(at(9, 9, 2), 3, "wfF")
	if l == 3: ball(at(0, 2, 6), 5, "wfF"); ball(at(0, 2, 6) + Vector2(0, 1), 2, "wwc")
static func b_lighthouse(l: int) -> void:
	pad("b", "B")
	cyl(0, 0, 8, 0, 3, "SDk")
	var h: float = [17, 25, 33][l - 1]
	for k in 4: cyl(0, 0, 5.2 - k * 0.5, 3 + k * h / 4, h / 4, "erR" if k % 2 == 0 else "wwW")
	cyl(0, 0, 4.2, 3 + h, 2, "SDk")
	cyl(0, 0, 2.6, 5 + h, 5, "wyo")
	cone(0, 0, 3.6, 10 + h, 5, "rRN")
	if l > 1: for s in [-1, 1]: line(at(0, 0, 7 + h), at(0, 0, 7 + h) + Vector2(s * (8 + l * 3), 3), "y", 3, 2)
	if l == 3: house(10, 8, 3, 5, "wWn", "bbB", 5)
static func b_castle_dragon(l: int) -> void:
	for s in [-1, 1]:  # 날개
		if l > 1: for k in 8 + l * 4: px(at(0, 0, 14 + l * 5) + Vector2(s * (6 + k), -k * 0.7), "R" if k % 4 else "o", 2, maxi(2, 14 - k))
	fort(l, "fnN", "rRN", "cone", "o", "y")
	for c in [[-15, 15], [15, 15], [15, -15]]: cone(c[0], c[1], 1.6, 0, 7 + l * 3, "wWn")
	if l == 3: dragon_head(at(0, 13, 16), 5)
static func dragon_head(p: Vector2, r: int) -> void:
	ball(p, r, "orR")
	ball(p + Vector2(r * 0.8, r * 0.5), maxi(2, r - 2), "orR")
	px(p + Vector2(0, -1), "y", 2, 2)
	line(p + Vector2(-r + 1, -r), p + Vector2(-r - 3, -r - 5), "w", 1, 2)
	line(p + Vector2(1, -r), p + Vector2(0, -r - 5), "w", 1, 2)
static func b_dragontower(l: int) -> void:
	var z := post(l, "fnN")
	dragon_head(at(0, 0, z + 4), 4 + l)
	flame(at(0, 0, z + 1) + Vector2(9 + l, 2), 6 + l * 2)
	if l == 3: for c in [[-6, 6], [6, -6]]: flame(at(c[0], c[1], z), 9)
static func b_hatchery(l: int) -> void:
	pad("n", "N")
	for i in 26: line(at(cos(i * 0.9) * 9, sin(i * 0.9) * 9, i % 4), at(cos(i * 0.9 + 0.7) * 10, sin(i * 0.9 + 0.7) * 10, 2 + i % 3), "o" if i % 3 else "N")
	for c in [[0, 0], [-6, 3], [5, -4], [4, 6], [-3, -6]].slice(0, l * 2 - 1):
		var p := at(c[0], c[1], 5)
		ball(p, 4, "wfF")
		ball(p - Vector2(0, 2), 3, "wfF")
		px(p + Vector2(-1, 0), "r", 2, 2)
		px(p + Vector2(1, -3), "r", 1, 2)
	if l == 3: dragon_head(at(0, 0, 15), 4)
static func b_dragonshrine(l: int) -> void:
	for i in l + 1: box(0, 0, 13 - i * 3, 13 - i * 3, i * 4, 4, "fnN")
	var z := (l + 1) * 4.0
	for s in [[-5, 5], [5, -5]]: box(s[0], s[1], 1.2, 1.2, z - 4, 10 + l * 3, "yoN", false)
	flame(at(0, 0, z), 11 + l * 4)
	if l > 1: gold_trim(0, 0, 13, 13, 3)
	if l == 3: for s in [[-12, 12], [12, -12]]: dragon_head(at(s[0], s[1], 9), 3)
