class_name Game
extends RefCounted
## 한 판의 상태와 규칙. 화면과 무관하다.

const COLS := 5
const ROWS := 5
const ORIGIN := Vector2(172, 82)  # 맨 위 칸의 가운데
const HALF := Vector2(28, 14)     # 마름모 칸의 반폭, 반높이

var rng := RandomNumberGenerator.new()
var king := "steel"
var enemy := ""
var enemy_ally := ""
var enemy_after := ""     # 내년에 올 적. 미리 보여 줘서 상성을 준비할 수 있다
var year := 0
var lives := 3
var gold := 10
var income := 0
var luck := 0.0
var discount := 0.0
var extra_options := 0
var count_mult := 1.0     # 스킬로 늘거나 준 병사 수
var open: Array[bool] = []
var plots: Array = []
var hand: Array[String] = []
var decrees := {}
var global_fx: Array = []       # 칙령과 전설 카드가 남긴 영구 전투 효과
var yearly_mult := 1
var loot_count := 1
var castle_bonus := 0.0
var enemy_next := 0.0
var enemy_all := 0.0
var bounty: Array = []
var later: Array = []
var meteors := 0
var freeze_next := 0.0
var peace: Array[String] = []
var war: Array[String] = []
var queue: Array[Dictionary] = []  # 플레이어가 골라야 할 일: pick, unlock, event, shop, council, diplomat
var seen_events: Array[String] = []
var changed: Array[int] = []       # 방금 효과를 받은 칸 (연출용)
var message := ""
var victory := false
var last_worth := 0
var trial := 0          # 고난 단계
var guard := ""         # 이번 해에 오는 대비 부대
var kings_beaten := 0
var banked := false     # 스킬 점수를 이미 받았는지

func start(k: String, seed_value: int = -1, trial_level: int = 0, skills: Array = []) -> void:
	trial = trial_level
	if seed_value < 0: rng.randomize()
	else: rng.seed = seed_value
	king = k
	plots.resize(COLS * ROWS)
	open.resize(COLS * ROWS)
	for i in open.size(): open[i] = _ring(i) <= 1
	hand.assign([Data.KINGS[k].base] + Data.KINGS[k].start)
	if trial >= 5: lives = 2
	next_year()
	for id in skills:
		if Data.SKILLS.has(id): Effects.run_kingdom(self, Data.SKILLS[id].effects, -1)

static func _ring(i: int) -> int:
	return maxi(absi(i % COLS - 2), absi(i / COLS - 2))

static func plot_pos(i: int) -> Vector2:
	var c := i % COLS
	var r := i / COLS
	return ORIGIN + Vector2((c - r) * HALF.x, (c + r) * HALF.y)

static func plot_at(p: Vector2) -> int:
	var q := (p - ORIGIN) / HALF
	var c := roundi((q.x + q.y) / 2.0)
	var r := roundi((q.y - q.x) / 2.0)
	if c < 0 or r < 0 or c >= COLS or r >= ROWS: return -1
	return r * COLS + c

func shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp

# ---------------------------------------------------------------- 등급 뽑기

## 등급이 높을수록 드물다. 해가 갈수록, 운이 좋을수록 높은 등급이 조금씩 더 나온다.
func rarity_weights(bonus: float = 0.0) -> Array:
	var l := luck + bonus + (year - 1) * 0.14
	return [Data.RARITY_WEIGHTS[0] * pow(0.82, l), Data.RARITY_WEIGHTS[1], Data.RARITY_WEIGHTS[2] * pow(1.14, l), Data.RARITY_WEIGHTS[3] * pow(1.1, l)]

func roll_rarity(at_least: String = "common", bonus: float = 0.0) -> int:
	var w := rarity_weights(bonus)
	var low := Data.RARITIES.find(at_least)
	var sum := 0.0
	for i in range(low, 4): sum += w[i]
	var x := rng.randf() * sum
	for i in range(low, 4):
		x -= w[i]
		if x <= 0: return i
	return 3

func roll_card(kings: Array, at_least: String = "common", bonus: float = 0.0, types: Array = [], skip: Array = []) -> String:
	var want := roll_rarity(at_least, bonus)
	var low := Data.RARITIES.find(at_least)
	# 원하는 등급의 카드가 없으면 가까운 등급에서 찾는다
	var order := range(want, low - 1, -1) + range(want + 1, 4) + range(low - 1, -1, -1)
	for r in order:
		var pool := []
		for k in kings:
			for id in Data.POOLS[k]:
				var c: Dictionary = Data.CARDS[id]
				if c.rarity == Data.RARITIES[r] and not skip.has(id) and (types.is_empty() or c.type in types): pool.append(id)
		if not pool.is_empty(): return _weighted(pool)
	return "tax"

