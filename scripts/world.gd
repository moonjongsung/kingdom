class_name World
extends RefCounted
## 왕마다 다른 색의 땅과 마름모 칸 그림.

static var cache := {}

static func colors(king: String) -> Array:
	return Data.KINGS[king].world

static func ground(king: String) -> Texture2D:
	if cache.has(king): return cache[king]
	var w: Array = colors(king)
	var img := Image.create_empty(640, 360, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(king)
	var noise := FastNoiseLite.new()
	noise.seed = hash(king)
	noise.frequency = 0.016
	var base: Color = w[0].lerp(w[1], 0.35)
	var tones := [w[0].darkened(0.25), w[0], base, w[0].lerp(w[1], 0.75)]
	# 2픽셀 덩어리로 칠한다. 오른쪽 아래, 적이 오는 쪽일수록 어둡다
	for y in range(0, 360, 2):
		for x in range(0, 640, 2):
			var dark := clampf((x * 0.45 + y * 0.9 - 300) / 260.0, 0, 1)
			var v := 2.1 + noise.get_noise_2d(x, y * 1.8) * 2.2 - dark * 1.3
			v += (0.25 if (x / 2 + y / 2) % 2 == 0 else -0.25)
			img.fill_rect(Rect2i(x, y, 2, 2), tones[clampi(int(v), 0, 3)])
	# 전장으로 이어지는 길
	for i in 900:
		var t := rng.randf()
		var c := Vector2(250, 180).lerp(Vector2(560, 310), t) + Vector2(rng.randfn(0, 26), rng.randfn(0, 13))
		img.fill_rect(Rect2i(int(c.x), int(c.y), rng.randi_range(3, 9), 2), w[1].lerp(w[0], 0.25 + rng.randf() * 0.25))
	for i in 170:
		var p := Vector2i(rng.randi_range(4, 632), rng.randi_range(28, 354))
		var c: Color = w[1].lerp(w[2], rng.randf() * 0.8).darkened(clampf((p.x + p.y * 2 - 640) / 900.0, 0, 0.4))
		match rng.randi() % 3:
			0:  # 풀
				for k in 3: img.fill_rect(Rect2i(p.x + k * 2, p.y - (2 if k == 1 else 0), 1, 4), c)
			1:  # 돌
				img.fill_rect(Rect2i(p.x, p.y, 5, 3), c.darkened(0.2))
				img.fill_rect(Rect2i(p.x + 1, p.y - 1, 3, 2), c)
				img.fill_rect(Rect2i(p.x, p.y + 3, 6, 1), w[0].darkened(0.4))
			2: img.fill_rect(Rect2i(p.x, p.y, 2, 1), c)
	cache[king] = ImageTexture.create_from_image(img)
	return cache[king]

## 칸 그림: 가운데가 (29, 15)인 58x46 텍스처. kind: open, open2, lock0..lock2
static func tile(king: String, kind: String) -> Texture2D:
	var key := king + kind
	if cache.has(key): return cache[key]
	var w: Array = colors(king)
	var img := Image.create_empty(58, 60, false, Image.FORMAT_RGBA8)
	var locked := kind.begins_with("lock")
	var top: Color = w[1].lerp(w[2], 0.75 if kind == "open" else 0.55)
	if locked: top = w[0].lerp(w[1], 0.35).darkened(0.12)
	var deep := 9 if not locked else 5
	var cy := 29
	for x in range(-28, 28):
		var hh := (28.0 - absf(x + 0.5)) / 2.0
		var y0 := cy - int(hh)
		var y1 := cy + int(hh)
		var left := x < 0
		var side: Color = w[0].lerp(w[1], 0.4 if left else 0.05)
		if locked: side = side.darkened(0.25)
		img.fill_rect(Rect2i(29 + x, y1, 1, deep), side)
		if not locked and x % 7 == 0: img.fill_rect(Rect2i(29 + x, y1 + 3, 1, 4), side.darkened(0.25))
		img.fill_rect(Rect2i(29 + x, y1 + deep, 1, 1), Color("14101c"))
		img.fill_rect(Rect2i(29 + x, y0, 1, maxi(1, y1 - y0)), top)
		img.fill_rect(Rect2i(29 + x, y0, 1, 1), top.lightened(0.22))
		img.fill_rect(Rect2i(29 + x, y1 - 1, 1, 1), top.lightened(0.1) if left else top.darkened(0.18))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	for i in 14:
		var p := Vector2(rng.randf_range(-22, 22), 0)
		var room := (26.0 - absf(p.x)) / 2.0 - 1
		p.y = rng.randf_range(-room, room)
		img.fill_rect(Rect2i(29 + int(p.x), cy + int(p.y), rng.randi_range(1, 3), 1), top.lightened(0.12) if i % 2 else top.darkened(0.13))
	if locked:
		var n := int(kind.right(1))
		for i in 4 + n:
			var p := Vector2(rng.randf_range(-15, 15), 0)
			p.y = rng.randf_range(-1, 1) * (24.0 - absf(p.x)) / 2.4
			var at := Vector2i(29 + int(p.x), cy + int(p.y))
			var c: Color = w[0].lerp(w[1], 0.7)
			var r := rng.randi_range(4, 7)
			if (i + n) % 3 == 0:  # 바위
				for k in r: img.fill_rect(Rect2i(at.x - r + k / 2 + 1, at.y - k, (r - k / 2) * 2 - 2, 1), c.lightened(0.12) if k > r * 0.6 else c.darkened(0.15))
				img.fill_rect(Rect2i(at.x, at.y - r + 2, maxi(1, r / 2), r - 2), c.darkened(0.35))
			else:  # 가시덤불
				for k in 9:
					var a := rng.randf_range(-2.8, -0.3)
					var d := Vector2.from_angle(a)
					for j in r + 2: img.fill_rect(Rect2i(at.x + int(d.x * j), at.y + int(d.y * j * 0.9), 1, 1), w[0].darkened(0.45) if k % 3 else c)
	cache[key] = ImageTexture.create_from_image(img)
	return cache[key]
