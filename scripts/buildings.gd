class_name Buildings
extends RefCounted
## 성, 탑, 건물 그림(36x36)과 배경을 도형으로 조립한다.

const SIZE := 36

static var img: Image

static func c(ch: String) -> Color:
	return Art.PAL[ch]

static func box(x: int, y: int, w: int, h: int, ch: String) -> void:
	img.fill_rect(Rect2i(x, y, w, h), c(ch))

static func dot(x: int, y: int, ch: String) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height(): img.set_pixel(x, y, c(ch))

## 벽돌 벽: 왼쪽은 밝고 오른쪽은 어둡다
static func wall(x: int, y: int, w: int, h: int, light: String, mid: String, dark: String) -> void:
	box(x, y, w, h, mid)
	box(x, y, 2, h, light)
	box(x + w - 2, y, 2, h, dark)
	for r in range(3, h, 4):
		for k in range(3 + (r / 4 % 2) * 3, w - 3, 6):
			box(x + k, y + r, 3, 1, dark)

static func crenel(x: int, y: int, w: int, light: String, mid: String) -> void:
	box(x, y + 2, w, 2, mid)
	for k in range(0, w, 4):
		box(x + k, y, 2, 2, light)

## 뾰족지붕
static func roof(cx: int, y: int, half: int, h: int, light: String, mid: String, dark: String) -> void:
	for r in h:
		var w := int(ceil(float(half) * (r + 1) / h))
		for x in range(-w, w):
			dot(cx + x, y + r, light if x < -w / 3 else (mid if x < w / 2 else dark))
		if r % 3 == 2:
			for x in range(-w + 1, w - 1, 3): dot(cx + x, y + r, dark)

static func ball(cx: int, cy: int, r: int, light: String, mid: String, dark: String) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y > r * r + r * 0.6: continue
			var s := x + y
			dot(cx + x, cy + y, light if s < -r * 0.6 else (mid if s < r * 0.6 else dark))

static func door(x: int, y: int, w: int, h: int, glow: String = "") -> void:
	box(x, y + 1, w, h - 1, "k")
	box(x + 1, y, w - 2, 1, "k")
	if glow != "": box(x + 1, y + 2, w - 2, h - 2, glow)

static func flag(x: int, y: int, ch: String, dark: String) -> void:
	box(x, y, 1, 8, "N")
	box(x + 1, y, 5, 2, ch)
	box(x + 1, y + 2, 4, 1, dark)

static func flame(cx: int, y: int, h: int) -> void:
	for r in h:
		var w := maxi(1, int(round((1.0 - absf(float(r) / h - 0.65) * 1.3) * h * 0.4)))
		for x in range(-w, w + 1):
			var edge := absi(x) >= w
			dot(cx + x, y + r, "r" if edge and r > h / 2 else ("o" if edge or r < h / 2 else "y"))
	dot(cx, y + h - 2, "w")

