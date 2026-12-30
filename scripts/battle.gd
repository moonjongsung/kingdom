class_name Battle
extends RefCounted
## 전투 계산만 담당한다. 그림은 main.gd와 fx.gd가 events를 읽어서 그린다.
## 화면 없이도 돌아가므로 tests/에서 자동으로 수백 판을 돌려 볼 수 있다.

const WALL_X := 244.0
const TOP := 78.0
const BOTTOM := 238.0
const RIGHT := 630.0
const FATIGUE_AT := 40.0
const MAX_UNITS := 90  # 한 편의 최대 병사 수

class U:
	var side := 0          # 0 아군, 1 적
	var id := ""
	var pos := Vector2.ZERO
	var hp := 1.0
	var maxhp := 1.0
	var atk := 1.0
	var cd := 1.0
	var t := 0.0
	var reach := 12.0
	var speed := 30.0
	var radius := 5.0
	var target: U = null
	var think := 0.0
	var fixed := false     # 성과 탑은 움직이지 않고 맞지도 않는다
	var boss := false
	var shot := ""
	var splash := 0.0
	var leech := 0.0
	var poison := 0.0      # 공격력 대비 독 피해 비율
	var slow := 0.0
	var drain := 0.0
	var revive := 0.0
	var summon := 0.0
	var summon_t := 0.0
	var suicide := 0.0
	var burst := ""
	var dot := 0.0         # 걸려 있는 독의 초당 피해
	var dot_t := 0.0
	var slow_t := 0.0
	var flash := 0.0
	var lunge := 0.0
	var walking := false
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
var turrets: Array[U] = []
var shots: Array[Shot] = []
var events: Array[Dictionary] = []
var wall_hp := 300.0
var wall_max := 300.0
var time := 0.0
var over := false
var won := false
var kills := 0
var base_id := ""
var player_mult := {"atk": 1.0, "haste": 1.0}
var meteors := 0
var removed := 0
var meteor_t := 1.5
var heal_t := 3.0
var alive := [0, 0]
var wall_hit := 0.0
var year_now := 1
var sides: Array = [[], []]  # 편별 병사 목록 (빠른 탐색용)

static func enemy_power(year: int) -> float:
	return 0.58 * pow(1.215, year - 1)

static func army_count(id: String, year: int) -> int:
	var n: float = Data.CARDS[id].count[0] * (0.7 + 0.17 * year)
	return maxi(1, roundi(n * (0.68 if year in Data.BOSS_YEARS else 1.0)))

static func plot_neighbors(plots: Array, i: int, cols: int) -> Array:
	var out := []
	var c := i % cols
	var r := i / cols
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		var n: Vector2i = Vector2i(c, r) + d
		if n.x >= 0 and n.x < cols and n.y >= 0 and n.y < plots.size() / cols:
			var p = plots[n.y * cols + n.x]
			if p != null:
				out.append(p)
	return out

func setup(plots: Array, cols: int, plot_pos: Callable, year: int, enemy: String, decrees: Dictionary, meteor_count: int, seed_value: int) -> void:
	rng.seed = seed_value
	year_now = year
	wall_max = 300.0 + 25.0 * (year - 1)
	if decrees.has("wall"): wall_max *= 1.6
	player_mult.atk = 1.0 + 0.2 * decrees.get("arms", 0)
	player_mult.haste = 1.0 + 0.15 * decrees.get("tempo", 0)
	meteors = meteor_count
	for i in plots.size():
		var p = plots[i]
		if p == null: continue
		var c: Dictionary = Data.CARDS[p.id]
		if c.type == "base":
			base_id = p.id
			if p.id == "castle_steel": wall_max *= 1.25
		if c.type == "tower" or c.type == "base":
			var u := make(0, p.id, p.lvl)
			u.pos = plot_pos.call(i)
			u.fixed = true
			_apply_plot(u, p)
			u.t = rng.randf() * u.cd
			turrets.append(u)
		elif c.type == "troop":
			var revive := 0.0
			for n in plot_neighbors(plots, i, cols):
				if Data.CARDS[n.id].get("aura", "") == "revive":
					revive = 1.0 - (1.0 - revive) * (1.0 - Data.CARDS[n.id].value[n.lvl - 1])
			var row_y: float = plot_pos.call(i).y
			for k in mini(int(c.count[p.lvl - 1]) + int(p.count), 45):
				var u := make(0, p.id, p.lvl)
				_apply_plot(u, p)
				u.revive = revive
				var back: float = 14.0 if c.range > 40 else 52.0
				u.pos = Vector2(WALL_X + back + rng.randf_range(-6, 26), clampf(row_y + rng.randf_range(-26, 26), TOP, BOTTOM))
				_add(u)
	wall_hp = wall_max
	_enemy_army(year, enemy)

