extends SceneTree
## 자동 플레이로 규칙과 난이도를 확인한다. 왕별로 나눠 동시에 돌리면 빠르다.
## godot --headless --path . --script res://tests/balance.gd -- <왕> <smart|random> <판 수> <제한 시간(초)> [고난 단계] [스킬 점수] [시작 번호]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var k: String = a[0]
	var smart: bool = a[1] == "smart"
	var trial := int(a[4]) if a.size() > 4 else 0
	var skills: Array = []
	var left := int(a[5]) if a.size() > 5 else 0
	for id in Data.SKILLS:  # 점수만큼 앞에서부터 찍는다
		if Data.SKILLS[id].cost <= left:
			skills.append(id)
			left -= int(Data.SKILLS[id].cost)
	var from := int(a[6]) if a.size() > 6 else 0  # 시작 번호
	var limit := float(a[3])
	var clock := Time.get_ticks_msec()
	var done := 0
	var wins := 0
	var years := 0
	var fights := 0
	var total := 0.0
	var land := 0
	var earned := 0
	var losses := {}
	var duels := {-1: [0, 0], 0: [0, 0], 1: [0, 0]}  # 왕 상성별 [승리, 전투]
	var longest := 0.0
	var worth := {}
	var foes := {}    # 적 왕 -> [승리, 전투]
	var cards := {}   # "해:카드" -> [승리, 전투]
	var armors := []  # 15년부터 가장 단단한 우리 병사와 적의 방어력
	for s in int(a[2]):
		if Time.get_ticks_msec() - clock > limit * 1000: break
		done += 1
		var g := Game.new()
		g.start(k, (s + from) * 77 + 5, trial, skills)
		while true:
			Bot.manage(g, smart)
			if not g.ready_to_fight():
				printerr("FAIL: 전투를 시작할 수 없음 ", g.hand, g.queue)
				quit(1)
				return
			if g.year % 5 == 0: worth[g.year] = "%d:%d" % [g.my_worth(), g.enemy_worth()]
			var b := g.make_battle()
			if g.year >= 15:
				for side in 2: armors.append("%d%s" % [b.sides[side].map(func(u): return u.armor).max() if not b.sides[side].is_empty() else 0, ["a", "b"][side]])
			while not b.over:
				b.step(1.0 / 30.0)
				b.events.clear()
			fights += 1
			var d := Data.king_edge(k, g.enemy)
			duels[d][1] += 1
			if not foes.has(g.enemy): foes[g.enemy] = [0, 0]
			foes[g.enemy][1] += 1
			if b.won: foes[g.enemy][0] += 1
			if b.won: duels[d][0] += 1
			for p in g.plots:
				if p == null: continue
				var key := "%d:%s" % [g.year, p.id]
				if not cards.has(key): cards[key] = [0, 0]
				cards[key][1] += 1
				if b.won: cards[key][0] += 1
			longest = maxf(longest, b.time)
			total += b.time
			if not b.won: losses[g.year] = losses.get(g.year, 0) + 1
			var had := g.gold
			g.finish_battle(b)
			earned += g.gold - had
			if g.is_over() or g.victory: break
			Bot.resolve(g, smart)
			g.next_year()
		if g.victory: wins += 1
		years += g.year
		land += g.open.count(true)
	losses.sort()
	print("DUEL %s 불리 %s 보통 %s 유리 %s 가장 긴 전투 %.0f초 전투 %d번" % [k, duels[-1], duels[0], duels[1], longest, fights])
	for o in foes: print("FOE %s %s %d %d" % [k, o, foes[o][0], foes[o][1]])
	print("ARMOR %s %s" % [k, " ".join(armors)])
	for key in cards: print("CARD %s %d %d" % [key, cards[key][0], cards[key][1]])
	print("GOLD %s %.0f" % [k, float(earned) / done])
	print("RESULT %s %s: %d판 완주 %d%% 평균 %.1f년 땅 %.1f칸 전투 %.0f초 패배 %s 전력(우리:적) %s" % [k, a[1], done, wins * 100 / done, float(years) / done, float(land) / done, total / fights, losses, worth])
	quit()
