class_name Fx
extends RefCounted
## 전투 이펙트. 원칙:
##  - 모든 조각은 정수 픽셀 위치, 2픽셀 이상 덩어리로 찍는다.
##  - 움직임은 1/20초 단위로 끊어서(held step) 도트 애니메이션처럼 보이게 한다.
##  - 한 번의 타격은 섬광, 형태, 파편, 연기 순서로 단계를 밟는다.
##  - 빛나는 것은 바닥에 빛 웅덩이를 남긴다.

const HOLD := 1.0 / 20.0
const MAX_PARTS := 700

class Part:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var gravity := 0.0
	var drag := 0.0
	var life := 0.5
	var age := 0.0
	var size := 2
	var ramp: Array = []
	var floor_y := 9999.0

class Mark:
	var kind := ""
	var pos := Vector2.ZERO
	var age := 0.0
	var life := 0.3
	var r := 16.0
	var side := 0
	var text := ""
	var color := Color.WHITE
	var tex: Texture2D = null
	var delay := 0.0
	var spin := 0.0
	var to := Vector2.ZERO

const FIRE := ["fff6d8", "ffd75e", "f08a34", "dc4a4a", "5e3a30"]
const SMOKE := ["93806c", "6e6260", "4e4a55"]
const SOUL := ["ffffff", "7ae6dc", "3a9aa8", "5f3789"]
const LEAF := ["e6f7a0", "6cbf52", "357a48"]
const STEEL := ["ffffff", "ffd75e", "93a3b8"]
const BLOOD := ["f4eedb", "dc4a4a", "8f2a48"]
const SPORE := ["e6f7a0", "b8d84a", "6cbf52", "357a48"]
const WATER := ["ffffff", "7ae6dc", "4a7ede", "2b4a99"]
const ICE := ["ffffff", "c8f4ff", "7ae6dc", "4a7ede"]
const BOLT := ["ffffff", "fff6a8", "ffd75e", "a568d8"]
const GOLD := ["ffffff", "ffd75e", "f08a34"]

const GOLD_COLOR := Color("ffd75e")

var parts: Array[Part] = []
var marks: Array[Mark] = []
var decals: Array[Mark] = []  # 바닥에 남는 그을음
var shake := 0.0
var hitstop := 0.0
var flash := 0.0
var rng := RandomNumberGenerator.new()
static var ramps := {}

static func ramp_of(src: Array) -> Array:
	if not ramps.has(src): ramps[src] = src.map(func(h): return Color(h))
	return ramps[src]

func clear() -> void:
	parts.clear()
	marks.clear()
	decals.clear()
	shake = 0
	hitstop = 0
	flash = 0

func burst(at: Vector2, n: int, ramp: Array, speed: float, life: float, size: int = 2, gravity: float = 160.0, up: float = 30.0) -> void:
	for i in n:
		if parts.size() >= MAX_PARTS: return
		var p := Part.new()
		p.pos = at + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
		p.vel = Vector2.from_angle(rng.randf() * TAU) * speed * rng.randf_range(0.3, 1.0) * Vector2(1, 0.7) - Vector2(0, up)
		p.gravity = gravity
		p.life = life * rng.randf_range(0.6, 1.15)
		p.size = size if rng.randf() < 0.55 else maxi(1, size - 1)
		p.ramp = ramp_of(ramp)
		p.drag = 1.5
		p.floor_y = at.y + rng.randf_range(3, 10)
		parts.append(p)

func smoke(at: Vector2, n: int, r: float, ramp: Array = SMOKE) -> void:
	for i in n:
		if parts.size() >= MAX_PARTS: return
		var p := Part.new()
		p.pos = at + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * r * Vector2(1, 0.6)
		p.vel = Vector2(rng.randf_range(-8, 8), rng.randf_range(-24, -10))
		p.drag = 1.2
		p.life = rng.randf_range(0.4, 0.85)
		p.age = -rng.randf() * 0.12
		p.size = rng.randi_range(3, 5)
		p.ramp = ramp_of(ramp)
		parts.append(p)

