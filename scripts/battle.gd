class_name Battle
extends RefCounted
## 자동 전투 계산. 아군은 왼쪽 위 왕국에서, 적은 오른쪽 아래에서 나와 비스듬히 맞붙는다.
## 화면 없이도 돌아가므로 tests/에서 자동으로 돌려 볼 수 있다.

const BOUNDS := Rect2(14, 58, 612, 290)
const ENEMY_GATE := Vector2(530, 282)
const ALONG := Vector2(0.894, -0.447)   # 적 진영이 늘어서는 방향
const FORWARD := Vector2(-0.894, -0.447) # 적이 나아가는 방향
const FATIGUE_AT := 45.0
const MAX_UNITS := 90

class U:
	var side := 0
	var id := ""
	var kind := ""        # 병종
	var theme := ""       # 어느 왕의 병사인지
	var pen := 0.0        # 방어 관통 비율
	var hunt := ""        # 먼저 노리는 상대
	var guard := false    # 뒤를 노리는 적을 붙잡는다
	var giant := 0.0      # 거대한 적에게 최대 체력의 몇 배를 더 주는지
	var lvl := 1
	var pos := Vector2.ZERO
	var hp := 1.0
	var maxhp := 1.0
	var shield := 0.0
	var armor := 0.0
	var crit := 0.0
	var crit_mult := 2.0
	var thorns := 0.0
	var cd0 := 1.0        # 스킬을 받기 전의 공격 간격
	var atk := 1.0
	var cd := 1.0
	var t := 0.0
	var reach := 12.0
	var speed := 30.0
	var radius := 5.0
	var target: U = null
	var think := 0.0
	var fixed := false
	var boss := false
	var shot := ""
	var suicide := false
	var fx := {}           # 언제 -> [[효과, 레벨], ...]
	var timers: Array = []
	var reborn := false
	var dot := 0.0
	var dot_t := 0.0
	var slow_t := 0.0
	var freeze_t := 0.0
	var flash := 0.0
	var lunge := 0.0
	var walking := false
	var face := 1
	var age := 0.0
	var dead := false

class Shot:
	var kind := ""
	var pos := Vector2.ZERO
	var from: U = null
	var target: U = null
	var aim := Vector2.ZERO
	var speed := 190.0
	var side := 0

var rng := RandomNumberGenerator.new()
var units: Array[U] = []
var sides: Array = [[], []]
var turrets: Array[U] = []
var shots: Array[Shot] = []
var events: Array[Dictionary] = []
var castle: U = null
var castle_pos := Vector2.ZERO
var castle_scale := 1.0
var castle_hp := 300.0
var castle_max := 300.0
var castle_hit := 0.0
var time := 0.0
var over := false
var won := false
var alive := [0, 0]
var removed := 0
var gold_found := 0
var gold_held := 0     # 전투를 시작할 때 가진 골드
var meteors := 0
var meteor_t := 1.0
var power := 1.0
var global_timers: Array = []

# ---------------------------------------------------------------- 적의 세기

static func enemy_level(year: int, trial: int = 0) -> int:
	if trial >= 8: year += 3
	return 1 if year < 6 else (2 if year < 13 else 3)

static func enemy_power(year: int) -> float:
	return 0.92 * pow(1.085, year - 1)

## 이번 해 적 구성: [{id, lvl, n}]
static func army(king: String, ally: String, year: int, guard: String = "", trial: int = 0) -> Array:
	var out := []
	var list: Array = Data.KINGS[king].army
	var lvl := enemy_level(year, trial)
	var boss := 0.7 if year in Data.BOSS_YEARS else 1.0
	for i in list.size():
		var from: int = [1, 2, 9][i]
		if year < from: continue
		var grow: float = 0.8 + 0.25 * year if i < 2 else 0.8 + 0.2 * (year - from)
		out.append({"id": list[i], "lvl": lvl, "n": maxi(1, roundi(Data.stat(list[i], "count", 1) * grow * boss))})
	if ally != "":
		var a: String = Data.KINGS[ally].army[0]
		out.append({"id": a, "lvl": lvl, "n": maxi(1, roundi(Data.stat(a, "count", 1) * (0.3 + 0.12 * year) * boss))})
	# 대비 부대가 오면 그만큼 본대가 줄어든다
	if guard != "":
		for o in out: o.n = maxi(1, roundi(o.n * 0.85))
		out.append({"id": guard, "lvl": lvl, "n": maxi(1, roundi(Data.stat(guard, "count", 1) * (0.35 + 0.1 * year)))})
	return out

