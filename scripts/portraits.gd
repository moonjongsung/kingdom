class_name Portraits
extends RefCounted
## 왕 초상화. 어두운 배경에 왕의 색 하나로만 칠하고, 왼쪽 위에서 빛이 온다.
## 새 왕의 초상화: p_<왕 id>() 함수를 만든다. 없으면 두건 쓴 그림자가 그려진다.

const W := 120
const H := 136
static var img: Image
static var ramp: Array = []
static var glow := Color.WHITE
static var cache := {}

static func tex(king: String) -> Texture2D:
	if cache.has(king): return cache[king]
	img = Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	var c: Color = Data.KINGS[king].color
	var ink := Color("0d0a14")
	ramp = [ink, ink.lerp(c, 0.14), ink.lerp(c, 0.3), ink.lerp(c, 0.52), ink.lerp(c, 0.8), c.lerp(Color("fff6e0"), 0.45), Color("fff6e0")]
	glow = Color("fff6e0")
	_backdrop()
	var made := false
	for m in (Portraits as GDScript).get_script_method_list():
		if m.name == "p_" + king: made = true
	if made: Callable(Portraits, "p_" + king).call()
	else: p_default()
	_vignette()
	cache[king] = ImageTexture.create_from_image(img)
	return cache[king]

static func _put(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H: img.set_pixel(x, y, c)

static func _tone(v: float, x: int, y: int) -> Color:
	# 4x4 디더로 색 사이를 거칠게 섞는다
	var d: float = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5][(y % 4) * 4 + x % 4] / 16.0
	return ramp[clampi(floori(v + d), 0, 6)]

static func _backdrop() -> void:
	for y in H:
		for x in W:
			var p := Vector2(x - 60, y - 52)
			var d := p.length()
			var v := 2.3 - d / 34.0
			if d < 47 and d > 44: v = 3.0
			elif d < 44: v += 0.35
			elif int(floorf((p.angle() + PI) / TAU * 32)) % 2 == 0: v += 0.45
			_put(x, y, _tone(maxf(0, v), x, y))

static func _vignette() -> void:
	for y in range(H - 26, H):
		for x in W:
			if (x + y) % 2 == 0 and y > H - 14 or (x % 4 == (y * 2) % 4): _put(x, y, img.get_pixel(x, y).lerp(ramp[0], 0.6))

## 다각형. 빛이 왼쪽에서 와서 왼쪽 테두리는 밝고 오른쪽으로 갈수록 어둡다.
static func sh(pts: Array, tone: float, rim: float = 5.0) -> void:
	var top := 999.0
	var bot := -999.0
	for p in pts:
		top = minf(top, p[1])
		bot = maxf(bot, p[1])
	for y in range(maxi(0, int(top)), mini(H - 1, int(bot)) + 1):
		var xs := []
		for i in pts.size():
			var a: Array = pts[i]
			var b: Array = pts[(i + 1) % pts.size()]
			var yy := y + 0.5
			if (a[1] <= yy) != (b[1] <= yy): xs.append(a[0] + (b[0] - a[0]) * (yy - a[1]) / float(b[1] - a[1]))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			var x0 := roundi(xs[k])
			var x1 := roundi(xs[k + 1])
			for x in range(x0, x1):
				var f := float(x - x0) / maxf(1, x1 - x0)
				var v := tone + 0.7 - f * 1.9
				if x == x0 or (x == x0 + 1 and x1 - x0 > 8): v = rim
				elif x == x1 - 1: v = 0
				_put(x, y, _tone(maxf(0, v), x, y))

## 좌우 대칭: 오른쪽 절반의 점들만 적는다 (가운데에서의 거리, 높이)
static func sym(half: Array, tone: float, rim: float = 5.0) -> void:
	var pts := []
	for p in half: pts.append([60 + p[0], p[1]])
	for i in range(half.size() - 1, -1, -1): pts.append([60 - half[i][0], half[i][1]])
	sh(pts, tone, rim)

