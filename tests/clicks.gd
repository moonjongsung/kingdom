extends SceneTree
## 창 크기마다 실제 입력 경로(Input.parse_input_event)로 눌러 보고, 안 먹는 조작을 찾는다.
## godot --path . --position 6000,6000 --disable-vsync --script res://tests/clicks.gd

var m: Node
var fails := 0
var tests := 0

func _init() -> void:
	_run()

func _run() -> void:
	Progress.path = ""
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.sfx.muted = true
	await _wait(5)
	for size in [Vector2i(1280, 720), Vector2i(1920, 1009), Vector2i(1000, 700), Vector2i(700, 420)]:
		root.size = size
		await _wait(8)
		var tag := str(root.size)
		m.phase = "title"
		m.pick_king = 0
		await _wait(3)
		await _click(Vector2(620, 150))
		_check(m.pick_king == 1, tag + " 다음 왕")
		await _click(m.START.get_center())
		_check(m.phase == "manage" and m.game.king == "bone", tag + " 왕 고르기")
		# 카드를 칸의 여러 지점에 끌어다 놓기
		for off in [Vector2.ZERO, Vector2(-14, -4), Vector2(14, 5), Vector2(0, 11)]:
			for plot in [6, 8, 12, 18]:
				await _fresh()
				var n: int = m.game.hand.size()
				await _drag(_card(0), Game.plot_pos(plot) + off)
				_check(m.game.hand.size() == n - 1 and m.game.plots[plot] != null, "%s 끌어 놓기 칸%d 어긋남%s" % [tag, plot, off])
		# 잠긴 칸에는 놓이지 않고 카드는 남는다
		await _fresh()
		await _drag(_card(0), Game.plot_pos(0))
		_check(m.game.plots[0] == null and m.game.hand.size() == 4, tag + " 잠긴 칸")
		# 누르면서 손이 조금 흔들린 클릭
		for wobble in [0, 6, 12, 25]:
			await _fresh()
			await _drag(_card(1), _card(1) + Vector2(wobble, -wobble / 2.0))
			_check(m.selected == 1, "%s 흔들린 클릭 %dpx" % [tag, wobble])
		await _fresh()
		await _click(_card(1))
		await _click(m.TRASH.get_center())
		_check(m.game.hand.size() == 3, tag + " 버리기")
		await _drag(_card(0), Game.plot_pos(6))
		m.banner_t = 0
		await _click(m.FIGHT.get_center())
		_check(m.phase == "battle", tag + " 전투 시작")
		await _click(Vector2(584, 37))
		_check(m.speed == 2, tag + " 배속")
	# 전리품: 한 장일 때와 두 장 받을 때 카드마다 눌러 본다
	for count in [1, 2]:
		for pick in 3:
			await _fresh()
			m.game.queue.assign([{"t": "pick", "options": ["swordsman", "farm", "archer"], "count": count, "title": "전리품"}])
			await _wait(3)
			var before: int = m.game.hand.size()
			await _click(_option(pick))
			_check(m.game.hand.size() == before + 1, "전리품 %d번 (%d장)" % [pick + 1, count])
			if count == 2:
				await _click(_option(pick))
				_check(m.game.hand.size() == before + 1 and m.toast_t > 0, "이미 받은 카드 안내 %d번" % (pick + 1))
				await _click(_option((pick + 1) % 3))
			_check(m.game.queue.is_empty(), "전리품 끝 %d번 (%d장)" % [pick + 1, count])
	# 모든 이벤트의 모든 선택지
	for id in Data.EVENTS:
		var all: Array = Data.EVENTS[id].choices + (Data.RISKS if id == "star" else [])
		for i in all.size():
			await _fresh()
			m.game.gold = 200
			m.game.queue.assign([{"t": "event", "id": id, "choices": [all[i], all[0], all[1]]}])
			await _wait(2)
			await _click(Vector2(320, 164))
			_check(m.game.queue.is_empty() or m.game.queue[0].t != "event", "이벤트 %s 선택 %d" % [id, i + 1])
	# ESC 메뉴와 능력치 창
	await _fresh()
	await _key(KEY_ESCAPE)
	_check(m.menu, "ESC로 메뉴 열기")
	await _key(KEY_ESCAPE)
	_check(not m.menu, "ESC로 메뉴 닫기")
	await _drag(_card(0), Game.plot_pos(6))
	await _click(Vector2(620, 300))
	_send(InputEventMouseMotion.new(), Game.plot_pos(6) + Vector2(0, -24))
	await _wait(3)
	_check(m.tip.get("card", [""])[0] == "castle_steel", "성 지붕에 마우스를 올리면 능력치 창")
	await _key(KEY_ESCAPE)
	await _click(m.menu_rect(1).get_center())
	_check(not m.menu and m.phase == "manage" and not m.game.has_base(), "메뉴에서 다시 하기")
	await _key(KEY_ESCAPE)
	await _click(m.menu_rect(2).get_center())
	_check(not m.menu and m.phase == "title", "메뉴에서 왕 고르기")
	await _key(KEY_ESCAPE)
	await _click(m.START.get_center())
	_check(m.phase == "title", "메뉴가 열려 있으면 뒤 버튼은 눌리지 않음")
	await _key(KEY_ESCAPE)
	# 전투 중에는 멈춰야 한다
	await _fresh()
	await _drag(_card(0), Game.plot_pos(6))
	await _drag(_card(0), Game.plot_pos(7))
	await _click(m.FIGHT.get_center())
	await create_timer(1.0).timeout
	await _key(KEY_ESCAPE)
	var stopped: float = m.battle.time
	await create_timer(0.4).timeout
	_check(m.menu and stopped > 0 and m.battle.time == stopped, "메뉴를 열면 전투가 멈춤")
	m.menu = false
	# 스킬트리와 고난 단계
	m.phase = "title"
	Progress.gift = 0
	Progress.earned = 2
	await _wait(3)
	await _click(m.TREE.get_center())
	_check(m.phase == "tree", "스킬트리 열기")
	await _click(m.skill_rect("war_s2").get_center())
	_check(Progress.owned.is_empty(), "이어지지 않은 스킬은 못 배움")
	await _click(m.skill_rect("root").get_center())
	await _click(m.skill_rect("war_s1").get_center())
	_check(Progress.owned == ["root", "war_s1"] and Progress.points() == 0, "스킬 배우기")
	await _click(m.skill_rect("root").get_center())
	_check(Progress.owned.size() == 2, "뿌리는 이어진 스킬이 있으면 되돌릴 수 없음")
	await _click(m.skill_rect("war_s1").get_center())
	_check(Progress.owned == ["root"] and Progress.points() == 1, "하나만 되돌리기")
	await _click(m.TREE_RESET.get_center())
	_check(Progress.owned.is_empty() and Progress.points() == 2, "모두 되돌리기")
	await _click(Vector2(576, 15))
	_check(m.phase == "title", "스킬트리 닫기")
	Progress.top_trial = 2
	await _wait(3)
	await _click(Vector2(605, 284))
	_check(Progress.trial == 1 and m.phase == "title", "고난 단계 올리기")
	await _click(m.START.get_center())
	_check(m.game.trial == 1, "고른 단계로 시작")
	m.game.kings_beaten = 2
	await _key(KEY_ESCAPE)
	await _click(m.menu_rect(2).get_center())
	_check(Progress.points() == 3, "중간에 그만둬도 점수가 남음")
	Progress.trial = 0
	Progress.earned = 0
	# 상점 새로고침
	await _fresh()
	m.game.gold = 40
	m.game.queue.assign([{"t": "shop", "options": ["tax", "farm", "archer"], "sold": [], "from": [["steel"], "common", 0.0, []]}])
	await _wait(3)
	await _click(m.REROLL.get_center())
	_check(m.game.gold == 10 and m.game.queue[0].rerolls == 1, "새로고침 버튼")
	await _click(m.REROLL.get_center())
	_check(m.game.gold == 10 and m.toast_t > 0, "골드가 모자란 새로고침 안내")
	# 땅 열기
	await _fresh()
	m.game.queue.assign([{"t": "unlock", "n": 2}])
	await _wait(2)
	await _click(Game.plot_pos(0))
	_check(not m.game.open[0], "맞닿지 않은 구석 칸은 열리지 않아야 함")
	await _click(Game.plot_pos(2))
	await _click(Game.plot_pos(1))
	_check(m.game.open[1] and m.game.open[2] and m.game.queue.is_empty(), "땅 열기")
	print("CLICKS 검사 %d개, 실패 %d개" % [tests, fails])
	quit(1 if fails > 0 else 0)

func _check(ok: bool, what: String) -> void:
	tests += 1
	if not ok:
		fails += 1
		print("안 됨: ", what)

func _fresh() -> void:
	m.new_run("steel", 3)
	await _wait(2)

func _option(i: int) -> Vector2:
	return Vector2(m.card_row_x(3, i) + 36, 160)

func _card(i: int) -> Vector2:
	return Vector2(m.hand_x(i) + 35, 310)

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

func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(2)

func _click(at: Vector2) -> void:
	await _drag(at, at)

func _drag(from: Vector2, to: Vector2) -> void:
	_button(from, true)
	await _wait(2)
	_send(InputEventMouseMotion.new(), to)
	await _wait(2)
	_button(to, false)
	await _wait(2)
