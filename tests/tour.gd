extends SceneTree
## 진짜 화면을 띄우고 마우스 입력으로 한 판을 돌며 단계마다 화면을 저장한다.
## godot --path . --script res://tests/tour.gd -- <저장 폴더> <왕> <몇 년까지> [cheat]
## cheat를 붙이면 공격력을 크게 올려 승리 화면까지 확인한다.

var main: Node
var dir := ""
var shots := {}

func _init() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	dir = a[0]
	var until := int(a[2])
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.sfx.muted = true
	await _frames(4)
	main.set_process_input(false)  # 진짜 마우스가 끼어들지 않게 막고 _input을 직접 부른다
	await _shot("title")
	await _click(Vector2(24 + Data.KINGS.keys().find(a[1]) * 150 + 70, 200))
	assert(main.phase == "manage")
	await _shot("start")
	var steps := 0
	while main.phase != "end" and steps < 3000:
		steps += 1
		match main.phase:
			"manage":
				if main.game.year > until: break
				if main.game.hand.size() > (0 if main.game.year > 1 else 2) and await _place(): continue
				if not main.game.ready_to_fight():
					await _click(_card_pos(0))
					await _shot("select")
					await _click(main.TRASH.get_center())
					continue
				await _shot("manage%d" % main.game.year)
				if a.size() > 3: main.game.decrees["arms"] = 60
				await _click(Vector2(530, 178))
				if main.phase != "battle":
					printerr("FAIL: 전투 버튼이 눌리지 않음")
					break
				main.speed = 4
			"battle":
				await create_timer(0.1).timeout
				if main.phase == "battle" and main.battle.time > 2.5:
					for n in 2: await _shot("battle%d_%d" % [main.game.year, n])
			"result":
				while main.wait > 0: await process_frame
				await _shot("result_%s" % main.result_won)
				await _click(Vector2(320, 209))
			"loot", "shop":
				var n: int = main.options.size()
				await _hover(Vector2(320 - (n * 90 - 20) / 2 + 35, 160))
				await _shot(main.phase)
				if main.phase == "loot": await _click(Vector2(320 - (n * 90 - 20) / 2 + 35 + 90 * main.sold.size(), 160))
				else: await _click(Vector2(320, 338))
			"council":
				await _shot("council")
				await _click(Vector2(320, 160))
			"land":
				await _shot("land")
				await _click(Vector2(320, 172))
	await _shot("end_" + a[1])
	print("TOUR %s: %d년, 상태 %s, 목숨 %d, 단계 %d" % [a[1], main.game.year, main.phase, main.game.lives, steps])
	quit()

func _card_pos(i: int) -> Vector2:
	var n: int = main.game.hand.size()
	var gap := minf(76, 520.0 / n)
	return Vector2(276.0 - (gap * (n - 1) + 70) / 2 + i * gap + 10, 310)

func _place() -> bool:
	var g: Game = main.game
	for pass_no in 2:
		for h in g.hand.size():
			for i in g.plots.size():
				var stack: bool = g.plots[i] != null
				if (pass_no == 0) != stack and Data.CARDS[g.hand[h]].type != "base": continue
				if Data.CARDS[g.hand[h]].get("effect", "") == "sacrifice": continue
				if not g.can_play(g.hand[h], i): continue
				var before := g.hand.size()
				# 끌어다 놓기와 두 번 누르기를 번갈아 확인한다
				if before % 2 == 0:
					await _mouse(_card_pos(h), true)
					await _hover(g.plot_pos(i))
					await _shot("drag")
					await _mouse(g.plot_pos(i), false)
				else:
					await _click(_card_pos(h))
					await _click(g.plot_pos(i))
				if g.hand.size() != before - 1:
					printerr("FAIL: 카드가 놓이지 않음 ", g.hand[h], " 손패 ", before, " 순서 ", h, " 칸 ", i, " 선택 ", main.selected, " 안내 ", main.toast, " 마우스 ", main.mouse)
					return false
				await _hover(g.plot_pos(i))
				await _shot("plot_tip")
				return true
	return false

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
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	if im.get_width() < 1000: im.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	im.save_png(dir + "/" + name + ".png")