static func both(pts: Array, tone: float, rim: float = 5.0) -> void:
	sh(pts.map(func(p): return [60 - p[0], p[1]]), tone, rim)
	sh(pts.map(func(p): return [60 + p[0], p[1]]), tone - 0.6, rim - 1)

static func oval(cx: float, cy: float, rx: float, ry: float, tone: float, rim: float = 5.0) -> void:
	var pts := []
	for i in 28: pts.append([cx + cos(i * TAU / 28) * rx, cy + sin(i * TAU / 28) * ry])
	sh(pts, tone, rim)

static func flat(x: float, y: float, w: int, h: int, t: int) -> void:
	for j in h: for i in w: _put(int(x) + i, int(y) + j, ramp[t])

static func line(a: Vector2, b: Vector2, t: int, w: int = 1) -> void:
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		flat(roundf(p.x), roundf(p.y), w, w, t)

static func eye(x: float, y: float, w: int = 5, h: int = 2) -> void:
	for j in range(-6, 8):
		for i in range(-7, w + 7):
			var d := Vector2((i - w / 2.0) / (w * 0.5 + 6), (j - h / 2.0) / 6.0).length()
			if d < 1.0 and (i + j) % 2 == 0: _put(int(x) + i, int(y) + j, ramp[3 if d > 0.6 else 4])
	flat(x, y, w, h, 6)

static func eyes(dx: float, y: float, w: int = 5, h: int = 2) -> void:
	eye(60 - dx - w, y, w, h)
	eye(60 + dx, y, w, h)

static func p_default() -> void:
	sym([[0, 24], [16, 30], [22, 56], [24, 80], [50, 104], [58, 136], [0, 136]], 2.2)
	sym([[0, 36], [11, 42], [14, 62], [8, 80], [0, 84]], 0.0, 0)
	eyes(3, 58)

static func p_steel() -> void:
	sym([[0, 88], [18, 90], [44, 100], [56, 118], [58, 136], [0, 136]], 1.8)
	both([[16, 90], [30, 80], [46, 84], [56, 98], [54, 114], [38, 110], [22, 104]], 3.0)
	both([[24, 100], [40, 100], [54, 112], [52, 122], [36, 116]], 2.2, 4)
	sym([[0, 30], [14, 33], [21, 44], [22, 66], [16, 84], [6, 94], [0, 96]], 3.4)
	sym([[0, 38], [2, 40], [2, 58], [16, 56], [17, 62], [3, 66], [3, 90], [0, 92]], 0.0, 0)
	for i in 4: for s in [-1, 1]: flat(60 + s * 10 - 1, 72 + i * 4, 3, 1, 0)
	sym([[0, 14], [3, 22], [8, 26], [13, 12], [16, 25], [23, 17], [22, 40], [0, 36]], 4.0, 6)
	for x in [-14, 0, 14]: flat(59 + x, 29 + (2 if x == 0 else 0), 3, 4, 6)
	eyes(5, 58, 7, 2)
	sh([[57, 96], [60, 90], [64, 96], [64, 136], [57, 136]], 5.0, 6)
	flat(46, 118, 29, 4, 4)
	flat(46, 118, 29, 1, 6)

static func p_bone() -> void:
	sym([[0, 20], [20, 26], [30, 50], [30, 78], [50, 98], [60, 124], [60, 136], [0, 136]], 1.3, 4)
	sym([[0, 30], [17, 36], [22, 56], [20, 80], [0, 100]], 0.0, 0)
	for s in [[0, 2], [9, 8], [18, 16]]: both([[s[0] - 3, 34], [s[0] + 1, s[1]], [s[0] + 4, 36]], 3.6, 5)
	sym([[0, 34], [12, 36], [18, 46], [18, 60], [13, 68], [11, 78], [0, 80]], 4.3, 6)
	both([[4, 53], [13, 51], [14, 60], [9, 64], [4, 61]], 0.0, 0)
	sym([[0, 62], [3, 69], [0, 69]], 0.0, 0)
	sym([[0, 82], [9, 81], [8, 90], [4, 95], [0, 95]], 3.6, 5)
	for i in range(-9, 11, 4): flat(60 + i, 75, 1, 9, 0)
	flat(50, 80, 21, 1, 0)
	eyes(7, 56, 3, 3)
	for i in 4: line(Vector2(38 + i * 3, 104 + i * 7), Vector2(82 - i * 3, 104 + i * 7), 3, 2)
	sh([[58, 98], [62, 98], [62, 134], [58, 134]], 3.6)