func mark(kind: String, at: Vector2, life: float, r: float = 16.0) -> Mark:
	var m := Mark.new()
	m.kind = kind
	m.pos = at
	m.life = life
	m.r = r
	marks.append(m)
	return m

func number(at: Vector2, text: String, color: Color) -> void:
	var m := mark("text", at + Vector2(rng.randi_range(-5, 5), -14), 0.6)
	m.text = text
	m.color = color

func tick(dt: float) -> void:
	shake = maxf(0, shake - dt * 14.0)
	hitstop = maxf(0, hitstop - dt)
	flash = maxf(0, flash - dt * 4.0)
	for p in parts:
		p.age += dt
		if p.age < 0: continue
		p.vel.y += p.gravity * dt
		p.vel *= maxf(0, 1.0 - p.drag * dt)
		p.pos += p.vel * dt
		if p.pos.y > p.floor_y and p.vel.y > 0:
			p.pos.y = p.floor_y
			p.vel = Vector2(p.vel.x * 0.5, -p.vel.y * 0.3)
	for m in marks: m.age += dt
	for m in decals: m.age += dt
	parts = parts.filter(func(p): return p.age < p.life)
	marks = marks.filter(func(m): return m.age < m.life + m.delay)
	decals = decals.filter(func(m): return m.age < m.life)