static func unit_worth(id: String, lvl: int) -> float:
	return sqrt(Data.stat(id, "hp", lvl) * Data.stat(id, "atk", lvl) / maxf(0.4, Data.stat(id, "cd", lvl)))

static func enemy_worth(list: Array, mult: float, year: int) -> int:
	var sum := 0.0
	for a in list: sum += a.n * unit_worth(a.id, a.lvl)
	sum *= enemy_power(year) * mult
	if year in Data.BOSS_YEARS: sum *= 1.4
	return roundi(sum)

# ---------------------------------------------------------------- 준비

func setup(game: Game) -> void:
	rng.seed = game.rng.randi()
	var year := game.year
	power = enemy_power(year) * game.enemy_mult()
	castle_max = 320.0 + 45.0 * (year - 1)
	castle_scale = 1.0 + game.castle_bonus
	meteors = game.meteors
	gold_held = game.gold
	var once: Array[Effects.Ctx] = []
	for i in game.plots.size():
		var p = game.plots[i]
		if p == null: continue
		var c: Dictionary = Data.CARDS[p.id]
		var here := Game.plot_pos(i)
		var fx := {}
		for e in c.effects: _attach(fx, e, p.lvl, "self", once, here)
		for e in p.fx: _attach(fx, e, 1, "self", once, here)
		for j in game.neighbor_indices(i):
			for e in Data.CARDS[game.plots[j].id].effects: _attach(fx, e, game.plots[j].lvl, "neighbors", once, here)
		for e in game.global_fx:
			if Effects.INFO[e.do].kind == "unit" and Effects.fits(e, p.id): _attach(fx, e, 1, "all", once, here)
		if c.type in ["base", "tower"]:
			var u := make(0, p.id, p.lvl, fx)
			u.pos = here
			u.fixed = true
			_boost(u, p)
			u.t = rng.randf() * u.cd
			turrets.append(u)
			if c.type == "base":
				castle = u
				castle_pos = here
		elif c.type == "troop":
			var n := mini(game.troop_n(p), 60)
			for k in n:
				var u := make(0, p.id, p.lvl, fx)
				_boost(u, p)
				u.pos = here + Vector2(rng.randf_range(-18, 18), rng.randf_range(-8, 8))
				_add(u)
	_enemy_army(game)
	for e in game.global_fx:
		if Effects.INFO[e.do].kind != "battle": continue
		var c := _ctx(e, 1, castle, null, 0.0, castle_pos)
		if e.when == "castle_timer": global_timers.append({"c": c, "t": float(e.every)})
		else: once.append(c)
	if game.freeze_next > 0: once.append(_ctx({"do": "freeze_all", "value": game.freeze_next}, 1, castle, null, 0.0, castle_pos))
	for c in once: Effects.fire(c)
	for u in units: trigger(u, "battle_start", null, 0.0, u.pos)
	for u in turrets: trigger(u, "battle_start", null, 0.0, u.pos)
	castle_max *= castle_scale
	castle_hp = castle_max

func _attach(fx: Dictionary, e: Dictionary, lvl: int, via: String, once: Array, here: Vector2) -> void:
	var when: String = e.get("when", "play")
	if when in ["play", "year"]: return
	var to: String = e.get("to", "self")
	if via == "self" and to != "self": return
	if via != "self" and to != via: return
	if Effects.INFO[e.do].kind == "battle" and when == "battle_start":
		once.append(_ctx(e, lvl, null, null, 0.0, here))
		return
	if not fx.has(when): fx[when] = []
	fx[when].append([e, lvl])

func _boost(u: U, p: Dictionary) -> void:
	u.atk *= p.atk
	u.armor += p.armor
	u.maxhp *= p.hp
	u.hp = u.maxhp
	u.cd /= p.haste
	u.cd0 = u.cd