static func p_forest() -> void:
	for s in [-1, 1]:
		var pts := [[10, 36], [22, 24], [30, 8], [26, 20], [42, 10], [31, 24], [48, 26], [28, 32], [18, 42]]
		sh(pts.map(func(p): return [60 + s * p[0], p[1]]), 3.2 if s < 0 else 2.6)
	sym([[0, 84], [24, 86], [46, 100], [58, 120], [60, 136], [0, 136]], 1.4)
	for i in 9: both([[6 + i * 6, 84 + i * 3], [14 + i * 6, 90 + i * 3], [9 + i * 6, 104 + i * 3], [2 + i * 5, 96 + i * 3]], 2.0 + (i % 2) * 0.8, 4)
	sym([[0, 26], [14, 30], [22, 44], [22, 62], [14, 78], [0, 90]], 2.4)
	sym([[0, 40], [10, 44], [15, 54], [12, 66], [4, 82], [0, 86]], 3.3, 5)
	both([[3, 52], [14, 47], [15, 56], [6, 60]], 0.0, 0)
	sym([[0, 56], [3, 70], [0, 74]], 4.4, 5)
	for i in 7: line(Vector2(48 + i * 4, 80), Vector2(52 + i * 2.7, 100 + (i % 3) * 5), 3 + i % 2, 2)
	eyes(6, 53, 4, 3)
	for p in [[42, 34], [74, 32], [50, 28], [66, 27], [58, 25]]: oval(p[0], p[1], 5, 3, 3.6, 5)

static func p_fire() -> void:
	for f in [[0, 0, 11], [-13, 8, 8], [13, 7, 8], [-22, 20, 6], [22, 19, 6]]: sh([[60 + f[0] - f[2], 44], [60 + f[0] - 3, 22 + f[1]], [60 + f[0] + 2, f[1]], [60 + f[0] + 5, 20 + f[1]], [60 + f[0] + f[2], 44]], 4.2, 6)
	both([[16, 44], [32, 40], [42, 26], [40, 8], [52, 26], [48, 46], [34, 56], [20, 58]], 2.2, 5)
	sym([[0, 84], [24, 82], [48, 92], [60, 112], [60, 136], [0, 136]], 1.6)
	both([[28, 86], [38, 68], [42, 90], [54, 82], [56, 106], [34, 104]], 2.4)
	sym([[0, 34], [16, 36], [24, 50], [22, 68], [12, 88], [0, 96]], 2.8)
	both([[3, 56], [18, 48], [17, 58], [8, 61]], 0.0, 0)
	sym([[0, 72], [15, 66], [11, 80], [0, 86]], 0.0, 0)
	for i in range(-12, 12, 4): sh([[60 + i, 72 - absi(i) / 4], [64 + i, 72 - absi(i) / 4], [62 + i, 78 - absi(i) / 4]], 6.0, 6)
	for i in range(-8, 8, 4): sh([[60 + i, 85 - absi(i) / 3], [64 + i, 85 - absi(i) / 3], [62 + i, 79]], 5.0, 6)
	eyes(6, 53, 7, 3)
	for l in [[40, 100, 48, 118], [48, 118, 44, 134], [76, 104, 70, 120], [70, 120, 78, 134], [58, 108, 62, 126]]: line(Vector2(l[0], l[1]), Vector2(l[2], l[3]), 5, 2)

