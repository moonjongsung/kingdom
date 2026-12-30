extends SceneTree
## 자동 플레이로 규칙과 난이도를 확인한다. 왕별로 나눠 동시에 돌리면 빠르다.
## godot --headless --path . --script res://tests/balance.gd -- <왕> <smart|random> <판 수> <제한 시간(초)> [고난 단계] [스킬 점수]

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
	var worth := {}
	for s in int(a[2]):
		if Time.get_ticks_msec() - clock > limit * 1000: break
		done += 1
		var g := Game.new()
		g.start(k, s * 77 + 5, trial, skills)
		while true:
			Bot.manage(g, smart)
			if not g.ready_to_fight():
				printerr("FAIL: 전투를 시작할 수 없음 ", g.hand, g.queue)
				quit(1)
				return
			if g.year % 5 == 0: worth[g.year] = "%d:%d" % [g.my_worth(), g.enemy_worth()]
			var b := g.make_battle()
			while not b.over:
				b.step(1.0 / 30.0)
				b.events.clear()
			fights += 1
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
	print("GOLD %s %.0f" % [k, float(earned) / done])
	print("RESULT %s %s: %d판 완주 %d%% 평균 %.1f년 땅 %.1f칸 전투 %.0f초 패배 %s 전력(우리:적) %s" % [k, a[1], done, wins * 100 / done, float(years) / done, float(land) / done, total / fights, losses, worth])
	quit()