func _enemy_army(game: Game) -> void:
	var year := game.year
	var trait_fx := {}
	if game.foe_has_trait():
		for e in Data.KINGS[game.enemy].trait: _attach(trait_fx, e, 1, "self", [], Vector2.ZERO)
	for a in game.enemy_army():
		var fx := {}
		for e in Data.CARDS[a.id].effects: _attach(fx, e, a.lvl, "self", [], Vector2.ZERO)
		for w in trait_fx: fx[w] = fx.get(w, []) + trait_fx[w]
		var back := 34.0 if Data.stat(a.id, "range", 1) > 40 else -14.0
		for k in a.n:
			var u := make(1, a.id, a.lvl, fx)
			u.maxhp *= power
			u.hp = u.maxhp
			u.atk *= power
			u.pos = _inside(ENEMY_GATE + ALONG * rng.randf_range(-105, 105) - FORWARD * (back + rng.randf_range(-14, 14)))
			_add(u)
	if year in Data.BOSS_YEARS:
		var b := U.new()
		b.side = 1
		b.id = "king_" + game.enemy
		b.lvl = enemy_level(year, game.trial)
		b.boss = true
		b.theme = game.enemy
		b.maxhp = 700.0 * power * (1.0 + 0.3 * b.lvl) * (2.0 if game.trial >= 7 else 1.0)
		b.hp = b.maxhp
		b.atk = 26.0 * power * (0.8 + 0.2 * b.lvl)
		b.cd = 1.2
		b.armor = 10.0 + year
		b.reach = 24.0
		b.speed = 18.0
		b.radius = 11.0
		b.fx = trait_fx.duplicate()
		b.fx["hit"] = b.fx.get("hit", []) + [[{"do": "splash", "value": 24}, 1]]
		b.timers = _timers(b.fx)
		b.pos = ENEMY_GATE - FORWARD * 40
		_add(b)

func make(side: int, id: String, lvl: int, fx: Dictionary) -> U:
	var s: Dictionary = Data.CARDS[id].stats
	var u := U.new()
	u.side = side
	u.id = id
	u.kind = Data.class_of(id)
	u.theme = Data.CARDS[id].king
	u.pen = Data.stat(id, "pen", lvl)
	u.hunt = s.get("hunt", "")
	u.guard = s.get("guard", false)
	u.giant = Data.stat(id, "giant", lvl)
	u.lvl = lvl
	u.atk = Data.stat(id, "atk", lvl)
	u.maxhp = maxf(1.0, Data.stat(id, "hp", lvl))
	u.hp = u.maxhp
	u.cd = Data.stat(id, "cd", lvl)
	u.cd0 = u.cd
	u.reach = Data.stat(id, "range", lvl)
	u.speed = Data.stat(id, "speed", lvl) * rng.randf_range(0.92, 1.08)
	u.radius = s.get("size", 5)
	u.shot = s.get("shot", "")
	u.armor = Data.stat(id, "armor", lvl)
	u.crit = Data.stat(id, "crit", lvl)
	u.suicide = s.get("suicide", false)
	u.fx = fx
	for x in fx.get("hit", []):
		if x[0].do == "crit": u.crit += Effects.value_of(x[0], x[1])
	u.timers = _timers(fx)
	u.face = 1 if side == 0 else -1
	u.think = rng.randf() * 0.2
	u.t = rng.randf() * 0.3
	return u

func _timers(fx: Dictionary) -> Array:
	return fx.get("timer", []).map(func(x): return float(x[0].every) * rng.randf_range(0.5, 1.0))

func _add(u: U) -> bool:
	if alive[u.side] >= MAX_UNITS: return false
	alive[u.side] += 1
	units.append(u)
	sides[u.side].append(u)
	return true

func _inside(p: Vector2) -> Vector2:
	return p.clamp(BOUNDS.position, BOUNDS.end)

## 소환. like가 있으면 부른 병사의 힘을 일부 물려받아 뒤로 갈수록 쓸모가 있다.
func spawn(id: String, side: int, pos: Vector2, like: U = null) -> void:
	var fx := {}
	for e in Data.CARDS[id].effects: _attach(fx, e, 1, "self", [], pos)
	var u := make(side, id, 1, fx)
	if like != null and not like.boss and not like.fixed:
		u.maxhp = maxf(u.maxhp, like.maxhp * 0.5)
		u.atk = maxf(u.atk, like.atk * 0.5)
	elif side == 1:
		u.maxhp *= power
		u.atk *= power
	elif castle != null:
		var g := castle.atk / Data.stat(castle.id, "atk", 1)
		u.maxhp *= maxf(1.0, g * 0.8)
		u.atk *= maxf(1.0, g * 0.8)
	u.hp = u.maxhp
	u.reborn = true
	u.pos = _inside(pos)
	if _add(u): events.append({"t": "raise", "pos": u.pos})