func _apply_plot(u: U, p: Dictionary) -> void:
	u.atk *= p.atk * player_mult.atk
	u.maxhp *= p.hp
	u.hp = u.maxhp
	u.cd /= p.haste * player_mult.haste
	u.leech += p.leech
	u.poison += p.poison
	u.splash += p.splash

func _enemy_army(year: int, enemy: String) -> void:
	var army: Array = Data.KINGS[enemy].army
	var power := enemy_power(year)
	var boss_year := year in Data.BOSS_YEARS
	for a in army.size():
		var c: Dictionary = Data.CARDS[army[a]]
		for k in army_count(army[a], year):
			var u := make(1, army[a], 1)
			u.maxhp *= power
			u.hp = u.maxhp
			u.atk *= power
			var x := RIGHT - (10.0 if c.range > 40 else 55.0) + rng.randf_range(-22, 14)
			u.pos = Vector2(minf(x, RIGHT), rng.randf_range(TOP + 6, BOTTOM - 4))
			_add(u)
	if boss_year:
		var b := U.new()
		b.side = 1
		b.id = "king_" + enemy
		b.boss = true
		b.maxhp = 430.0 * power
		b.hp = b.maxhp
		b.atk = 24.0 * power
		b.cd = 1.2
		b.reach = 22.0
		b.speed = 17.0
		b.radius = 11.0
		b.splash = 24.0
		b.pos = Vector2(RIGHT - 14, (TOP + BOTTOM) / 2)
		if enemy == "bone": b.summon = 4.0
		if enemy == "forest": b.poison = 0.8
		if enemy == "fire":
			b.reach = 100.0
			b.shot = "fire"
		if enemy == "steel": b.maxhp *= 1.3; b.hp = b.maxhp
		_add(b)

func make(side: int, id: String, lvl: int) -> U:
	var c: Dictionary = Data.CARDS[id]
	var u := U.new()
	u.side = side
	u.id = id
	u.atk = c.atk[lvl - 1]
	if c.has("hp"): u.maxhp = c.hp[lvl - 1]
	u.hp = u.maxhp
	u.cd = c.cd
	u.reach = c.range
	u.speed = c.get("speed", 0) * rng.randf_range(0.92, 1.08)
	u.shot = c.get("shot", "")
	u.splash = c.get("splash", 0)
	u.poison = c.get("poison", 0.0)
	u.slow = c.get("slow", 0.0)
	u.drain = c.get("drain", 0.0)
	u.summon = c.get("summon", 0.0)
	u.summon_t = u.summon * 0.6
	u.suicide = c.get("suicide", 0)
	u.burst = c.get("burst", "")
	u.think = rng.randf() * 0.2
	u.t = rng.randf() * 0.3
	return u

func _add(u: U) -> bool:
	if alive[u.side] >= MAX_UNITS: return false
	alive[u.side] += 1
	units.append(u)
	sides[u.side].append(u)
	return true

func raise_skeleton(side: int, pos: Vector2, like: U = null) -> void:
	var u := make(side, "skeleton", 1)
	if like != null:
		# 소환된 해골도 뒤로 갈수록 쓸모 있도록 부른 쪽의 힘을 일부 물려받는다
		u.maxhp = maxf(u.maxhp, like.maxhp * 0.5) if not like.boss else u.maxhp * 1.6
		u.atk = maxf(u.atk, like.atk * 0.5) if not like.boss else u.atk * 1.6
		u.hp = u.maxhp
	u.pos = Vector2(clampf(pos.x, WALL_X + 8, RIGHT), clampf(pos.y, TOP, BOTTOM))
	if _add(u):
		events.append({"t": "raise", "pos": u.pos})