static func paint(id: String) -> Image:
	img = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	match id:
		"castle_steel":
			wall(8, 16, 20, 19, "s", "S", "D")
			crenel(8, 13, 20, "s", "S")
			wall(1, 13, 8, 22, "s", "S", "D")
			wall(27, 13, 8, 22, "s", "S", "D")
			roof(5, 4, 6, 9, "b", "b", "B")
			roof(31, 4, 6, 9, "b", "b", "B")
			wall(13, 8, 10, 8, "s", "S", "D")
			crenel(12, 5, 12, "s", "S")
			flag(18, 0, "y", "o")
			door(14, 24, 8, 11, "N")
			box(4, 19, 2, 4, "k"); box(30, 19, 2, 4, "k"); box(17, 10, 2, 3, "y")
		"castle_bone":
			wall(6, 18, 24, 17, "w", "W", "D")
			for x in [3, 11, 24, 31]:
				roof(x, 4 if x in [3, 31] else 9, 3, 13, "p", "p", "P")
				box(x - 2, 17, 5, 18, "W")
				box(x - 2, 17, 1, 18, "w")
			ball(18, 15, 8, "w", "w", "W")
			box(13, 13, 4, 4, "k"); box(20, 13, 4, 4, "k")
			box(14, 14, 2, 2, "c"); box(21, 14, 2, 2, "c")
			box(18, 18, 1, 2, "k")
			for x in range(13, 24, 2): box(x, 22, 1, 3, "k")
			door(14, 26, 8, 9, "P")
		"castle_forest":
			box(14, 18, 9, 16, "n"); box(14, 18, 2, 16, "W"); box(20, 18, 3, 16, "N")
			box(10, 31, 5, 3, "n"); box(22, 31, 6, 3, "N"); box(7, 33, 5, 2, "n"); box(26, 33, 5, 2, "N")
			ball(9, 15, 7, "g", "G", "G"); ball(27, 15, 7, "g", "G", "G")
			ball(18, 9, 9, "g", "g", "G"); ball(12, 11, 5, "g", "g", "G"); ball(25, 10, 4, "g", "g", "G")
			for p in [[7, 13], [13, 5], [21, 8], [28, 13], [17, 13], [24, 4]]: box(p[0], p[1], 2, 2, "e")
			for p in [[10, 9], [18, 3], [26, 17], [5, 18]]: box(p[0], p[1], 2, 1, "y")
			door(16, 25, 5, 9, "y")
		"castle_fire":
			for r in 24:
				var w := 6 + int(r * 0.5)
				for x in range(-w, w): dot(18 + x, 11 + r, "D" if x < -w + 4 else ("N" if x < w - 5 else "k"))
			box(11, 10, 14, 3, "o"); box(13, 10, 10, 2, "y")
			box(15, 13, 2, 9, "o"); box(16, 22, 2, 6, "r"); box(21, 13, 2, 5, "o"); box(22, 18, 2, 8, "r"); box(12, 13, 1, 4, "r")
			flame(18, 0, 11)
			wall(1, 22, 6, 13, "r", "R", "N"); wall(29, 22, 6, 13, "r", "R", "N")
			crenel(0, 19, 8, "o", "R"); crenel(28, 19, 8, "o", "R")
			door(14, 28, 8, 7, "o")
		"ballista":
			wall(9, 17, 18, 18, "s", "S", "D"); crenel(7, 14, 22, "s", "S")
			box(6, 9, 20, 3, "n"); box(6, 9, 20, 1, "W"); box(16, 11, 4, 4, "N")
			for k in 6: box(20 - k / 2, 9 - k, 2, 1, "b"); box(20 - k / 2, 11 + k, 2, 1, "B")
			box(26, 10, 6, 1, "s"); box(30, 9, 2, 3, "s")
			door(14, 26, 8, 9); box(12, 20, 2, 4, "k"); box(22, 20, 2, 4, "k")
		"soultower":
			wall(11, 16, 14, 19, "S", "D", "P"); box(9, 32, 18, 3, "D"); box(9, 14, 18, 3, "S")
			box(9, 7, 2, 8, "P"); box(25, 7, 2, 8, "P"); box(10, 5, 1, 3, "p"); box(25, 5, 1, 3, "p")
			ball(18, 8, 6, "w", "c", "C")
			box(16, 7, 1, 2, "k"); box(19, 7, 1, 2, "k")
			door(15, 24, 6, 11, "C")
		"thorntower":
			for r in 30:
				var off := int(round(sin(r * 0.35) * 3.0))
				box(14 + off, 5 + r, 5, 1, "G"); box(14 + off, 5 + r, 2, 1, "g")
				box(19 - off, 5 + r, 4, 1, "G" if r % 6 < 3 else "g")
				if r % 5 == 2: box(11 + off, 5 + r, 3, 1, "w"); box(23 - off, 6 + r, 3, 1, "w")
			ball(18, 6, 5, "e", "r", "R"); box(16, 5, 4, 2, "y")
			box(9, 33, 18, 2, "N")
		"firetower":
			wall(10, 17, 16, 18, "D", "N", "k"); box(7, 13, 22, 4, "D"); box(7, 13, 22, 1, "S")
			flame(18, 0, 14); flame(12, 5, 8); flame(24, 5, 8)
			box(17, 20, 2, 9, "o"); box(14, 22, 8, 2, "o"); door(15, 29, 6, 6, "r")
		"forge":
			wall(4, 19, 22, 16, "s", "S", "D"); roof(15, 8, 15, 11, "r", "r", "R")
			wall(26, 6, 7, 29, "S", "D", "k"); box(25, 4, 9, 3, "S")
			door(8, 23, 9, 12, "o"); box(10, 28, 5, 5, "y")
			box(20, 29, 8, 2, "D"); box(22, 31, 4, 4, "D"); box(19, 28, 9, 1, "s")
		"farm":
			box(0, 27, 36, 8, "N")
			for x in range(1, 36, 4): box(x, 23, 2, 9, "y"); box(x, 28, 2, 5, "o"); dot(x + 2, 24, "y")
			wall(10, 14, 16, 14, "r", "r", "R"); roof(18, 4, 11, 10, "w", "W", "n")
			door(14, 19, 8, 9, "N"); box(17, 20, 1, 8, "W"); box(16, 10, 4, 3, "k")
		"graveyard":
			box(1, 28, 34, 7, "G"); box(1, 28, 34, 1, "g")
			for g in [[3, 17, 8], [14, 11, 9], [26, 18, 7]]:
				box(g[0], g[1] + 1, g[2], 29 - g[1], "S"); box(g[0] + 1, g[1], g[2] - 2, 1, "s")
				box(g[0], g[1] + 1, 1, 29 - g[1], "s"); box(g[0] + g[2] - 2, g[1] + 1, 2, 29 - g[1], "D")
				box(g[0] + g[2] / 2 - 1, g[1] + 4, 1, 6, "D"); box(g[0] + 2, g[1] + 6, g[2] - 5, 1, "D")
			box(5, 31, 5, 2, "w"); dot(6, 31, "k"); box(20, 32, 7, 1, "w")
			box(24, 6, 1, 13, "N"); box(24, 8, 6, 1, "N"); box(28, 5, 1, 4, "N"); box(29, 9, 3, 4, "y")
		"spring":
			box(3, 24, 30, 10, "S"); box(3, 24, 30, 2, "s"); box(3, 31, 30, 3, "D"); box(6, 26, 24, 4, "C"); box(8, 26, 14, 1, "c")
			box(16, 12, 4, 14, "S"); box(16, 12, 1, 14, "s"); box(10, 13, 16, 4, "s"); box(10, 16, 16, 1, "D")
			box(17, 4, 2, 9, "c"); box(13, 6, 2, 3, "c"); box(21, 6, 2, 3, "c")
			for x in [10, 25]: box(x, 17, 1, 10, "c"); box(x - 1, 27, 3, 1, "w")
			box(1, 30, 4, 4, "g"); box(31, 29, 4, 5, "g"); box(2, 29, 2, 1, "e"); box(32, 28, 2, 1, "y")
		"altar":
			box(3, 30, 30, 5, "D"); box(3, 30, 30, 1, "S"); box(7, 25, 22, 5, "D"); box(7, 25, 22, 1, "S")
			box(12, 18, 12, 7, "R"); box(10, 16, 16, 3, "r"); box(10, 16, 16, 1, "o")
			flame(18, 2, 15)
			for x in [4, 30]: box(x, 18, 2, 12, "N"); flame(x, 11, 8)
			box(16, 20, 4, 3, "y"); box(17, 21, 2, 1, "R")
	return img

