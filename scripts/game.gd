class_name Game
extends RefCounted
## 한 판(런)의 상태와 규칙. 화면과 무관하다.

const COLS := 5
const ROWS := 3
const GRID_X := 10
const GRID_Y := 82
const CELL := 44
const CELL_H := 52

var rng := RandomNumberGenerator.new()
var king := "steel"
var enemy := ""
var year := 0
var lives := 3
var gold := 10
var open_cols := 3
var plots: Array = []
var hand: Array[String] = []
var draw_pile: Array[String] = []
var decrees := {}
var meteors := 0
var victory := false
var events: Array[String] = []  # 이번 해 전투 뒤에 열릴 행사
var grown: Array[int] = []      # 이번 해에 성장한 칸 (연출용)

func start(k: String, seed_value: int = -1) -> void:
	if seed_value < 0: rng.randomize()
	else: rng.seed = seed_value
	king = k
	plots.resize(COLS * ROWS)
	hand.assign([Data.KINGS[k].base] + Data.KINGS[k].start)
	next_year()

func is_open(i: int) -> bool:
	return i % COLS < open_cols

func plot_pos(i: int) -> Vector2:
	return Vector2(GRID_X + (i % COLS) * CELL + CELL / 2, GRID_Y + (i / COLS) * CELL_H + CELL_H / 2)

func has_base() -> bool:
	for p in plots:
		if p != null and Data.CARDS[p.id].type == "base": return true
	return false

func next_year() -> void:
	year = mini(year + 1, Data.FINAL_YEAR)  # 마지막 해에 지면 목숨이 남은 동안 다시 도전한다
	grown.clear()
	if year > 1:
		_yearly_growth()
		_draw_card()
		if decrees.has("treasury"): gold += 8 * decrees.treasury
	var others := Data.KINGS.keys().filter(func(x): return x != king and (x != enemy or year in Data.BOSS_YEARS))
	enemy = others[rng.randi() % others.size()]
	events.clear()
	if year in Data.COUNCIL_YEARS: events.append("council")
	if year in Data.SHOP_YEARS: events.append("shop")
	if year in Data.LAND_YEARS: events.append("land")

func _yearly_growth() -> void:
	var mult := 1 + int(decrees.get("feast", 0))
	for i in plots.size():
		var p = plots[i]
		if p == null: continue
		var c: Dictionary = Data.CARDS[p.id]
		if not c.has("yearly"): continue
		var v: float = c.value[p.lvl - 1] * mult
		for j in neighbor_indices(i):
			var n = plots[j]
			var type: String = Data.CARDS[n.id].type
			if type == "building": continue
			if type != "troop" and c.yearly in ["count", "hp"]: continue
			n[c.yearly] += v
			if not grown.has(j): grown.append(j)

func neighbor_indices(i: int) -> Array:
	var out := []
	var c := i % COLS
	var r := i / COLS
	if c > 0: out.append(i - 1)
	if c < COLS - 1: out.append(i + 1)
	if r > 0: out.append(i - COLS)
	if r < ROWS - 1: out.append(i + COLS)
	return out.filter(func(j): return plots[j] != null)

func _draw_card() -> void:
	if draw_pile.is_empty():
		draw_pile.assign(Data.KINGS[king].deck)
		for i in range(draw_pile.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var tmp := draw_pile[i]
			draw_pile[i] = draw_pile[j]
			draw_pile[j] = tmp
	hand.append(draw_pile.pop_back())

func can_play(id: String, i: int) -> bool:
	if i < 0 or i >= plots.size() or not is_open(i): return false
	var c: Dictionary = Data.CARDS[id]
	var p = plots[i]
	match c.type:
		"base", "troop", "tower", "building":
			return p == null or (p.id == id and p.lvl < Data.MAX_LEVEL)
		"enchant":
			if p == null: return false
			var t: String = Data.CARDS[p.id].type
			if c.effect in ["hp", "leech"]: return t == "troop"
			return t != "building"
		"tome":
			if c.effect == "meteor": return true
			if p == null: return false
			var pt: String = Data.CARDS[p.id].type
			match c.effect:
				"level": return p.lvl < Data.MAX_LEVEL
				"count": return pt == "troop"
				"sacrifice": return pt != "base"
	return false

func play(hand_index: int, i: int) -> bool:
	var id := hand[hand_index]
	if not can_play(id, i): return false
	hand.remove_at(hand_index)
	var c: Dictionary = Data.CARDS[id]
	var p = plots[i]
	match c.type:
		"base", "troop", "tower", "building":
			if p == null:
				plots[i] = {"id": id, "lvl": 1, "atk": 1.0, "hp": 1.0, "haste": 1.0, "count": 0, "leech": 0.0, "poison": 0.0, "splash": 0.0}
			else:
				p.lvl += 1
		"enchant":
			p[c.effect] += c.value
		"tome":
			match c.effect:
				"level": p.lvl += 1
				"count": p.count += int(c.value)
				"meteor": meteors += int(c.value)
				"sacrifice":
					for j in neighbor_indices(i):
						plots[j].atk += c.value
						plots[j].hp += c.value
					plots[i] = null
	return true

func discard(hand_index: int) -> bool:
	if Data.CARDS[hand[hand_index]].type == "base": return false
	hand.remove_at(hand_index)
	gold += 5
	return true

func ready_to_fight() -> bool:
	return has_base() and hand.size() <= Data.HAND_LIMIT

func make_battle() -> Battle:
	var b := Battle.new()
	b.setup(plots, COLS, plot_pos, year, enemy, decrees, meteors, rng.randi())
	meteors = 0
	return b

func finish_battle(won: bool) -> void:
	if won:
		gold += 10
		if year >= Data.FINAL_YEAR: victory = true
	else: lives -= 1

func is_over() -> bool:
	return lives <= 0

func loot_options() -> Array:
	return _pick(Data.KINGS[enemy].deck, 3)

func shop_options() -> Array:
	var pool := []
	for k in Data.KINGS: pool += Data.KINGS[k].deck
	return _pick(pool, 4)

func decree_options() -> Array:
	return _pick(Data.DECREES.keys(), 3)

func _pick(from: Array, n: int) -> Array:
	var pool := []
	for x in from:
		if not pool.has(x): pool.append(x)
	var out := []
	while out.size() < n and not pool.is_empty():
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out

func price(id: String) -> int:
	return 18 if Data.CARDS[id].type in ["enchant", "tome"] else 14

func take_decree(id: String) -> void:
	decrees[id] = int(decrees.get(id, 0)) + 1
	match id:
		"draft":
			for p in plots:
				if p != null and Data.CARDS[p.id].type == "troop": p.count += 2
		"rebuild": lives += 1
		"treasury": gold += 40
		"gentry":
			var can := plots.filter(func(p): return p != null and p.lvl < Data.MAX_LEVEL)
			for p in _pick_plots(can, 3): p.lvl += 1

func _pick_plots(from: Array, n: int) -> Array:
	var out := []
	while out.size() < n and not from.is_empty():
		out.append(from.pop_at(rng.randi() % from.size()))
	return out

func expand() -> void:
	open_cols = mini(COLS, open_cols + 1)