func rebirth(u: U, ratio: float) -> void:
	var n := make(u.side, u.id, u.lvl, u.fx)
	n.maxhp = u.maxhp
	n.hp = u.maxhp * ratio
	n.atk = u.atk
	n.cd = u.cd
	n.cd0 = u.cd0
	n.armor = u.armor
	n.crit_mult = u.crit_mult
	n.thorns = u.thorns
	n.reborn = true
	n.pos = u.pos
	if _add(n): events.append({"t": "rebirth", "pos": u.pos})

# ---------------------------------------------------------------- 진행

func _ctx(e: Dictionary, lvl: int, u: U, target: U, dmg: float, pos: Vector2) -> Effects.Ctx:
	var c := Effects.Ctx.new()
	c.e = e
	c.lvl = lvl
	c.battle = self
	c.unit = u
	c.target = target
	c.dmg = dmg
	c.pos = pos
	c.side = u.side if u != null else 0
	return c

func trigger(u: U, when: String, target: U, dmg: float, pos: Vector2) -> void:
	for x in u.fx.get(when, []): Effects.fire(_ctx(x[0], x[1], u, target, dmg, pos))

func step(dt: float) -> void:
	if over: return
	time += dt
	castle_hit = maxf(0, castle_hit - dt)
	var fatigue := 1.0 + maxf(0.0, time - FATIGUE_AT) * 0.12
	for u in turrets:
		u.t -= dt
		u.lunge = maxf(0, u.lunge - dt)
		if u.t <= 0:
			var target := nearest_from(u.pos, 0, u.reach)
			if target != null:
				u.t = u.cd
				u.lunge = 0.15
				_shoot(u, target)
	for i in units.size():
		if not units[i].dead: _unit_step(units[i], dt, fatigue)
	_separate(dt)
	_shots_step(dt, fatigue)
	for g in global_timers:
		g.t -= dt
		if g.t <= 0:
			g.t = float(g.c.e.every)
			Effects.fire(g.c)
	if meteors > 0:
		meteor_t -= dt
		if meteor_t <= 0:
			meteor_t = 0.35
			meteors -= 1
			var foes: Array = sides[1].filter(func(x): return not x.dead)
			var at: Vector2 = foes[rng.randi() % foes.size()].pos if not foes.is_empty() else ENEMY_GATE
			events.append({"t": "meteor", "pos": at})
			blast(castle, at, 38.0, 55.0 * power)
	if removed > 0:
		removed = 0
		units = units.filter(func(x): return not x.dead)
		for s in 2: sides[s] = sides[s].filter(func(x): return not x.dead)
	if castle_hp <= 0: over = true
	elif alive[1] <= 0:
		over = true
		won = true
	elif time > 100.0: over = true

func nearest_from(pos: Vector2, side: int, max_dist: float, skip: Array = []) -> U:
	var best: U = null
	var best_d := max_dist * max_dist
	for o: U in sides[1 - side]:
		if o.dead: continue
		var d := pos.distance_squared_to(o.pos)
		if d < best_d and not skip.has(o):
			best_d = d
			best = o
	return best

const GUARD_REACH := 44.0

func _prey(u: U, o: U) -> bool:
	match u.hunt:
		"back": return o.reach > Data.FAR and not o.boss
		"big": return o.radius >= Data.GIANT_SIZE
	return false

## 누구를 공격할지: 노리는 상대가 있으면 그쪽부터, 창병이 가까이 있으면 창병에게 붙잡힌다
func find_target(u: U) -> U:
	if u.hunt == "": return nearest_from(u.pos, u.side, 2000)
	var best: U = null
	var best_d := INF
	var holder: U = null
	var hold_d := GUARD_REACH * GUARD_REACH
	for o: U in sides[1 - u.side]:
		if o.dead: continue
		var d := u.pos.distance_squared_to(o.pos)
		if o.guard and u.hunt == "back" and d < hold_d:
			hold_d = d
			holder = o
		if d < best_d and _prey(u, o):
			best_d = d
			best = o
	if holder != null: return holder
	if u.hunt == "crowd": return _crowd(u)
	return best if best != null else nearest_from(u.pos, u.side, 2000)

## 몇 명만 살펴보고 주위에 동료가 가장 많은 적을 고른다
func _crowd(u: U) -> U:
	var foes: Array = sides[1 - u.side].filter(func(o): return not o.dead)
	var best: U = null
	var most := -INF
	for i in mini(8, foes.size()):
		var o: U = foes[rng.randi() % foes.size()]
		var n := 0.0
		for q: U in foes:
			if q.pos.distance_squared_to(o.pos) < 900.0: n += 1.0
		n -= u.pos.distance_to(o.pos) * 0.02
		if n > most:
			most = n
			best = o
	return best