## 전투가 알려 준 사건을 이펙트로 바꾼다. 소리 이름을 돌려준다.
func on_event(e: Dictionary) -> String:
	var at: Vector2 = e.get("pos", Vector2.ZERO)
	match e.t:
		"slash":
			var m := mark("slash", at + Vector2(0, -5), 0.18, 15.0 if e.get("big", false) else 9.0)
			m.side = 0 if e.get("dir", 1 if e.side == 0 else -1) > 0 else 1
			if e.get("big", false): shake = maxf(shake, 2.0)
			return "slash"
		"hit":
			if e.big or e.dmg >= 25:
				number(at, str(int(round(e.dmg))), Color("ffd75e") if e.side == 1 else Color("ff8d7a"))
			burst(at + Vector2(0, -5), 2, BLOOD if e.side == 0 else STEEL, 50, 0.25, 2)
			return ""
		"shoot":
			mark("muzzle", at, 0.1, 4)
			if e.kind in ["beam", "bolt_l"]: zap(at, e.to, Color("ffe27a"))
			if e.kind in ["bullet", "ball"]: smoke(at, 2, 3)
			if e.kind == "ball": return "wall"
			return "bow" if e.kind in ["arrow", "bolt", "leaf", "bullet", "quarrel"] else "cast"
		"impact":
			match e.kind:
				"bolt":
					burst(at + Vector2(0, -4), 6, STEEL, 80, 0.3, 2)
					mark("star", at + Vector2(0, -5), 0.12, 7)
				"arrow": burst(at + Vector2(0, -4), 2, STEEL, 50, 0.2, 1)
				"soul":
					burst(at + Vector2(0, -5), 6, SOUL, 45, 0.4, 2, -40, 10)
					mark("ring", at + Vector2(0, -4), 0.2, 8).color = Color("7ae6dc")
				"leaf": burst(at + Vector2(0, -5), 5, LEAF, 45, 0.45, 2, 60)
				"ember": burst(at + Vector2(0, -4), 4, FIRE, 45, 0.3, 2)
				"blood": burst(at + Vector2(0, -5), 6, BLOOD, 50, 0.4, 2, 160)
				"water": burst(at + Vector2(0, -5), 7, WATER, 55, 0.4, 2, 170)
				"ice": burst(at + Vector2(0, -5), 5, ICE, 50, 0.4, 2, 90)
				"coin": burst(at + Vector2(0, -5), 4, GOLD, 60, 0.4, 2, 160)
				"beam", "bolt_l": burst(at + Vector2(0, -5), 5, BOLT, 70, 0.25, 2, 0)
				"bullet": burst(at + Vector2(0, -5), 3, STEEL, 60, 0.2, 2)
			return ""
		"chain":
			zap(at + Vector2(0, -5), e.to + Vector2(0, -5), Color("a8f0ff"))
			return ""
		"pierce":
			var m := mark("ray", at, 0.2, 2)
			m.to = e.to
			m.color = Color("fff6d8")
			burst(at + Vector2(0, -5), 5, STEEL, 80, 0.3, 2)
			return ""
		"strike":
			zap(at + Vector2(rng.randf_range(-30, 30), -190), at, Color("fff6a8"), 3)
			mark("ring", at, 0.25, 18).color = Color("ffe27a")
			burst(at + Vector2(0, -4), 12, BOLT, 95, 0.4, 2)
			shake = maxf(shake, 2.0)
			return "boom"
		"freeze":
			burst(at + Vector2(0, -6), 4, ICE, 35, 0.4, 2, 40)
			return ""
		"wave":
			for i in 4:
				var m := mark("ring", at + Vector2(i * 40, i * 20), 0.7, 90 + i * 40)
				m.color = Color("7ae6dc")
			burst(at + Vector2(120, 70), 60, WATER, 190, 0.8, 3, 120, 60)
			shake = maxf(shake, 4.0)
			return "boom"
		"crit":
			mark("star", at + Vector2(0, -6), 0.16, 10)
			return ""
		"rebirth":
			mark("ring", at, 0.4, 14).color = GOLD_COLOR
			burst(at, 14, FIRE, 40, 0.7, 2, -90, 20)
			return "raise"
		"burn":
			burst(at + Vector2(0, -4), 5, ICE if e.get("kind", "") == "ice" else FIRE, 55, 0.35, 2)
			return ""
		"explode":
			explode(at, e.r)
			return "boom"
		"meteor":
			explode(at, 40)
			var m := mark("trail", at, 0.25, 40)
			m.color = Color("ffd75e")
			shake = maxf(shake, 5.0)
			flash = 0.35
			return "boom"
		"spore":
			burst(at + Vector2(0, -4), 14, SPORE, 60, 0.8, 3, -8, 6)
			mark("ring", at, 0.3, 24).color = Color("b8d84a")
			return ""
		"raise":
			mark("ring", at, 0.35, 9).color = Color("a568d8")
			burst(at, 8, SOUL, 22, 0.6, 2, -90, 12)
			return "raise"
		"heal":
			burst(at + Vector2(0, -6), 2, LEAF, 14, 0.5, 2, -50, 10)
			return ""
		"wall":
			shake = maxf(shake, 1.2)
			return "wall"
		"die":
			var g := mark("ghost", at, 0.25)
			g.tex = Art.tex(e.id, "flash" if e.side == 0 else "flash_enemy")
			smoke(at + Vector2(0, -4), 4 if not e.boss else 24, 5 if not e.boss else 16, ["f4eedb", "c2b59c", "93806c"])
			burst(at + Vector2(0, -5), 5, BLOOD if e.id != "skeleton" else ["ffffff", "f4eedb", "c2b59c"], 70, 0.5, 2)
			if e.boss:
				explode(at, 44)
				burst(at, 50, GOLD, 170, 1.1, 3, 220, 80)
				shake = 8
				hitstop = 0.25
				flash = 0.7
				return "boom"
			return "die"
	return ""

## 꺾인 번개 줄기
func zap(from: Vector2, to: Vector2, color: Color, w: int = 2) -> void:
	var m := mark("zap", from, 0.16, w)
	m.color = color
	m.to = to
	m.spin = rng.randf() * 99

