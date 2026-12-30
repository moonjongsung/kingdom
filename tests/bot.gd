class_name Bot
## 자동 플레이어. balance.gd와 tour.gd가 함께 쓴다.

static func score(g: Game, id: String, i: int, smart: bool) -> float:
	if not g.can_play(id, i): return -1.0
	if not smart: return g.rng.randf()
	var c: Dictionary = Data.CARDS[id]
	var p = g.plots[i]
	if c.type == "base": return 100.0 + (5.0 if i == 6 else 0.0)
	var near := 0.0
	for j in g.neighbor_indices(i):
		var t: String = Data.CARDS[g.plots[j].id].type
		if (c.type == "building" and t == "troop") or (c.type == "troop" and t == "building"): near += 1.5
	var rank := Data.RARITIES.find(c.rarity) * 2.0
	if c.type in ["troop", "tower", "building"]:
		if p == null: return 4.0 + near + rank + (2.0 if c.type == "troop" else 0.0)
		return 9.0 + rank + p.count * 0.1
	if c.effects.any(func(e): return e.do == "destroy"): return 0.0
	if p == null: return 5.0 + rank
	return 5.0 + rank + p.lvl + p.count * 0.2 + (Data.RARITIES.find(Data.CARDS[p.id].rarity))

static func best_move(g: Game, smart: bool) -> Array:
	var best := 0.0
	var out := []
	for h in g.hand.size():
		for i in g.plots.size():
			var s := score(g, g.hand[h], i, smart)
			if s >= 0 and not g.has_base() and Data.CARDS[g.hand[h]].type == "base": s += 1000
			if s > best:
				best = s
				out = [h, i]
	return out

static func worst_card(g: Game) -> int:
	var out := 0
	for i in g.hand.size():
		if Data.RARITIES.find(Data.CARDS[g.hand[i]].rarity) < Data.RARITIES.find(Data.CARDS[g.hand[out]].rarity): out = i
	return out

static func want(g: Game, options: Array, smart: bool, skip: Array = []) -> int:
	var best := -2.0
	var out := 0
	for o in options.size():
		if skip.has(o): continue
		var s := g.rng.randf()
		if smart:
			s = -1.0
			for i in g.plots.size(): s = maxf(s, score(g, options[o], i, true))
		if s > best:
			best = s
			out = o
	return out

## 고를 일을 모두 처리한다
static func resolve(g: Game, smart: bool) -> void:
	while not g.queue.is_empty():
		var s: Dictionary = g.queue[0]
		match s.t:
			"pick": g.take_pick(want(g, s.options, smart, s.get("taken", [])))
			"unlock":
				var can := range(25).filter(func(i): return g.can_unlock(i))
				if can.is_empty(): g.skip()
				else: g.unlock(can[g.rng.randi() % can.size()])
			"event":
				var ch: Array = s.choices
				var ok := range(ch.size()).filter(func(i): return g.can_choose(ch[i]) and not (smart and ch[i].effects.any(func(e): return e.do in ["bounty", "life"])))
				if ok.is_empty(): ok = range(ch.size()).filter(func(i): return g.can_choose(ch[i]))
				g.choose_event(ok[0] if smart else ok[g.rng.randi() % ok.size()])
			"shop":
				# 한 장 살 때마다 비싸지므로 제일 좋은 것부터 산다
				for k in s.options.size():
					var i := want(g, s.options, smart, s.sold)
					if not g.buy(i): break
				g.skip()
			"council": g.take_decree(g.rng.randi() % 3)
			"diplomat": g.diplomacy(0, true)

static func manage(g: Game, smart: bool) -> void:
	while true:
		resolve(g, smart)
		if g.hand.size() <= (0 if smart else Data.HAND_LIMIT) and g.has_base(): return
		var m := best_move(g, smart)
		if not m.is_empty(): g.play(m[0], m[1])
		elif g.hand.size() > Data.HAND_LIMIT: g.discard(worst_card(g))
		else: return

## 정해 둔 빌드. "hunt:k1+iron:k2"처럼 방향과 핵심 스킬을 고른다. 핵심 대신 n을 쓰면 특수 점수가 드는 것을 뺀다
static func build(name: String) -> Array:
	var out := []
	for part in name.split("+"):
		if part == "" or part == "0": continue
		var way := part.get_slice(":", 0)
		var key := part.get_slice(":", 1)
		for id in Data.SKILLS:
			var s: Dictionary = Data.SKILLS[id]
			if out.has(id) or not (id == "root" or s.get("way", "") == way): continue
			if s.size == "key" and id != way + "_" + key or s.size == "high" and key == "n": continue
			out.append(id)
	return out