## 풀밭과 전장을 한 장으로 미리 그린다.
static func paint_background(seed_value: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bg := Image.create_empty(640, 360, false, Image.FORMAT_RGBA8)
	img = bg
	bg.fill(Color("7dab4e"))
	# 하늘과 산
	for y in 62:
		bg.fill_rect(Rect2i(0, y, 640, 1), Color("7cc4e0").lerp(Color("d6ecd8"), floorf(y / 8.0) / 7.0))
	for layer in 3:
		var col: Color = [Color("a9c9cf"), Color("86b3a5"), Color("5f9468")][layer]
		var h := 0.0
		for x in range(0, 640, 2):
			h = sin(x * (0.011 + layer * 0.006) + layer * 2.1) * 8 + sin(x * 0.043 + layer) * 4
			var top := int(34 + layer * 9 - h)
			bg.fill_rect(Rect2i(x, top, 2, 66 - top), col)
			if layer == 0 and h > 6: bg.fill_rect(Rect2i(x, top, 2, 3), Color("eef6ee"))
	# 숲 경계
	for x in range(-4, 644, 7):
		var r := rng.randi_range(5, 8)
		ball(x, 62 + rng.randi_range(-3, 1), r, "g", "G", "G")
	bg.fill_rect(Rect2i(0, 66, 640, 6), Color("4f8a45"))
	# 전장의 흙길
	for y in range(72, 252):
		var edge := int(4 + sin(y * 0.13) * 4 + sin(y * 0.41) * 2)
		bg.fill_rect(Rect2i(250 + edge, y, 390, 1), Color("8fb457"))
	for n in 26:
		var cx := rng.randi_range(290, 630)
		var cy := rng.randi_range(88, 236)
		var w := rng.randi_range(14, 40)
		for r in range(-5, 6):
			var half := int(w * sqrt(1.0 - r * r / 30.0))
			bg.fill_rect(Rect2i(cx - half, cy + r, half * 2, 1), Color("b39a62") if r > -4 else Color("a08a58"))
	# 풀잎, 꽃, 돌
	for n in 420:
		var x := rng.randi_range(0, 636)
		var y := rng.randi_range(74, 356)
		var k := rng.randi() % 14
		if k < 9:
			bg.fill_rect(Rect2i(x, y, 1, 3), Color("5f913f"))
			bg.fill_rect(Rect2i(x + 2, y + 1, 1, 2), Color("5f913f"))
		elif k < 11: bg.fill_rect(Rect2i(x, y, 3, 1), Color("a5cb68"))
		elif k == 11: bg.fill_rect(Rect2i(x, y, 2, 2), Color("f4eedb"))
		elif k == 12: bg.fill_rect(Rect2i(x, y, 2, 2), Color("ffd75e"))
		else:
			bg.fill_rect(Rect2i(x, y, 5, 3), Color("93a3b8"))
			bg.fill_rect(Rect2i(x, y, 4, 1), Color("d5dee6"))
	return ImageTexture.create_from_image(bg)

## 왕국과 전장을 가르는 성벽 한 줄 (16x176)
static func paint_wall() -> ImageTexture:
	img = Image.create_empty(16, 184, false, Image.FORMAT_RGBA8)
	wall(3, 8, 10, 174, "s", "S", "D")
	for y in range(0, 176, 44):
		wall(0, y + 4, 16, 16, "s", "S", "D")
		crenel(0, y, 16, "s", "S")
	return ImageTexture.create_from_image(Art._outline(img, Art.OUTLINE_ALLY))