func explode(at: Vector2, r: float) -> void:
	mark("blast", at, 0.32, r)
	mark("ring", at, 0.28, r * 1.15).color = Color("fff6d8")
	burst(at, int(6 + r * 0.35), FIRE, 60 + r * 2.0, 0.5, 3)
	smoke(at, int(3 + r * 0.18), r * 0.7)
	shake = maxf(shake, minf(4.0, r * 0.08))
	if decals.size() < 40:
		var d := Mark.new()
		d.pos = at
		d.r = r * 0.55
		d.life = 6.0
		decals.append(d)

func offset() -> Vector2:
	if shake < 0.5: return Vector2.ZERO
	return Vector2(rng.randi_range(-1, 1), rng.randi_range(-1, 1)) * ceilf(shake * 0.5)

# --- 그리기 ---

static func disc(ci: CanvasItem, at: Vector2, rx: float, ry: float, color: Color) -> void:
	var h := int(ry)
	for y in range(-h, h + 1):
		var w := int(rx * sqrt(maxf(0.0, 1.0 - float(y * y) / maxf(1.0, ry * ry + ry))))
		if w > 0: ci.draw_rect(Rect2(int(at.x) - w, int(at.y) + y, w * 2, 1), color)

static func ring(ci: CanvasItem, at: Vector2, r: float, squash: float, color: Color, thick: int = 2) -> void:
	var n := clampi(int(r * 2.2), 10, 60)
	for i in n:
		var p := (at + Vector2.from_angle(TAU * i / n) * Vector2(r, r * squash)).floor()
		ci.draw_rect(Rect2(p.x, p.y, thick, thick), color)

func draw_ground(ci: CanvasItem) -> void:
	for d in decals:
		var a := 0.35 if d.age < d.life * 0.6 else 0.18
		disc(ci, d.pos, d.r, d.r * 0.5, Color(0.17, 0.1, 0.12, a))
	for m in marks:
		if m.kind == "blast":
			disc(ci, m.pos, m.r * 1.5, m.r * 0.85, Color(1.0, 0.75, 0.3, 0.28 * (1.0 - m.age / m.life)))