func _unit_step(u: U, dt: float, fatigue: float) -> void:
	u.age += dt
	u.flash = maxf(0, u.flash - dt)
	u.lunge = maxf(0, u.lunge - dt)
	u.slow_t = maxf(0, u.slow_t - dt)
	if u.dot_t > 0:
		u.dot_t -= dt
		u.hp -= u.dot * dt
		if u.dot_t <= 0: u.dot = 0
		if u.hp <= 0:
			_die(u, null)
			return
	if u.freeze_t > 0:
		u.freeze_t -= dt
		u.walking = false
		return
	u.t -= dt * (0.6 if u.slow_t > 0 else 1.0)
	for i in u.timers.size():
		u.timers[i] -= dt
		if u.timers[i] <= 0:
			var x: Array = u.fx.timer[i]
			u.timers[i] = float(x[0].every)
			Effects.fire(_ctx(x[0], x[1], u, null, 0.0, u.pos))
	u.think -= dt
	if u.think <= 0 or u.target == null or u.target.dead:
		u.think = 0.35
		u.target = find_target(u)
	var goal := u.pos
	var reach := u.reach
	var at_castle := false
	if u.target != null:
		goal = u.target.pos
		reach += u.target.radius
	if u.side == 1:
		if u.target == null or (not _prey(u, u.target)) and u.pos.distance_to(castle_pos) - 18 < u.pos.distance_to(goal):
			at_castle = true
			goal = castle_pos
			reach = u.reach + 18
	elif u.target == null:
		u.walking = false
		return
	var d := u.pos.distance_to(goal)
	if absf(goal.x - u.pos.x) > 2: u.face = 1 if goal.x > u.pos.x else -1
	u.walking = d > reach
	if u.walking:
		u.pos = _inside(u.pos + (goal - u.pos) / maxf(d, 0.01) * u.speed * (0.5 if u.slow_t > 0 else 1.0) * dt)
	elif u.t <= 0:
		u.t = u.cd * rng.randf_range(0.92, 1.08)
		u.lunge = 0.16
		var dmg := u.atk * fatigue
		if u.suicide:
			if at_castle: _hit_castle(dmg)
			_die(u, null)
		elif u.shot != "": _shoot(u, null if at_castle else u.target)
		elif at_castle:
			_hit_castle(dmg)
			events.append({"t": "slash", "pos": u.pos.lerp(goal, 0.4), "side": 1, "big": u.boss})
		else:
			events.append({"t": "slash", "pos": u.pos.lerp(u.target.pos, 0.5), "side": u.side, "big": u.boss or u.radius >= 8, "dir": u.face})
			strike(u, u.target, u.target.pos, dmg)

func _hit_castle(dmg: float) -> void:
	castle_hp = maxf(0, castle_hp - dmg)
	castle_hit = 0.12
	events.append({"t": "wall"})

func heal_castle(amount: float, side: int) -> void:
	if side == 0: castle_hp = minf(castle_max, castle_hp + amount)

func heal(u: U, ratio: float) -> void:
	if u.dead or u.hp >= u.maxhp: return
	u.hp = minf(u.maxhp, u.hp + u.maxhp * ratio)
	events.append({"t": "heal", "pos": u.pos})

func freeze(u: U, seconds: float) -> void:
	if u.freeze_t <= 0: events.append({"t": "freeze", "pos": u.pos})
	u.freeze_t = maxf(u.freeze_t, seconds * (0.4 if u.boss else 1.0))

func knock(u: U, dist: float) -> void:
	if u.dead or u.boss: return
	var away := -FORWARD if u.side == 1 else FORWARD
	u.pos = _inside(u.pos + away * dist * 5.0 / maxf(5.0, u.radius))

func _shoot(u: U, target: U) -> void:
	var s := Shot.new()
	s.kind = u.shot
	s.pos = u.pos + Vector2(0, -26 if u.fixed else -5)
	s.from = u
	s.target = target
	s.aim = target.pos if target != null else castle_pos
	s.side = u.side
	s.speed = {"bolt": 300.0, "bullet": 380.0, "quarrel": 420.0, "arrow": 230.0, "beam": 900.0, "bolt_l": 900.0}.get(u.shot, 160.0)
	shots.append(s)
	events.append({"t": "shoot", "pos": s.pos, "kind": s.kind, "to": s.aim})