func step(dt: float) -> void:
	if over: return
	time += dt
	wall_hit = maxf(0, wall_hit - dt)
	var fatigue := 1.0 + maxf(0.0, time - FATIGUE_AT) * 0.12
	for u in turrets:
		u.t -= dt
		u.lunge = maxf(0, u.lunge - dt)
		if u.t <= 0:
			var target := _nearest(u, u.reach + 40)
			if target != null:
				u.t = u.cd
				u.lunge = 0.15
				_shoot(u, target)
	var count := units.size()
	for i in count:
		var u := units[i]
		if not u.dead: _unit_step(u, dt, fatigue)
	_separate(dt)
	_shots_step(dt, fatigue)
	if base_id == "castle_forest":
		heal_t -= dt
		if heal_t <= 0:
			heal_t = 3.0
			for u in units:
				if u.side == 0 and not u.dead and u.hp < u.maxhp:
					u.hp = minf(u.maxhp, u.hp + u.maxhp * 0.04)
					events.append({"t": "heal", "pos": u.pos})
	if meteors > 0:
		meteor_t -= dt
		if meteor_t <= 0:
			meteor_t = 0.35
			meteors -= 1
			var foes: Array = sides[1].filter(func(x): return not x.dead)
			var at := Vector2(500, 160)
			if not foes.is_empty(): at = foes[rng.randi() % foes.size()].pos
			var m := U.new()
			m.atk = 45.0 * enemy_power(year_now) * player_mult.atk
			events.append({"t": "meteor", "pos": at})
			_explode(m, at, 38.0, m.atk)
	if removed > 0:
		removed = 0
		units = units.filter(func(x): return not x.dead)
		for s in 2: sides[s] = sides[s].filter(func(x): return not x.dead)
	if wall_hp <= 0:
		over = true
		won = false
	elif alive[1] <= 0:
		over = true
		won = true
	elif time > 90.0:
		over = true
		won = false

func _nearest(u: U, max_dist: float) -> U:
	var best: U = null
	var best_d := max_dist * max_dist
	for o: U in sides[1 - u.side]:
		if o.dead: continue
		var d := u.pos.distance_squared_to(o.pos)
		if d < best_d:
			best_d = d
			best = o
	return best

func _unit_step(u: U, dt: float, fatigue: float) -> void:
	u.age += dt
	u.flash = maxf(0, u.flash - dt)
	u.lunge = maxf(0, u.lunge - dt)
	u.t -= dt
	u.slow_t = maxf(0, u.slow_t - dt)
	if u.dot_t > 0:
		u.dot_t -= dt
		u.hp -= u.dot * dt
		if u.dot_t <= 0: u.dot = 0
		if u.hp <= 0:
			_die(u, null)
			return
	if u.summon > 0:
		u.summon_t -= dt
		if u.summon_t <= 0:
			u.summon_t = u.summon
			raise_skeleton(u.side, u.pos + Vector2(rng.randf_range(4, 14) * (1 if u.side == 0 else -1), rng.randf_range(-12, 12)), u)
	u.think -= dt
	if u.think <= 0 or u.target == null or u.target.dead:
		u.think = 0.35
		u.target = _nearest(u, 2000)
	var goal := u.pos
	var reach := u.reach
	var at_wall := false
	if u.target != null:
		goal = u.target.pos
		reach += u.target.radius
	# 적은 성벽이 더 가까우면 성벽을 친다
	if u.side == 1:
		var wall_d := u.pos.x - WALL_X
		if u.target == null or wall_d < u.pos.distance_to(goal):
			at_wall = true
			goal = Vector2(WALL_X, u.pos.y)
			reach = u.reach + 2
	elif u.target == null:
		u.walking = false
		return
	var d := u.pos.distance_to(goal)
	u.walking = d > reach
	if u.walking:
		var v := u.speed * (0.5 if u.slow_t > 0 else 1.0)
		u.pos += (goal - u.pos) / maxf(d, 0.01) * v * dt
		u.pos.x = clampf(u.pos.x, WALL_X + 6, RIGHT + 6)
		u.pos.y = clampf(u.pos.y, TOP, BOTTOM)
	elif u.t <= 0:
		u.t = u.cd * rng.randf_range(0.92, 1.08)
		u.lunge = 0.16
		if u.suicide > 0:
			events.append({"t": "explode", "pos": u.pos, "r": u.suicide})
			_explode(u, u.pos, u.suicide, u.atk * fatigue)
			if at_wall: _hit_wall(u.atk * fatigue)
			_die(u, null)
		elif u.shot != "":
			_shoot(u, null if at_wall else u.target)
		elif at_wall:
			_hit_wall(u.atk * fatigue)
			events.append({"t": "slash", "pos": Vector2(WALL_X + 2, u.pos.y), "side": u.side})
		else:
			events.append({"t": "slash", "pos": (u.pos + u.target.pos) / 2, "side": u.side, "big": u.boss})
			_land(u, u.target, u.target.pos, u.atk * fatigue)

func _hit_wall(dmg: float) -> void:
	wall_hp = maxf(0, wall_hp - dmg)
	wall_hit = 0.12
	events.append({"t": "wall"})

func _shoot(u: U, target: U) -> void:
	var s := Shot.new()
	s.kind = u.shot
	s.pos = u.pos + Vector2(0, -14 if u.fixed else -4)
	s.from = u
	s.target = target
	s.aim = target.pos if target != null else Vector2(WALL_X, u.pos.y)
	s.side = u.side
	s.speed = 300.0 if u.shot == "bolt" else (230.0 if u.shot == "arrow" else 150.0)
	shots.append(s)
	events.append({"t": "shoot", "pos": s.pos, "kind": s.kind})