static func p_frost() -> void:
	for s in [[0, 0, 5], [-10, 8, 5], [10, 8, 4], [-20, 14, 5], [20, 14, 4], [-29, 26, 4], [29, 26, 4]]: sh([[60 + s[0] * 0.7 - s[2], 42], [60 + s[0], s[1]], [60 + s[0] * 0.7 + s[2], 42]], 4.2, 6)
	both([[14, 100], [34, 58], [56, 48], [50, 84], [46, 112], [24, 122]], 2.0, 6)
	sym([[0, 34], [18, 38], [25, 54], [25, 84], [32, 120], [20, 128], [0, 128]], 3.4, 6)
	sym([[0, 86], [7, 86], [9, 96], [28, 108], [38, 136], [0, 136]], 2.6)
	sym([[0, 42], [12, 44], [16, 56], [13, 72], [4, 84], [0, 85]], 5.0, 6)
	both([[3, 58], [12, 55], [13, 60], [5, 62]], 0.4, 0)
	flat(56, 75, 9, 2, 2)
	flat(58, 77, 5, 1, 2)
	line(Vector2(60, 60), Vector2(58, 69), 3)
	eyes(5, 58, 5, 2)
	sh([[60, 98], [66, 106], [60, 118], [54, 106]], 5.5, 6)
	line(Vector2(48, 44), Vector2(72, 44), 6, 2)
	sh([[60, 38], [64, 45], [60, 53], [56, 45]], 5.0, 6)

static func p_gold() -> void:
	sym([[0, 84], [28, 82], [50, 92], [60, 112], [60, 136], [0, 136]], 1.8)
	both([[14, 88], [36, 78], [54, 88], [58, 104], [30, 104]], 3.4, 6)
	sym([[0, 34], [19, 36], [26, 50], [26, 74], [16, 88], [0, 90]], 3.0)
	sym([[0, 70], [12, 66], [27, 62], [26, 86], [15, 106], [0, 114]], 2.0, 4)
	for i in 8: line(Vector2(39 + i * 6, 76 + (i % 2) * 3), Vector2(46 + i * 4, 98 + (i % 3) * 4), 3, 1)
	sym([[0, 68], [8, 68], [19, 74], [14, 79], [4, 75], [0, 76]], 3.6, 5)
	flat(54, 79, 13, 3, 0)
	flat(56, 79, 3, 2, 6)
	sym([[0, 54], [5, 66], [0, 69]], 4.0, 5)
	both([[4, 53], [17, 48], [17, 57], [8, 59]], 0.4, 0)
	eyes(6, 53, 6, 2)
	sym([[0, 4], [4, 18], [11, 24], [16, 8], [20, 24], [31, 12], [27, 42], [0, 38]], 4.6, 6)
	for x in [-20, -8, 5, 17]: oval(61 + x, 33, 3, 4, 2.0, 6)
	oval(60, 24, 4, 5, 1.6, 6)
	oval(28, 112, 13, 13, 4.4, 6)
	oval(28, 112, 9, 9, 3.2, 1)
	flat(27, 106, 3, 13, 6)

static func p_sand() -> void:
	sym([[0, 92], [30, 90], [52, 100], [60, 120], [60, 136], [0, 136]], 2.0)
	sym([[0, 20], [18, 24], [30, 40], [36, 72], [38, 108], [18, 110], [16, 76], [0, 74]], 3.2)
	for i in 12:
		both([[13 + i * 0.6, 30 + i * 7], [24 + i * 1.6, 32 + i * 7], [24 + i * 1.6, 35 + i * 7], [13 + i * 0.6, 33 + i * 7]] if i < 11 else [[0, 0], [0, 0], [0, 0]], 1.0, 1)
	sym([[0, 36], [13, 38], [17, 52], [15, 70], [6, 84], [0, 86]], 4.2, 6)
	both([[3, 54], [13, 51], [20, 54], [12, 59], [4, 58]], 0.2, 0)
	line(Vector2(45, 50), Vector2(55, 49), 1, 2)
	line(Vector2(65, 49), Vector2(74, 50), 1, 2)
	eyes(5, 54, 5, 2)
	sym([[0, 56], [3, 66], [0, 68]], 5.0, 6)
	flat(54, 73, 13, 2, 1)
	sym([[0, 84], [4, 84], [5, 104], [0, 108]], 2.6)
	for i in 4: flat(56, 88 + i * 4, 9, 1, 0)
	sh([[56, 36], [54, 22], [49, 14], [54, 6], [62, 6], [68, 14], [64, 22], [65, 36]], 4.6, 6)
	flat(56, 11, 2, 2, 0)
	flat(62, 11, 2, 2, 0)
	for i in 3: line(Vector2(36 - i * 3, 112 + i * 7), Vector2(84 + i * 3, 112 + i * 7), 4 + i % 2, 3)