func _shots_step(dt: float, fatigue: float) -> void:
	for s in shots:
		if s.target != null:
			if s.target.dead: s.target = null
			else: s.aim = s.target.pos + Vector2(0, -4)
		var to := s.aim - s.pos
		var move := s.speed * dt
		if to.length() > move:
			s.pos += to.normalized() * move
			continue
		s.speed = 0.0
		events.append({"t": "impact", "pos": s.aim, "kind": s.kind})
		if s.side == 1 and s.target == null and s.aim.distance_to(castle_pos) < 3: _hit_castle(s.from.atk * fatigue)
		else: strike(s.from, s.target, s.aim + Vector2(0, 4 if s.target != null else 0), s.from.atk * fatigue)
	shots = shots.filter(func(x): return x.speed > 0.0)

## 공격 한 번: 피해를 주고 "공격할 때" 효과를 일으킨다
func strike(from: U, target: U, at: Vector2, dmg: float) -> void:
	var crit := target != null and from.crit > 0 and rng.randf() < from.crit
	if crit:
		dmg *= from.crit_mult
		events.append({"t": "crit", "pos": target.pos})
	if target != null and from.giant > 0 and target.radius >= Data.GIANT_SIZE: dmg += target.maxhp * from.giant * (0.25 if target.boss else 1.0)
	if target != null: damage(from, target, dmg, crit)
	for x in from.fx.get("hit", []):
		if x[0].do == "crit" or (target == null and x[0].do != "splash"): continue
		Effects.fire(_ctx(x[0], x[1], from, target, dmg, at))

func blast(from: U, at: Vector2, r: float, dmg: float, skip: U = null) -> void:
	for o: U in sides[1 - from.side].duplicate():
		if not o.dead and o != skip and o.pos.distance_to(at) <= r + o.radius: damage(from, o, dmg)

func damage(from: U, o: U, dmg: float, big: bool = false) -> void:
	if o.dead: return
	dmg *= Data.theme_versus(from.theme, o.theme)
	if from.kind != "" and o.kind != "": dmg *= Data.versus(from.kind, o.kind)
	if o.hunt == "back" and from.shot != "" and not from.fixed: dmg *= Data.DODGE
	# 관통은 방어력이 0보다 클 때만 듣는다
	dmg *= Data.armor_mult(o.armor * (1.0 - from.pen) if o.armor > 0 else o.armor)
	var left := dmg
	if o.shield > 0:
		var used := minf(o.shield, left)
		o.shield -= used
		left -= used
	o.hp -= left
	o.flash = 0.09
	# 가시: 붙어서 때린 적에게 되돌려 준다
	if o.thorns > 0 and from.shot == "" and not from.fixed and not from.dead and from != o:
		from.hp -= dmg * o.thorns
		if from.hp <= 0: _die(from, o)
	events.append({"t": "hit", "pos": o.pos, "dmg": dmg, "side": o.side, "big": big or from.fixed or from.boss})
	if o.hp <= 0: _die(o, from)

func _die(u: U, by: U) -> void:
	if u.dead: return
	u.dead = true
	removed += 1
	alive[u.side] -= 1
	events.append({"t": "die", "pos": u.pos, "id": u.id, "side": u.side, "boss": u.boss, "face": u.face, "lvl": u.lvl})
	trigger(u, "death", by, 0.0, u.pos)
	if by != null and not by.boss: trigger(by, "kill", u, 0.0, u.pos)
	if u.side == 1 and castle != null: trigger(castle, "any_kill", u, 0.0, u.pos)

func _separate(dt: float) -> void:
	var cells := {}
	for u in units:
		if u.dead: continue
		var key := Vector2i(int(u.pos.x / 14), int(u.pos.y / 14))
		if not cells.has(key): cells[key] = []
		cells[key].append(u)
	var push_k := minf(1.0, dt * 6.0) * 0.5
	for key in cells:
		var here: Array = cells[key]
		for off: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
			var other = here if off == Vector2i.ZERO else cells.get(key + off)
			if other == null: continue
			for a: U in here:
				for b: U in other:
					if a == b: continue
					var diff := b.pos - a.pos
					var need := a.radius + b.radius - 1.0
					var d2 := diff.length_squared()
					if d2 >= need * need: continue
					var d := sqrt(d2)
					var push := (diff / d if d > 0.1 else Vector2.from_angle(rng.randf() * TAU)) * (need - d) * push_k
					if a.radius <= b.radius: a.pos -= push
					if b.radius <= a.radius: b.pos += push
	for u in units: u.pos = _inside(u.pos)