func _weighted(pool: Array) -> String:
	var sum := 0.0
	for id in pool: sum += Data.weight(id)
	var x := rng.randf() * sum
	for id in pool:
		x -= Data.weight(id)
		if x <= 0: return id
	return pool[-1]

func roll_options(n: int, kings: Array, at_least: String = "common", bonus: float = 0.0, types: Array = []) -> Array:
	var out := []
	for i in n: out.append(roll_card(kings, at_least, bonus, types, out))
	return out

# ---------------------------------------------------------------- 해의 흐름

func next_year() -> void:
	year = mini(year + 1, Data.FINAL_YEAR)
	changed.clear()
	if year > 1:
		yearly_growth()
		gold += income
		hand.append(roll_card([king]))
		if rng.randf() < 0.12: hand[-1] = roll_card(["neutral"])
	for l in later.duplicate():
		if l.year <= year:
			later.erase(l)
			message = "예언이 이루어졌습니다"
			Effects.run_kingdom(self, l.effects, -1)
	var pool := _foes(year)
	enemy = enemy_after if pool.has(enemy_after) else pool[rng.randi() % pool.size()]
	enemy_ally = ""
	if year >= 10:
		var rest := pool.filter(func(k): return k != enemy)
		enemy_ally = rest[rng.randi() % rest.size()]
	var next := _foes(year + 1)
	enemy_after = next[rng.randi() % next.size()]
	guard = ""
	var mine := main_class()
	if mine != "" and not year in Data.BOSS_YEARS:
		if (trial >= 3 and year >= 3) or (year >= 6 and rng.randf() < 0.5): guard = Data.COUNTERS[mine]

## 다음에 올 수 있는 적: 화친한 왕은 빼고, 전쟁 중인 왕은 더 자주
## 준비할 시간이 없는 첫 두 해에는 상성이 불리한 왕이 오지 않는다
func _foes(when: int) -> Array:
	var pool := []
	for k in Data.KINGS:
		if k == king or peace.has(k) or (k == enemy and not war.has(k)) or (when < 3 and Data.king_edge(king, k) < 0): continue
		pool.append(k)
		if war.has(k): pool.append_array([k, k])
	return pool

## 우리 군대에서 가장 비중이 큰 병종
func main_class() -> String:
	var sum := {}
	var best := ""
	for p in plots:
		if p == null or Data.CARDS[p.id].type != "troop": continue
		var c := Data.class_of(p.id)
		sum[c] = sum.get(c, 0.0) + troop_n(p) * Battle.unit_worth(p.id, p.lvl) * sqrt(p.hp * p.atk * p.haste)
		if best == "" or sum[c] > sum[best]: best = c
	return best

func foe_has_trait() -> bool:
	return year >= 5 or trial >= 4

func trial_power() -> float:
	return 1.0 + 0.12 * mini(trial, 5) + 0.15 * clampi(trial - 5, 0, 2) + (0.2 if trial >= 8 else 0.0)

func yearly_growth() -> void:
	for i in plots.size():
		var p = plots[i]
		if p == null: continue
		Effects.run_kingdom(self, Data.CARDS[p.id].effects.filter(func(e): return e.get("when", "") == "year"), i, p.lvl, yearly_mult)

## foe는 적으로 만났을 때 유난히 약한 왕을 끌어올리는 값
func enemy_mult() -> float:
	return (trial_power() * (1.0 + enemy_next + enemy_all) * (1.1 if war.has(enemy) else 1.0)) * Data.KINGS[enemy].get("foe", 1.0)

func enemy_army() -> Array:
	return Battle.army(enemy, enemy_ally, year, guard, trial)

func enemy_worth() -> int:
	return Battle.enemy_worth(enemy_army(), enemy_mult(), year)

func my_worth() -> int:
	var sum := 0.0
	for p in plots:
		if p == null or not Data.is_fighter(p.id): continue
		if Data.CARDS[p.id].type == "troop":
			sum += troop_n(p) * Battle.unit_worth(p.id, p.lvl) * sqrt(p.hp * p.atk * p.haste)
		else: sum += Data.stat(p.id, "atk", p.lvl) / Data.stat(p.id, "cd", p.lvl) * p.atk * p.haste * 3.0
	return roundi(sum)

# ---------------------------------------------------------------- 땅과 카드

func has_base() -> bool:
	return plots.any(func(p): return p != null and Data.CARDS[p.id].type == "base")

## 이 칸에서 실제로 싸우는 병사 수
func troop_n(p: Dictionary) -> int:
	return maxi(1, roundi((int(Data.stat(p.id, "count", p.lvl)) + int(p.count)) * maxf(0.3, count_mult)))

func population() -> int:
	var n := 0
	for p in plots:
		if p != null and Data.CARDS[p.id].type == "troop": n += troop_n(p)
	return n

