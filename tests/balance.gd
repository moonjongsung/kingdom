extends SceneTree
## 자동 플레이로 규칙과 난이도를 확인한다. 왕과 봇별로 나눠서 동시에 돌리면 빠르다.
## godot --headless --path . --script res://tests/balance.gd -- <왕> <smart|random> <판 수> <제한 시간(초)>

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var k: String = a[0] if a.size() > 0 else "steel"
	var smart: bool = a.size() < 2 or a[1] == "smart"
	var runs := int(a[2]) if a.size() > 2 else 10
	var limit := float(a[3]) if a.size() > 3 else 50.0
	var clock := Time.get_ticks_msec()
	var done := 0
	var wins := 0
	var years := 0
	var losses := {}
	var longest := 0.0
	var total := 0.0
	var fights := 0
	for s in runs:
		if Time.get_ticks_msec() - clock > limit * 1000: break
		done += 1
		var g := Game.new()
		g.start(k, s * 77 + 5)
		while true:
			_manage(g, smart)
			if not g.ready_to_fight():
				printerr("FAIL: 전투를 시작할 수 없는 상태 ", g.hand)
				quit(1)
				return
			var b := g.make_battle()
			while not b.over:
				b.step(1.0 / 30.0)
				b.events.clear()
			fights += 1
			total += b.time
			longest = maxf(longest, b.time)
			g.finish_battle(b.won)
			if not b.won: losses[g.year] = losses.get(g.year, 0) + 1
			if g.is_over(): break
			if g.victory:
				wins += 1
				break
			if b.won: g.hand.append(_best(g, g.loot_options(), smart))
			for e in g.events:
				match e:
					"council": g.take_decree(g.decree_options()[0])
					"land": g.expand()
					"shop":
						for id in g.shop_options():
							if g.gold >= g.price(id):
								g.gold -= g.price(id)
								g.hand.append(id)
			g.next_year()
		years += g.year
	losses.sort()
	print("RESULT %s %s: %d판 완주 %d%%  평균 %.1f년  전투 평균 %.0f초 최대 %.0f초  패배한 해 %s" % [k, "smart" if smart else "random", done, wins * 100 / done, float(years) / done, total / fights, longest, losses])
	quit()

func _score(g: Game, id: String, i: int, smart: bool) -> float:
	if not g.can_play(id, i): return -1.0
	if not smart: return g.rng.randf()
	var c: Dictionary = Data.CARDS[id]
	var p = g.plots[i]
	if c.type == "base": return 100.0 if i == 0 else 10.0
	if c.get("effect", "") == "sacrifice": return 0.0
	if c.get("effect", "") == "meteor": return 3.0
	var near := 0.0
	for j in g.neighbor_indices(i):
		var t: String = Data.CARDS[g.plots[j].id].type
		if (c.type == "building" and t == "troop") or (c.type == "troop" and t == "building"): near += 1.5
	if p == null: return 4.0 + near + (2.0 if c.type == "troop" else 0.0)
	if p.id == id: return 9.0 + p.count * 0.1
	return 5.0 + p.lvl + p.count * 0.2

func _manage(g: Game, smart: bool) -> void:
	while true:
		if g.hand.size() <= (0 if smart else Data.HAND_LIMIT) and g.has_base(): return
		var best := -1.0
		var bh := -1
		var bi := -1
		for h in g.hand.size():
			for i in g.plots.size():
				var s := _score(g, g.hand[h], i, smart)
				if not g.has_base() and Data.CARDS[g.hand[h]].type == "base" and s >= 0: s += 1000
				if s > best:
					best = s
					bh = h
					bi = i
		if best > 0.0: g.play(bh, bi)
		elif g.hand.size() > Data.HAND_LIMIT: g.discard(0)
		else: return

func _best(g: Game, options: Array, smart: bool) -> String:
	if not smart: return options[0]
	var out: String = options[0]
	var best := -1.0
	for id in options:
		for i in g.plots.size():
			var s := _score(g, id, i, true)
			if s > best:
				best = s
				out = id
	return out