static func p_storm() -> void:
	for b in [[8, 6, 24, 30, 16, 32, 30, 58], [112, 4, 98, 26, 106, 30, 92, 56]]:
		for i in 3: line(Vector2(b[i * 2], b[i * 2 + 1]), Vector2(b[i * 2 + 2], b[i * 2 + 3]), 6, 2)
	sym([[0, 14], [15, 20], [27, 40], [30, 66], [46, 92], [60, 116], [60, 136], [0, 136]], 2.0)
	sym([[0, 28], [13, 32], [20, 48], [20, 70], [0, 86]], 0.2, 0)
	sym([[0, 40], [11, 43], [15, 56], [12, 68], [0, 72]], 3.4, 5)
	sym([[0, 66], [15, 60], [21, 78], [16, 104], [6, 124], [0, 132]], 4.6, 6)
	for i in 6: line(Vector2(46 + i * 6, 74), Vector2(51 + i * 4, 104 + (i % 3) * 7), 2, 1)
	both([[2, 53], [14, 47], [14, 52], [4, 58]], 5.0, 6)
	both([[3, 58], [13, 53], [13, 59], [5, 61]], 0.0, 0)
	eyes(4, 56, 7, 3)
	flat(54, 74, 13, 2, 1)
	sh([[98, 62], [102, 62], [102, 136], [98, 136]], 3.0)
	oval(100, 56, 9, 9, 4.6, 6)
	for a in 5: line(Vector2(100, 56), Vector2(100, 56) + Vector2.from_angle(a * 1.3 + 0.3) * 15, 6)
	both([[8, 26], [14, 10], [17, 30]], 4.4, 6)
	sh([[54, 24], [60, 2], [66, 24]], 4.8, 6)

static func p_clock() -> void:
	for a in 12:
		var d := Vector2.from_angle(a * TAU / 12)
		oval(60 + d.x * 41, 54 + d.y * 41, 6, 6, 2.4, 4)
	oval(60, 54, 38, 38, 1.6, 4)
	oval(60, 54, 32, 32, 0.4, 2)
	sym([[0, 88], [20, 88], [46, 98], [58, 118], [58, 136], [0, 136]], 1.8)
	both([[6, 92], [26, 88], [30, 104], [12, 134], [4, 134]], 2.8, 5)
	sym([[0, 92], [5, 94], [3, 104], [8, 128], [0, 134]], 4.0, 6)
	oval(60, 60, 26, 27, 3.0, 6)
	oval(60, 60, 21, 22, 5.4, 6)
	for a in 12:
		var d := Vector2.from_angle(a * TAU / 12)
		line(Vector2(60, 60) + d * 16, Vector2(60, 60) + d * 19, 1, 2)
	line(Vector2(60, 60), Vector2(52, 48), 0, 3)
	line(Vector2(60, 60), Vector2(73, 53), 0, 2)
	oval(60, 60, 3, 3, 2.0, 1)
	both([[5, 63], [12, 61], [13, 66], [6, 68]], 0.0, 0)
	flat(49, 64, 4, 2, 6)
	flat(68, 64, 4, 2, 6)
	sym([[0, 72], [9, 70], [15, 75], [7, 78], [0, 76]], 0.4, 2)
	sym([[0, 8], [19, 10], [20, 33], [0, 36]], 1.8, 5)
	sym([[0, 31], [34, 32], [33, 38], [0, 40]], 2.4, 5)
	flat(41, 28, 38, 3, 5)
	for i in 4: flat(60, 98 + i * 9, 2, 3, 6)