func neighbor_indices(i: int) -> Array:
	return _around(i).filter(func(j): return plots[j] != null)

static func _around(i: int) -> Array:
	var out := []
	if i < 0: return out
	if i % COLS > 0: out.append(i - 1)
	if i % COLS < COLS - 1: out.append(i + 1)
	if i / COLS > 0: out.append(i - COLS)
	if i / COLS < ROWS - 1: out.append(i + COLS)
	return out

func can_unlock(i: int) -> bool:
	return i >= 0 and not open[i] and _around(i).any(func(j): return open[j])

func locked_left() -> int:
	return open.count(false)

func unlock(i: int) -> bool:
	if queue.is_empty() or queue[0].t != "unlock" or not can_unlock(i): return false
	open[i] = true
	queue[0].n -= 1
	if queue[0].n <= 0 or locked_left() == 0: queue.pop_front()
	return true

func can_play(id: String, i: int) -> bool:
	if i < 0 or i >= plots.size() or not open[i]: return false
	var c: Dictionary = Data.CARDS[id]
	var p = plots[i]
	if c.type in ["base", "troop", "tower", "building"]:
		return p == null or (p.id == id and p.lvl < Data.MAX_LEVEL)
	if c.type == "enchant":
		if p == null or not Data.is_fighter(p.id): return false
		for e in c.effects:
			if e.when == "play" and not Effects.accepts(e, p): return false
			if e.when in ["timer", "death", "battle_start"] and Data.CARDS[p.id].type != "troop": return false
		return true
	for e in c.effects:
		if e.get("to", "") == "target" and not Effects.accepts(e, p): return false
	return true

func play(hand_index: int, i: int) -> bool:
	var id := hand[hand_index]
	if not can_play(id, i): return false
	hand.remove_at(hand_index)
	changed.clear()
	var c: Dictionary = Data.CARDS[id]
	if c.type in ["base", "troop", "tower", "building"]:
		if plots[i] == null: plots[i] = {"id": id, "lvl": 1, "atk": 1.0, "hp": 1.0, "haste": 1.0, "armor": 0.0, "count": 0, "count_f": 0.0, "fx": [], "marks": []}
		else: plots[i].lvl += 1
		return true
	if c.type == "enchant":
		plots[i].marks.append(id)
		for e in c.effects:
			if e.when != "play": plots[i].fx.append(e)
		Effects.run_kingdom(self, c.effects.filter(func(e): return e.when == "play"), i)
		return true
	Effects.run_kingdom(self, c.effects, i)
	return true

func discard(hand_index: int) -> bool:
	var c: Dictionary = Data.CARDS[hand[hand_index]]
	if c.type == "base": return false
	gold += discard_value(hand[hand_index])
	hand.remove_at(hand_index)
	return true

static func discard_value(id: String) -> int:
	return [1, 1, 2, 4][Data.RARITIES.find(Data.CARDS[id].rarity)]

func ready_to_fight() -> bool:
	return has_base() and hand.size() <= Data.HAND_LIMIT and queue.is_empty()

func make_battle() -> Battle:
	var b := Battle.new()
	last_worth = enemy_worth()
	b.setup(self)
	meteors = 0
	freeze_next = 0.0
	return b

## 전투가 끝난 뒤 할 일을 queue에 순서대로 넣는다.
func finish_battle(b: Battle) -> void:
	var won := b.won
	gold += b.gold_found
	message = ""
	var prize := bounty.duplicate()
	bounty.clear()
	enemy_next = 0.0
	if won:
		gold += win_gold()
		if year in Data.BOSS_YEARS: kings_beaten += 1
		if year >= Data.FINAL_YEAR:
			victory = true
			return
		var bonus := 3.0 if war.has(enemy) else 0.0
		if year in Data.BOSS_YEARS:
			queue.append({"t": "pick", "options": roll_options(3 + extra_options, [enemy], "rare", 1.0), "from": [[enemy], "rare", 1.0, []], "count": loot_count, "title": "왕의 보물을 고르세요"})
		else: queue.append({"t": "pick", "options": roll_options(3 + extra_options, [enemy], "common", bonus), "from": [[enemy], "common", bonus, []], "count": loot_count, "title": "전리품을 고르세요"})
		if not prize.is_empty(): Effects.run_kingdom(self, prize, -1)
	else:
		lives -= 1
		if lives <= 0 or year >= Data.FINAL_YEAR: return
	var what: String = Data.CALENDAR.get(year, "event")
	match what:
		"shop":
			var stock := roll_options(5, Data.KINGS.keys() + ["neutral"], "common", 1.5)
			queue.append({"t": "shop", "options": stock, "sold": [], "from": [Data.KINGS.keys() + ["neutral"], "common", 1.5, []]})
		"council":
			var ids := Data.DECREES.keys()
			shuffle(ids)
			queue.append({"t": "council", "options": ids.slice(0, 3)})
		"diplomat":
			var ks := Data.KINGS.keys().filter(func(k): return k != king)
			shuffle(ks)
			queue.append({"t": "diplomat", "options": ks.slice(0, 3)})
		"frontier": queue.append(event_step("frontier"))
		_:
			if year not in Data.BOSS_YEARS: queue.append(event_step(_random_event()))