func _shots_step(dt: float, fatigue: float) -> void:
	for s in shots:
		if s.target != null:
			if s.target.dead: s.target = null
			else: s.aim = s.target.pos
		var to := s.aim - s.pos
		var move := s.speed * dt
		if to.length() > move:
			s.pos += to.normalized() * move
			continue
		s.speed = 0.0
		if s.side == 1 and s.aim.x <= WALL_X + 1:
			_hit_wall(s.from.atk * fatigue)
			events.append({"t": "impact", "pos": s.aim, "kind": s.kind})
		else:
			events.append({"t": "impact", "pos": s.aim, "kind": s.kind})
			_land(s.from, s.target, s.aim, s.from.atk * fatigue)
	shots = shots.filter(func(x): return x.speed > 0.0)

func _land(from: U, target: U, at: Vector2, dmg: float) -> void:
	if from.splash > 0:
		if from.shot == "fire" or from.splash >= 20:
			events.append({"t": "explode", "pos": at, "r": from.splash})
		else:
			events.append({"t": "burn", "pos": at})
		if target != null: _damage(from, target, dmg)
		_explode(from, at, from.splash, dmg * 0.6, target)
	elif target != null:
		_damage(from, target, dmg)

func _explode(from: U, at: Vector2, r: float, dmg: float, skip: U = null) -> void:
	for o: U in sides[1 - from.side]:
		if not o.dead and o != skip and o.pos.distance_to(at) <= r + o.radius:
			_damage(from, o, dmg)

func _damage(from: U, o: U, dmg: float) -> void:
	if o.dead: return
	o.hp -= dmg
	o.flash = 0.09
	events.append({"t": "hit", "pos": o.pos, "dmg": dmg, "side": o.side, "big": from.fixed or from.suicide > 0 or from.boss})
	if from.leech > 0 and not from.dead:
		from.hp = minf(from.maxhp, from.hp + dmg * from.leech)
	if from.drain > 0 and from.side == 0:
		wall_hp = minf(wall_max, wall_hp + dmg * from.drain)
	if from.poison > 0:
		o.dot = maxf(o.dot, from.atk * from.poison / 3.0)
		o.dot_t = 3.0
	if from.slow > 0: o.slow_t = maxf(o.slow_t, from.slow)
	if o.hp <= 0: _die(o, from)

func _die(u: U, _by: U) -> void:
	if u.dead: return
	u.dead = true
	removed += 1
	alive[u.side] -= 1
	events.append({"t": "die", "pos": u.pos, "id": u.id, "side": u.side, "boss": u.boss})
	if u.burst == "poison":
		events.append({"t": "spore", "pos": u.pos})
		for o in units:
			if o.side != u.side and not o.dead and o.pos.distance_to(u.pos) < 26:
				o.dot = maxf(o.dot, u.atk * 0.8)
				o.dot_t = 3.0
	if u.side == 1:
		kills += 1
		if base_id == "castle_bone" and kills % 6 == 0:
			var s := make(0, "skeleton", 1)
			s.maxhp = u.maxhp * 0.6
			s.atk = maxf(s.atk, u.atk * 0.6)
			raise_skeleton(0, u.pos, s)
	elif u.revive > 0 and rng.randf() < u.revive:
		raise_skeleton(0, u.pos, u)

## 겹친 병사들을 살짝 밀어낸다. 격자에 나눠 담아 가까운 것끼리만 본다.
func _separate(dt: float) -> void:
	var cells := {}
	for u in units:
		if u.dead: continue
		var key := Vector2i(int(u.pos.x / 12), int(u.pos.y / 12))
		if not cells.has(key): cells[key] = []
		cells[key].append(u)
	for key in cells:
		for dx in range(0, 2):
			for dy in range(-1, 2):
				if dx == 0 and dy < 0: continue
				var other = cells.get(key + Vector2i(dx, dy))
				if other == null: continue
				for a in cells[key]:
					for b in other:
						if a == b: continue
						var diff: Vector2 = b.pos - a.pos
						var need: float = a.radius + b.radius - 1.0
						var d := diff.length()
						if d >= need: continue
						var push := (diff / d if d > 0.1 else Vector2.from_angle(rng.randf() * TAU)) * (need - d) * minf(1.0, dt * 6.0) * 0.5
						if not a.boss: a.pos -= push
						if not b.boss: b.pos += push
	for u in units:
		u.pos.x = clampf(u.pos.x, WALL_X + 6, RIGHT + 6)
		u.pos.y = clampf(u.pos.y, TOP, BOTTOM)
