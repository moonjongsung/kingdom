extends SceneTree
## 창 크기마다 실제 입력 경로(Input.parse_input_event)로 눌러 보고, 안 먹는 조작을 찾는다.
## godot --path . --position 6000,6000 --script res://tests/clicks.gd

var m: Node
var fails := 0

func _init() -> void:
	_run()

func _run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await _wait(5)
	for size in [Vector2i(1280, 720), Vector2i(1920, 1009), Vector2i(1000, 700), Vector2i(700, 420)]:
		root.size = size
		await _wait(8)
		var tag := str(root.size)
		m.phase = "title"
		await _wait(3)
		await _click(Vector2(94, 200))
		_check(m.phase == "manage", tag + " 왕 고르기")
		if m.phase != "manage": m.new_run("steel", 3)
		# 카드 가운데를 잡아 칸의 여러 지점에 끌어다 놓기
		for off in [Vector2.ZERO, Vector2(-20, -24), Vector2(20, 24), Vector2(-24, -30)]:
			for plot in [0, 2, 10, 12]:
				m.new_run("steel", 3)
				await _wait(2)
				var n: int = m.game.hand.size()
				await _drag(_card(0), m.game.plot_pos(plot) + off)
				_check(m.game.hand.size() == n - 1, "%s 끌어 놓기 칸%d 어긋남%s" % [tag, plot, off])
		# 누르면서 손이 조금 흔들린 클릭
		for wobble in [0, 6, 12, 25]:
			m.new_run("steel", 3)
			await _wait(2)
			await _drag(_card(1), _card(1) + Vector2(wobble, -wobble / 2.0))
			_check(m.selected == 1, "%s 흔들린 클릭 %dpx" % [tag, wobble])
		# 버리기: 카드를 고른 뒤 버튼
		m.new_run("steel", 3)
		await _wait(2)
		await _click(_card(1))
		await _click(m.TRASH.get_center())
		_check(m.game.hand.size() == 3, tag + " 버리기")
		await _drag(_card(0), m.game.plot_pos(0))
		await _click(Vector2(530, 178))
		_check(m.phase == "battle", tag + " 전투 시작")
		await _click(Vector2(584, 35))
		_check(m.speed == 2, tag + " 배속")
	# 전리품: 칙령이 없을 때와 "약탈 허가"가 있을 때 카드마다 눌러 본다
	for plunder in [0, 1]:
		for pick in 3:
			m.new_run("steel", 3)
			if plunder > 0: m.game.decrees["plunder"] = 1
			m.result_won = true
			m.phase = "result"
			m.wait = 0.0
			m._after_result()
			await _wait(3)
			var before: int = m.game.hand.size()
			await _click(Vector2(230 + pick * 90, 160))
			print("전리품 %d번, 약탈 %d: 손패 +%d, 화면 %s, 남은 선택 %d" % [pick + 1, plunder, m.game.hand.size() - before, m.phase, m.picks])
			if plunder > 0:
				await _click(Vector2(230 + pick * 90, 160))
				print("  같은 카드를 또 누르면: 화면 %s, 안내 [%s]" % [m.phase, m.toast if m.toast_t > 0 else ""])
				await _click(Vector2(230 + (pick + 1) % 3 * 90, 160))
			_check(m.phase != "loot", "전리품 %d번 약탈 %d" % [pick + 1, plunder])
	print("CLICKS 실패 %d" % fails)
	quit(1 if fails > 0 else 0)

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("안 눌림: ", what)

func _card(i: int) -> Vector2:
	var n: int = m.game.hand.size()
	var gap := minf(76, 520.0 / n)
	return Vector2(276.0 - (gap * (n - 1) + 70) / 2 + i * gap + 35, 310)

func _wait(n: int) -> void:
	for i in n: await process_frame

func _send(e: InputEventMouse, at: Vector2) -> void:
	e.position = root.get_final_transform() * at
	e.global_position = e.position
	Input.parse_input_event(e)

func _button(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	_send(e, at)

func _click(at: Vector2) -> void:
	await _drag(at, at)

func _drag(from: Vector2, to: Vector2) -> void:
	_button(from, true)
	await _wait(2)
	_send(InputEventMouseMotion.new(), to)
	await _wait(2)
	_button(to, false)
	await _wait(2)