## 이번에 보여 줄 선택지를 정한다: 이득만 있는 것 전부에, 확률에 따라 위험한 것 하나
func event_step(id: String) -> Dictionary:
	var list: Array = Data.EVENTS[id].choices.filter(func(c): return not c.has("risk"))
	var x := rng.randf()
	var size := "big" if x < Data.BIG_RISK else ("small" if x < Data.BIG_RISK + Data.SMALL_RISK else "")
	if size != "":
		var pool := Data.risks_of(id, size)
		list.append(pool[rng.randi() % pool.size()])
	return {"t": "event", "id": id, "choices": list}

func _random_event() -> String:
	var pool := Data.EVENTS.keys().filter(func(id): return not Data.EVENTS[id].get("fixed", false) and not seen_events.has(id))
	if pool.is_empty():
		seen_events.clear()
		return _random_event()
	var id: String = pool[rng.randi() % pool.size()]
	seen_events.append(id)
	return id

func win_gold() -> int:
	return 3 + year / 6 - (1 if trial >= 6 else 0)

## 판이 끝나면 받는 스킬 점수: 물리친 왕마다 1점, 끝까지 버티면 2점과 고난 단계만큼 더
## 성의 최대 체력 (화면 표시용)
func castle_health() -> int:
	var k := 1.0 + castle_bonus
	for e in global_fx:
		if e.do == "castle_hp": k += Effects.value_of(e, 1)
	for p in plots:
		if p == null: continue
		for e in Data.CARDS[p.id].effects:
			if e.do == "castle_hp": k += Effects.value_of(e, p.lvl)
	return roundi((320.0 + 45.0 * (year - 1)) * k)

func is_over() -> bool:
	return lives <= 0

# ---------------------------------------------------------------- 고르기

func take_pick(i: int) -> void:
	var s: Dictionary = queue[0]
	if not s.has("taken"): s.taken = []
	if s.taken.has(i): return
	s.taken.append(i)
	hand.append(s.options[i])
	if s.taken.size() >= mini(s.count, s.options.size()): queue.pop_front()

func can_choose(choice: Dictionary) -> bool:
	return gold >= int(choice.get("cost", 0)) and lives >= int(choice.get("need_lives", 0))

func choose_event(i: int) -> void:
	var choice: Dictionary = queue[0].choices[i]
	if not can_choose(choice): return
	queue.pop_front()
	gold -= int(choice.get("cost", 0))
	changed.clear()
	message = ""
	Effects.run_kingdom(self, choice.effects, -1)

## 이번 상점에서 한 장 살 때마다 남은 카드 값이 두 배가 된다
func price(id: String) -> int:
	var bought: int = queue[0].get("bought", 0) if not queue.is_empty() else 0
	return roundi(Data.PRICES[Data.CARDS[id].rarity] * (1.25 if trial >= 2 else 1.0) * (1.0 - discount)) * int(pow(2, bought))

## 새로고침 값: 같은 화면에서 30, 60, 90...
func reroll_cost() -> int:
	return Data.REROLL * (int(queue[0].get("rerolls", 0)) + 1)

func can_reroll() -> bool:
	if queue.is_empty() or not queue[0].has("from"): return false
	return gold >= reroll_cost() and queue[0].get("taken", []).is_empty()

func reroll() -> bool:
	if not can_reroll(): return false
	var s: Dictionary = queue[0]
	gold -= reroll_cost()
	s.rerolls = int(s.get("rerolls", 0)) + 1
	s.options = roll_options(s.options.size(), s.from[0], s.from[1], s.from[2], s.from[3])
	if s.t == "shop": s.sold = []
	return true

func buy(i: int) -> bool:
	var s: Dictionary = queue[0]
	var cost := price(s.options[i])
	if s.sold.has(i) or gold < cost: return false
	gold -= cost
	s.sold.append(i)
	s.bought = int(s.get("bought", 0)) + 1
	hand.append(s.options[i])
	return true

func take_decree(i: int) -> void:
	var id: String = queue.pop_front().options[i]
	decrees[id] = int(decrees.get(id, 0)) + 1
	changed.clear()
	Effects.run_kingdom(self, Data.DECREES[id].effects, -1)

func diplomacy(i: int, make_peace: bool) -> void:
	var k: String = queue.pop_front().options[i]
	if make_peace: peace.append(k)
	else: war.append(k)

func skip() -> void:
	queue.pop_front()
