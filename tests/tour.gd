extends SceneTree
## 진짜 화면을 띄우고 마우스 입력으로 한 판을 돌며 단계마다 화면을 저장한다.
## godot --path . --position 6000,6000 --disable-vsync --script res://tests/tour.gd -- <저장 폴더> <왕> <몇 년까지> [cheat]
## cheat를 붙이면 공격력을 크게 올려 승리 화면까지 확인한다.

var main: Node
var dir := ""
var shots := {}
var seen := {}

func _init() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	dir = a[0]
	var until := int(a[2])
	Progress.path = ""
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.sfx.muted = true
	await _frames(4)
	main.set_process_input(false)  # 진짜 마우스가 끼어들지 않게 막고 _input을 직접 부른다
	var want := Data.KINGS.keys().find(a[1])
	while main.pick_king != want: await _click(Vector2(620, 150))
	await create_timer(0.6).timeout
	await _shot("title_" + a[1])
	await _click(main.START.get_center())
	if main.phase != "manage": printerr("FAIL: 시작 버튼이 눌리지 않음")
	var steps := 0
	while main.phase != "end" and steps < 4000:
		steps += 1
		var s: Dictionary = main.step_now()
		if not s.is_empty():
			await _step(s)
			continue
		match main.phase:
			"manage":
				if main.game.year > until: break
				if main.banner_t > 1: await _shot("banner%d" % main.game.year)
				main.banner_t = 0
				if await _place(): continue
				if not main.game.ready_to_fight():
					await _click(_card_pos(0))
					await _click(main.TRASH.get_center())
					continue
				await _hover(Vector2(2, 200))
				await _shot("manage%d" % main.game.year)
				if main.game.year in [1, 8]:
					for q in 25:
						if main.game.plots[q] == null: continue
						await _hover(Game.plot_pos(q))
						await _shot("sheet%d_%s" % [main.game.year, Data.CARDS[main.game.plots[q].id].type])
					await _hover(Vector2(470, 125))
					await _shot("sheet%d_foe" % main.game.year)
					main.menu = true
					await _hover(Vector2(2, 200))
					await _shot("menu")
					main.menu = false
					await _hover(Vector2(2, 200))
				if a.size() > 3:
					for p in main.game.plots:
						if p != null: p.atk = 12.0
				await _click(main.FIGHT.get_center())
				if main.phase != "battle":
					printerr("FAIL: 전투 버튼이 눌리지 않음")
					break
				main.speed = 16
			"battle":
				steps -= 1
				await process_frame
				if main.phase == "battle" and main.battle.time > 3.5: await _shot("battle%d" % main.game.year)
			"result":
				while main.wait > 0: await process_frame
				await _shot("result_%s" % main.result_won)
				await _click(Vector2(320, 216))
	await _shot("end_" + a[1])
	print("TOUR %s: %d년, 상태 %s, 목숨 %d, 땅 %d칸, 단계 %d, 이벤트 %s" % [a[1], main.game.year, main.phase, main.game.lives, main.game.open.count(true), steps, seen.keys()])
	quit()

func _step(s: Dictionary) -> void:
	seen[s.t if s.t != "event" else s.id] = true
	var before: int = main.game.queue.size()
	var year: int = main.game.year
	var mark := str(s)
	match s.t:
		"unlock":
			var can := range(25).filter(func(i): return main.game.can_unlock(i))
			await _hover(Game.plot_pos(can[0]))
			await _shot("unlock")
			await _click(Game.plot_pos(can[can.size() / 2]))
		"pick", "shop":
			var n: int = s.options.size()
			var i: int = s.get("taken", []).size()
			await _hover(Vector2(main.card_row_x(n, i) + 35, 160))
			await _shot(s.t)
			if s.t == "shop":
				await _click(Vector2(main.card_row_x(n, 0) + 35, 160))
				await _click(Vector2(320, 342))
			else: await _click(Vector2(main.card_row_x(n, i) + 35, 160))
		"event":
			var ch: Array = Data.EVENTS[s.id].choices
			await _hover(Vector2(2, 200))
			await _shot("event_" + s.id)
			for i in ch.size():
				if main.game.can_choose(ch[i]):
					await _click(Vector2(320, 160 + i * 68))
					break
		"council":
			await _shot("council")
			await _click(main.decree_rect(1).get_center())
		"diplomat":
			await _shot("diplomat")
			await _click(Vector2(118 + 156 + 100, 290))
	if main.game.year == year and main.game.queue.size() == before and str(main.step_now()) == mark: printerr("FAIL: %s 화면이 넘어가지 않음" % s.t)

func _card_pos(i: int) -> Vector2:
	return Vector2(main.hand_x(i) + 10, 310)

func _place() -> bool:
	var g: Game = main.game
	var m := Bot.best_move(g, true)
	if m.is_empty(): return false
	var h: int = m[0]
	var i: int = m[1]
	var id: String = g.hand[h]
	var before := g.hand.size()
	# 끌어다 놓기와 두 번 누르기를 번갈아 확인한다
	if before % 2 == 0:
		await _mouse(_card_pos(h), true)
		await _hover(Game.plot_pos(i))
		await _shot("drag")
		await _mouse(Game.plot_pos(i), false)
	else:
		await _click(_card_pos(h))
		await _click(Game.plot_pos(i))
	if main.selected >= 0:
		printerr("FAIL: 카드가 놓이지 않음 %s 칸 %d 안내 %s" % [id, i, main.toast])
		main.selected = -1
		return false
	await _hover(Game.plot_pos(i))
	await _shot("plot_tip")
	return true

func _frames(n: int) -> void:
	for i in n: await process_frame

func _hover(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	main._input(e)
	await _frames(2)

func _mouse(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	main._input(e)
	await _frames(2)

func _click(at: Vector2) -> void:
	await _mouse(at, true)
	await _mouse(at, false)

func _shot(name: String) -> void:
	if shots.has(name): return
	shots[name] = true
	await _frames(1)
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	if im.get_width() < 1000: im.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	im.save_png(dir + "/" + name + ".png")