func draw(ci: CanvasItem, font: Font) -> void:
	for p in parts:
		if p.age < 0: continue
		var k := floorf(p.age / HOLD) * HOLD / p.life
		var col: Color = p.ramp[mini(int(k * p.ramp.size()), p.ramp.size() - 1)]
		var s := p.size if k < 0.6 else maxi(1, p.size - 1)
		if p.size >= 3 and p.gravity == 0.0:
			# 연기: 네모 대신 모서리를 깎은 덩어리
			var q := p.pos.floor()
			ci.draw_rect(Rect2(q.x - s + 1, q.y - s, s * 2 - 2, s * 2), col)
			ci.draw_rect(Rect2(q.x - s, q.y - s + 1, s * 2, s * 2 - 2), col)
		else:
			ci.draw_rect(Rect2(p.pos.floor(), Vector2(s, s)), col)
	for m in marks:
		var t := clampf(floorf(m.age / HOLD) * HOLD / m.life, 0, 1)
		match m.kind:
			"slash": _slash(ci, m, t)
			"ghost":
				var s := m.tex.get_size()
				var squash := 1.0 if t < 0.35 else (0.55 if t < 0.7 else 0.2)
				ci.draw_texture_rect(m.tex, Rect2(floorf(m.pos.x - s.x / 2), floorf(m.pos.y - s.y * squash) + 2, s.x, ceilf(s.y * squash)), false)
			"ray":
				var w := 3.0 if m.age < m.life * 0.4 else 1.0
				ci.draw_line(m.pos + Vector2(0, -5), m.to + Vector2(0, -5), m.color, w)
			"zap":
				var n := maxi(3, int(m.pos.distance_to(m.to) / 9))
				var side := (m.to - m.pos).normalized().orthogonal()
				var prev := m.pos
				for i in range(1, n + 1):
					var q := m.pos.lerp(m.to, float(i) / n)
					if i < n: q += side * sin(i * 12.9 + m.spin + floorf(t * 3)) * 6
					ci.draw_line(prev.floor(), q.floor(), Color(m.color, 0.45 if t > 0.5 else 0.8), m.r + (2 if t < 0.4 else 0))
					if t < 0.6: ci.draw_line(prev.floor(), q.floor(), Color.WHITE, maxf(1, m.r - 1))
					prev = q
			"muzzle": ci.draw_rect(Rect2(m.pos.floor() - Vector2(2, 2), Vector2(4, 4)), Color("fff6d8"))
			"star":
				var q := m.pos.floor()
				var l := int(m.r * (1.0 - t * 0.5))
				ci.draw_rect(Rect2(q.x - l, q.y, l * 2, 2), Color.WHITE)
				ci.draw_rect(Rect2(q.x, q.y - l, 2, l * 2), Color.WHITE)
			"ring":
				if t < 0.9: ring(ci, m.pos, m.r * (0.4 + 0.6 * sqrt(t)), 0.6, m.color, 2 if t < 0.5 else 1)
			"blast":
				var r := m.r * (0.55 + 0.3 * t)
				if t < 0.2:
					disc(ci, m.pos + Vector2(0, -4), r, r * 0.8, Color("fff6d8"))
				elif t < 0.75:
					var o := m.pos + Vector2(0, -5)
					for i in 5:
						var a := i * TAU / 5 + m.r
						disc(ci, o + Vector2.from_angle(a) * Vector2(r * 0.5, r * 0.4), r * 0.5 * (1.1 - t), r * 0.45 * (1.1 - t), Color("dc4a4a"))
					for i in 4:
						var a := i * TAU / 4 + m.r * 2
						disc(ci, o + Vector2.from_angle(a) * r * 0.3 - Vector2(0, 2), r * 0.42 * (1.0 - t), r * 0.4 * (1.0 - t), Color("f08a34"))
					disc(ci, o - Vector2(0, 2), r * 0.45 * (1.0 - t), r * 0.4 * (1.0 - t), Color("ffd75e"))
			"trail":
				for i in 12:
					var q := (m.pos + Vector2(-5, -11) * i).floor()
					var w := maxi(1, int((12 - i) * 0.7 * (1.0 - t)))
					ci.draw_rect(Rect2(q.x - w, q.y - w, w * 2, w * 2), Color("ffd75e") if i < 5 else Color("f08a34"))
	for m in marks:
		if m.kind == "text":
			var rise := floorf(minf(m.age / 0.2, 1.0) * 8)
			var q := (m.pos - Vector2(0, rise)).floor()
			for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				ci.draw_string(font, q + o - Vector2(12, 0), m.text, HORIZONTAL_ALIGNMENT_CENTER, 24, 12, Color("1a1423"))
			ci.draw_string(font, q - Vector2(12, 0), m.text, HORIZONTAL_ALIGNMENT_CENTER, 24, 12, m.color)

## 초승달 모양 베기: 앞쪽은 두껍고 꼬리로 갈수록 얇다
func _slash(ci: CanvasItem, m: Mark, t: float) -> void:
	var dir := 1.0 if m.side == 0 else -1.0
	var head := lerpf(-1.3, 1.2, minf(1.0, t * 1.8))
	var n := int(m.r * 1.6)
	for i in n:
		var k := float(i) / n
		var a := head - k * 1.7
		if a < -1.4: continue
		var p := (m.pos + Vector2(cos(a) * dir, sin(a)) * m.r).floor()
		var w := 3 if k < 0.35 and m.r > 12 else (2 if k < 0.6 else 1)
		ci.draw_rect(Rect2(p, Vector2(w, w)), Color.WHITE if k < 0.4 else (Color("ffe9a8") if m.side == 0 else Color("ffb0a0")))
