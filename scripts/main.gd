extends Node2D
## 화면과 조작. 규칙은 game.gd, 전투 계산은 battle.gd, 효과는 effects.gd, 이펙트는 fx.gd에 있다.

const INK := Color("120d1a")
const PANEL := Color("1e1830")
const PANEL2 := Color("4a3f68")
const PAPER := Color("f0e8d4")
const GOLD := Color("ffd75e")
const MUTED := Color("a79cc0")
const GOOD := Color("a4e07a")
const BAD := Color("ff8d7a")
const CARD := Vector2(72, 96)
const HAND_Y := 260.0
const STEP := 1.0 / 60.0
const TRASH := Rect2(548, 326, 84, 28)
const FIGHT := Rect2(446, 208, 186, 30)
const START := Rect2(484, 304, 132, 34)
const TREE_BACK := Rect2(520, 4, 112, 22)
const TREE_RESET := Rect2(520, 30, 112, 22)
const REROLL := Rect2(500, 330, 124, 24)
const TREE := Rect2(8, 4, 112, 22)
const TREE_END := Rect2(265, 310, 110, 28)
const BIG := Vector2(132, 180)  # 왕 카드

var game: Game
var battle: Battle
var fx := Fx.new()
var sfx := Sfx.new()
var font: Font
var menu := false       # ESC 메뉴가 열려 있으면 게임이 멈춘다
var phase := "title"   # title, manage, battle, result, after, end
var clock := 0.0
var speed := 1
var accum := 0.0
var wait := 0.0
var result_won := false
var pick_king := 0
var slide := 0.0
var selected := -1
var dragging := false
var press_at := Vector2.ZERO
var mouse := Vector2.ZERO
var hits: Array[Dictionary] = []
var tip: Dictionary = {}
var toast := ""
var toast_t := 0.0
var banner: Array = []
var banner_t := 0.0
var prev_worth := 0
var worth := 0
var earned := [0, 0]         # 이번 판에서 받은 스킬 점수
var opened := false     # 새 고난 단계가 열렸는지

func _ready() -> void:
	Progress.restore()
	add_child(sfx)
	var f := SystemFont.new()
	# 윈도우의 굴림은 12픽셀용 도트 글꼴을 품고 있어서 도트 화면과 잘 맞는다
	f.font_names = PackedStringArray(["Gulim", "GulimChe", "Dotum", "Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR"])
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NORMAL
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.disable_embedded_bitmaps = false
	font = f

func new_run(k: String, seed_value: int = -1) -> void:
	game = Game.new()
	game.start(k, seed_value, Progress.trial, Progress.owned)
	earned = [0, 0]
	opened = false
	fx.clear()
	battle = null
	speed = 1
	prev_worth = 0
	_enter_manage()

func _enter_manage() -> void:
	phase = "manage"
	selected = -1
	battle = null
	prev_worth = game.last_worth
	worth = game.enemy_worth()
	_show_changes()
	if game.message != "": _say(game.message)
	banner = []
	var y := game.year
	if y in Data.BOSS_YEARS: banner = ["왕이 직접 쳐들어옵니다", Data.KINGS[game.enemy].name]
	elif y == 5 and game.trial < 4: banner = ["적이 왕의 힘을 두릅니다", "이제 적 병사들이 자기 왕의 특성을 씁니다"]
	elif Battle.enemy_level(y, game.trial) > Battle.enemy_level(maxi(1, y - 1), game.trial): banner = ["적이 진화했습니다", "이제 Lv.%d 병사가 몰려옵니다" % Battle.enemy_level(y, game.trial)]
	elif y == 9: banner = ["적의 정예가 나타났습니다", "세 번째 병종이 함께 옵니다"]
	elif y == 10: banner = ["적들이 동맹을 맺었습니다", "이제 두 왕국이 함께 쳐들어옵니다"]
	banner_t = 3.2 if not banner.is_empty() else 0.0
	if banner_t > 0: sfx.play("horn")
	_advance()

func _show_changes() -> void:
	for i in game.changed:
		fx.number(Game.plot_pos(i), "UP", GOOD)
		fx.burst(Game.plot_pos(i), 6, Fx.LEAF, 25, 0.6, 2, -40, 15)
	if not game.changed.is_empty(): sfx.play("level")
	game.changed.clear()

func start_battle() -> void:
	if phase != "manage" or not game.ready_to_fight(): return
	selected = -1
	fx.clear()
	battle = game.make_battle()
	phase = "battle"
	accum = 0.0
	wait = 0.6
	banner_t = 0
	sfx.play("horn")

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	clock += delta
	toast_t = maxf(0, toast_t - delta)
	banner_t = maxf(0, banner_t - delta)
	slide = move_toward(slide, 0, delta * maxf(300, absf(slide) * 9))
	if menu:
		queue_redraw()
		return
	if phase == "battle":
		if wait > 0: wait -= delta
		else:
			accum += delta * speed
			while accum >= STEP and not battle.over:
				accum -= STEP
				if fx.hitstop > 0:
					fx.tick(STEP)
					continue
				battle.step(STEP)
				for e in battle.events: sfx.play(fx.on_event(e))
				battle.events.clear()
				fx.tick(STEP)
			if battle.over: _end_battle()
	else:
		fx.tick(delta)
		if phase == "result": wait -= delta
	queue_redraw()

func _end_battle() -> void:
	result_won = battle.won
	game.finish_battle(battle)
	phase = "result"
	wait = 0.8
	sfx.play("win" if result_won else "lose")

func _after_result() -> void:
	if wait > 0: return
	if game.victory or game.is_over():
		_bank()
		phase = "end"
		return
	battle = null
	fx.clear()
	phase = "after"
	_advance()

## 지금까지 번 스킬 점수를 한 번만 저장한다. 판을 중간에 그만둬도 잃지 않는다.
func _bank() -> void:
	if game == null or game.banked: return
	game.banked = true
	earned = Progress.reward(game)
	opened = Progress.finish(game)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: _bank()

## 고를 일이 끝났으면 다음으로 넘어간다
func _advance() -> void:
	while not game.queue.is_empty() and game.queue[0].t == "unlock" and game.locked_left() == 0:
		game.queue.pop_front()
		game.gold += 10
		_say("더 열 땅이 없어 10골드를 받았어요")
	if phase == "after" and game.queue.is_empty():
		game.next_year()
		_enter_manage()

func step_now() -> Dictionary:
	return game.queue[0] if phase in ["manage", "after"] and not game.queue.is_empty() else {}

func _say(text: String) -> void:
	toast = text
	toast_t = 2.2

# ---------------------------------------------------------------- 입력

func _input(e: InputEvent) -> void:
	if e is InputEventMouse: mouse = e.position
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			press_at = mouse
			_press()
		else: _release()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		selected = -1
		dragging = false
	elif e is InputEventMouseButton and e.pressed and phase == "title" and not menu:
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: turn(1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP: turn(-1)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				if selected >= 0: selected = -1
				elif phase == "tree" and not menu: phase = "title"
				else: menu = not menu
			KEY_LEFT: if phase == "title" and not menu: turn(-1)
			KEY_RIGHT: if phase == "title" and not menu: turn(1)
			KEY_M:
				sfx.muted = not sfx.muted
				_say("소리 끔" if sfx.muted else "소리 켬")
			KEY_F11:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
			KEY_SPACE, KEY_ENTER:
				if menu: menu = false
				elif phase == "title": new_run(Data.KINGS.keys()[pick_king])
				elif phase == "manage": start_battle()
				elif phase == "result": _after_result()

func _press() -> void:
	for i in range(hits.size() - 1, -1, -1):
		if hits[i].rect.has_point(mouse):
			sfx.play("click")
			hits[i].call.call()
			return
	if menu: return
	var s := step_now()
	if not s.is_empty():
		if s.t == "unlock": unlock_at(Game.plot_at(mouse))
		return
	if phase != "manage": return
	var plot := Game.plot_at(mouse)
	if selected >= 0 and plot >= 0: play_selected(plot)
	elif selected >= 0: selected = -1

func _release() -> void:
	if dragging and selected >= 0 and mouse.distance_to(press_at) > 8:
		var plot := drop_plot(mouse)
		if TRASH.has_point(mouse): discard_selected()
		elif plot >= 0: play_selected(plot)
		# 다른 곳에서 놓으면 고른 상태로 둔다. 손이 흔들려도 취소되지 않는다
	dragging = false

## 칸을 조금 벗어나 놓아도 가장 가까운 열린 칸으로 붙인다
func drop_plot(p: Vector2) -> int:
	var hit := Game.plot_at(p)
	if hit >= 0 and game.open[hit]: return hit
	var best := hit
	var best_d := 26.0
	for i in game.plots.size():
		var d := ((p - Game.plot_pos(i)) * Vector2(0.6, 1.2)).length()
		if game.open[i] and d < best_d:
			best_d = d
			best = i
	return best

func turn(by: int) -> void:
	pick_king = posmod(pick_king + by, Data.KINGS.size())
	slide += by * 124.0
	sfx.play("place")

func unlock_at(plot: int) -> void:
	if plot < 0: return
	if not game.can_unlock(plot):
		_say("우리 땅과 맞닿은 잠긴 칸을 고르세요")
		return
	game.unlock(plot)
	var at := Game.plot_pos(plot)
	fx.explode(at, 22)
	fx.burst(at, 18, Fx.LEAF, 60, 0.7, 3, 80, 40)
	sfx.play("boom")
	_advance()

func select_card(i: int) -> void:
	selected = i
	dragging = true

func play_selected(plot: int) -> void:
	var id := game.hand[selected]
	if not game.can_play(id, plot):
		_say(_why_not(id, plot))
		return
	var had = game.plots[plot]
	game.play(selected, plot)
	selected = -1
	dragging = false
	worth = game.enemy_worth()
	var at := Game.plot_pos(plot)
	var c: Dictionary = Data.CARDS[id]
	if c.type in ["enchant", "tome"] or had != null:
		sfx.play("level")
		fx.burst(at, 24, Fx.GOLD, 80, 0.7, 3, 60, 40)
		fx.mark("ring", at, 0.35, 28).color = GOLD
		if had != null and not c.type in ["enchant", "tome"]:
			_say("%s 레벨 %d!" % [c.name, game.plots[plot].lvl])
			fx.mark("ring", at + Vector2(0, -14), 0.45, 38).color = PAPER
	else:
		sfx.play("place")
		fx.smoke(at + Vector2(0, 4), 14, 20, ["f4eedb", "c2b59c", "93806c"])
	_show_changes()
	_advance()

func _why_not(id: String, plot: int) -> String:
	if not game.open[plot]: return "잠긴 땅이에요. 개척 카드나 변방 이벤트로 열 수 있어요"
	var p = game.plots[plot]
	var type: String = Data.CARDS[id].type
	if type in ["enchant", "tome"]: return "이 칸에는 쓸 수 없어요"
	if p != null and p.id == id: return "이미 최고 레벨이에요"
	return "같은 카드만 겹쳐서 레벨을 올릴 수 있어요"

func discard_selected() -> void:
	if selected < 0: return
	if game.discard(selected): sfx.play("place")
	else: _say("성 카드는 버릴 수 없어요")
	selected = -1
	dragging = false

func choose(i: int) -> void:
	toast_t = 0
	var s := step_now()
	match s.t:
		"pick":
			if s.get("taken", []).has(i):
				_say("이미 받은 카드예요. 다른 카드를 고르세요")
				return
			game.take_pick(i)
			if not game.queue.is_empty() and is_same(game.queue[0], s): _say("한 장 더 고르세요")
		"event":
			if not game.can_choose(s.choices[i]):
				_say("고를 수 없어요. 골드나 목숨이 모자라요")
				return
			game.choose_event(i)
			if game.message != "": _say(game.message)
			_show_changes()
		"shop":
			if s.sold.has(i): return
			if not game.buy(i): _say("골드가 모자라요")
		"council":
			game.take_decree(i)
			sfx.play("level")
			_show_changes()
	_advance()

func reroll() -> void:
	if game.reroll():
		sfx.play("level")
		_say("카드를 새로 펼쳤어요")
	elif not game.queue[0].get("taken", []).is_empty(): _say("이미 카드를 받아서 새로고침할 수 없어요")
	else: _say("골드가 모자라요")

func leave() -> void:
	game.skip()
	_advance()

func diplomacy(i: int, peace: bool) -> void:
	game.diplomacy(i, peace)
	_advance()

# ---------------------------------------------------------------- 그리기 도우미

func text(s: String, at: Vector2, color: Color = PAPER, width: float = -1, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, (at + Vector2(0, 10)).floor(), s, align, width, 12, color)

func text_edge(s: String, at: Vector2, color: Color = PAPER, width: float = -1, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]: text(s, at + o, INK, width, align)
	text(s, at, color, width, align)

func text_w(s: String) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x

## 12픽셀 글자를 정수배로 키워 도트 느낌을 유지한다
func text_big(s: String, center: Vector2, scale_by: int, color: Color) -> void:
	draw_set_transform((center - Vector2(text_w(s) * scale_by / 2.0, 6 * scale_by)).floor(), 0, Vector2(scale_by, scale_by))
	text_edge(s, Vector2.ZERO, color)
	draw_set_transform(Vector2.ZERO)

## 한글은 기본 줄바꿈이 낱말 가운데를 자르므로 띄어쓰기에서만 줄을 바꾼다
func wrap_text(s: String, width: float) -> String:
	var out := ""
	var row := ""
	for word in s.split(" "):
		var next := word if row == "" else row + " " + word
		if row != "" and text_w(next) > width:
			out += row + "\n"
			row = word
		else: row = next
	return out + row

func para(s: String, at: Vector2, width: float, color: Color = PAPER, align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var y := at.y
	for row in wrap_text(s, width).split("\n"):
		text(row, Vector2(at.x, y), color, width, align)
		y += 15
	return y

func panel(r: Rect2, fill: Color = PANEL, edge: Color = PANEL2) -> void:
	draw_rect(Rect2(r.position + Vector2(1, 0), r.size - Vector2(2, 0)), INK)
	draw_rect(Rect2(r.position + Vector2(0, 1), r.size - Vector2(0, 2)), INK)
	draw_rect(r.grow(-1), edge)
	draw_rect(r.grow(-2), fill)

func button(r: Rect2, label: String, cb: Callable, enabled: bool = true, color: Color = Color("7a3040")) -> void:
	var over := enabled and r.has_point(mouse)
	var base := color if enabled else Color("35304a")
	panel(r, base.lightened(0.12) if over else base, GOLD if over else base.lightened(0.3))
	draw_rect(Rect2(r.position.x + 2, r.end.y - 4, r.size.x - 4, 2), base.darkened(0.35))
	text(label, Vector2(r.position.x, r.position.y + r.size.y / 2 - 7), PAPER if enabled else Color("8a8299"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if enabled: hits.append({"rect": r, "call": cb})

func sprite(id: String, feet: Vector2, variant: String = "ally", tint: Color = Color.WHITE, lvl: int = 1, flip: bool = false) -> void:
	var t := Art.tex(id, variant, lvl)
	var s := t.get_size()
	draw_texture_rect(t, Rect2(floorf(feet.x - s.x / 2.0), floorf(feet.y - s.y + 1), -s.x if flip else s.x, s.y), false, tint)

func icon(id: String, center: Vector2, scale_by: int = 1) -> void:
	var t := Art.tex(id)
	var s := t.get_size() * scale_by
	draw_texture_rect(t, Rect2((center - s / 2).floor(), s), false)

func building(id: String, lvl: int, at: Vector2, tint: Color = Color.WHITE) -> void:
	draw_texture(Art.tex(id, "ally", lvl), (at - Vector2(Buildings.CX + 1, Buildings.CY + 1)).floor(), tint)

func pips(at: Vector2, n: int, color: Color) -> void:
	for l in n:
		draw_rect(Rect2(at.x + l * 6, at.y, 5, 5), INK)
		draw_rect(Rect2(at.x + 1 + l * 6, at.y + 1, 3, 3), color)

func diamond(c: Vector2, color: Color, grow: int = 0) -> void:
	for x in range(-28 - grow * 2, 28 + grow * 2):
		var h := int((28.0 + grow * 2 - absf(x + 0.5)) / 2.0)
		draw_rect(Rect2(c.x + x, c.y - h, 1, 2), color)
		draw_rect(Rect2(c.x + x, c.y + h - 2, 1, 2), color)

func draw_card(id: String, at: Vector2, glow: bool = false, dim: bool = false) -> void:
	at = at.floor()
	var c: Dictionary = Data.CARDS[id]
	var kc := Data.color_of(id)
	var rc: Color = Data.RARITY_COLORS[c.rarity]
	var rank := Data.RARITIES.find(c.rarity)
	draw_rect(Rect2(at + Vector2(3, 4), CARD), Color(0, 0, 0, 0.45))
	if glow: draw_rect(Rect2(at, CARD).grow(2), PAPER)
	draw_rect(Rect2(at, CARD), INK)
	draw_rect(Rect2(at, CARD).grow(-1), rc if rank > 0 else Color("6f6880"))
	draw_rect(Rect2(at, CARD).grow(-2), INK)
	draw_rect(Rect2(at, CARD).grow(-3), INK.lerp(kc, 0.1))
	# 그림: 왕의 색 하나로 어둡게 물든 배경
	var art := Rect2(at + Vector2(4, 4), Vector2(64, 56))
	for i in 7: draw_rect(Rect2(art.position.x, art.position.y + i * 8, art.size.x, 8), INK.lerp(kc, 0.1 + i * 0.045))
	Fx.disc(self, art.position + Vector2(32, 25), 23, 21, INK.lerp(kc, 0.34))
	Fx.disc(self, art.position + Vector2(32, 25), 17, 15, INK.lerp(kc, 0.44))
	Fx.disc(self, art.position + Vector2(32, 47), 27, 6, INK.lerp(kc, 0.15))
	var mid := art.get_center()
	match c.type:
		"troop":
			if c.stats.get("size", 5) >= 7: sprite(id, mid + Vector2(0, 21))
			else:
				sprite(id, mid + Vector2(-15, 15), "ally", Color(0.7, 0.7, 0.8))
				sprite(id, mid + Vector2(15, 15), "ally", Color(0.7, 0.7, 0.8))
				sprite(id, mid + Vector2(0, 21))
		"enchant", "tome": icon(id, mid - Vector2(0, 2), 2)
		_: draw_texture_rect_region(Art.tex(id), Rect2(art.position.x, art.position.y + 2, 64, 54), Rect2(1, 27, 64, 54))
	draw_rect(Rect2(art.position.x, art.end.y - 1, art.size.x, 1), rc.darkened(0.3))
	text(c.name, at + Vector2(0, 64), PAPER, CARD.x, HORIZONTAL_ALIGNMENT_CENTER)
	text(Data.TYPE_NAMES[c.type] if c.type != "troop" else Data.CLASSES[Data.class_of(id)], at + Vector2(7, 79), kc.lerp(PAPER, 0.25))
	for i in rank + 1:  # 등급 보석
		var g := at + Vector2(CARD.x - 10 - i * 7, 84)
		draw_rect(Rect2(g.x - 1, g.y - 3, 3, 7), rc.darkened(0.3))
		draw_rect(Rect2(g.x - 2, g.y - 2, 5, 5), rc)
		draw_rect(Rect2(g.x - 1, g.y - 1, 1, 1), Color.WHITE)
	if rank == 3 and not dim:
		var k := fposmod(clock * 50.0, 200.0)
		for y in range(0, int(CARD.y), 2):
			var x := k - y * 0.5
			if x > 2 and x < CARD.x - 8: draw_rect(Rect2(at.x + floorf(x), at.y + y, 6, 2), Color(1, 0.95, 0.7, 0.22))
	if dim: draw_rect(Rect2(at, CARD), Color(0.05, 0.03, 0.08, 0.7))

## 마우스가 가리키는 칸. 땅 위로 솟은 건물과 서 있는 병사도 맞는 칸으로 친다.
func hover_plot(p: Vector2) -> int:
	for i in range(24, -1, -1):
		var q = game.plots[i]
		if q == null: continue
		var c := Game.plot_pos(i)
		if Data.CARDS[q.id].type == "troop":
			if battle == null and Rect2(c.x - 18, c.y - 16, 36, 24).has_point(p): return i
			continue
		var im := building_image(q.id, q.lvl)
		var at := Vector2i(p - c + Vector2(Buildings.CX + 1, Buildings.CY + 1))
		if at.x >= 0 and at.y >= 0 and at.x < im.get_width() and at.y < im.get_height() and im.get_pixelv(at).a > 0: return i
	return Game.plot_at(p)

var images := {}
func building_image(id: String, lvl: int) -> Image:
	var key := id + str(lvl)
	if not images.has(key): images[key] = Art.tex(id, "ally", lvl).get_image()
	return images[key]

func card_lines(id: String, plot = null, foe: bool = false) -> Array:
	var lvl: int = plot.lvl if plot != null else 1
	var out := []
	var cls := Data.class_of(id)
	if cls != "": out.append(["%s에 강하고 %s에 약함" % [Data.CLASSES[Data.BEATS[cls]], Data.CLASSES[Data.BEATS.find_key(cls)]], Color("a9c7ff")])
	var st: Dictionary = Data.CARDS[id].get("stats", {})
	if st.has("hunt"): out.append([Data.HUNTS[st.hunt], GOLD])
	if st.get("guard", false): out.append(["뒤를 노리는 적을 붙잡음", GOLD])
	if st.has("giant"): out.append(["거대한 적에게 최대 체력 %d%% 추가 피해" % roundi(Data.stat(id, "giant", lvl) * 100), GOLD])
	if Data.stat(id, "pen", lvl) > 0: out.append(["적 방어력 %d%% 무시" % roundi(Data.stat(id, "pen", lvl) * 100), Color("a9c7ff")])
	if Data.is_fighter(id) and Data.KINGS.has(Data.CARDS[id].king):
		var k: String = Data.CARDS[id].king
		out.append(["테마 강함: " + _names(Data.KINGS[k].beats.keys()), GOOD])
		out.append(["테마 약함: " + _names(Data.beaten_by(k)), BAD])
	for d in Effects.describe_all(Data.CARDS[id].effects, lvl): out.append([d, PAPER])
	if plot != null:
		for d in Effects.describe_all(plot.fx): out.append([d, BAD if foe else GOOD])
		if lvl < Data.MAX_LEVEL and not foe: out.append(["같은 카드를 겹치면 레벨 업", MUTED])
	return out

## 능력치 창: 초상화/인구, 체력/방어력, 공격력/공격속도, 이동속도/치명타
func draw_tip() -> void:
	if tip.is_empty(): return
	var w := 200.0
	var card: Array = tip.get("card", [])
	var plot = card[1] if card.size() > 1 else null
	var lines: Array = card_lines(card[0], plot, tip.get("foe", false)) + tip.get("extra", []) if not card.is_empty() else tip.lines
	var fighter := not card.is_empty() and Data.is_fighter(card[0])
	var head := 0.0 if card.is_empty() else (58.0 + (54.0 if fighter else 0.0))
	var h := 9.0 + head
	for l in lines: h += wrap_text(l[0], w - 16).split("\n").size() * 15 + 1
	var at: Vector2 = tip.at
	at.x = clampf(at.x, 4, 636 - w)
	at.y = clampf(at.y if not tip.get("above", false) else at.y - h, 26, maxf(26, 356 - h))
	at = at.floor()
	panel(Rect2(at, Vector2(w, h)), Color("171124"), Color("6a5c90"))
	if not card.is_empty(): _draw_sheet(card[0], plot, at, w, tip.get("foe", false))
	var y := at.y + 6 + head
	for l in lines: y = para(l[0], Vector2(at.x + 8, y), w - 16, l[1]) + 1

func _draw_sheet(id: String, plot, at: Vector2, w: float, foe: bool) -> void:
	var c: Dictionary = Data.CARDS[id]
	var lvl: int = plot.lvl if plot != null else 1
	var kc := Data.color_of(id)
	var rc: Color = Data.RARITY_COLORS[c.rarity]
	var face := Rect2(at + Vector2(7, 7), Vector2(50, 50))
	draw_rect(face.grow(1), rc)
	draw_rect(face, INK.lerp(kc, 0.22))
	Fx.disc(self, face.get_center(), 21, 20, INK.lerp(kc, 0.4))
	if Art.is_unit(id):
		var t := Art.tex(id, "enemy" if foe else "ally", lvl)
		var k := 2 if t.get_height() <= 20 and t.get_width() <= 21 else 1
		var s := t.get_size() * k
		draw_texture_rect(t, Rect2((face.get_center() - s / 2).floor(), s), false)
	elif c.type in ["enchant", "tome"]: icon(id, face.get_center(), 2)
	else: draw_texture_rect_region(Art.tex(id, "ally", lvl), face, Rect2(8, 32 if lvl < 3 else 24, 50, 50))
	var x := at.x + 65
	text(c.name, Vector2(x, at.y + 7), GOLD)
	if plot != null: text("Lv.%d" % lvl, Vector2(at.x, at.y + 7), GOLD, w - 9, HORIZONTAL_ALIGNMENT_RIGHT)
	text("%s %s%s" % [Data.RARITY_NAMES[c.rarity], Data.TYPE_NAMES[c.type], " · " + Data.CLASSES[Data.class_of(id)] if c.type == "troop" else ""], Vector2(x, at.y + 23), rc)
	if not Data.is_fighter(id):
		text(Data.king_name(c.king), Vector2(x, at.y + 41), kc.lerp(PAPER, 0.3))
		return
	var s := Data.sheet(id, lvl, plot, game.global_fx.filter(func(e): return e.when in ["battle_start", "hit"] and Effects.fits(e, id)).map(func(e): return {"do": e.do, "when": e.when, "value": e.get("value", 0)}) if plot != null and not foe else [])
	var count: String = str(game.troop_n(plot) if plot != null and not foe else s.count) if c.type == "troop" else "-"
	if c.type == "base" and plot != null and not foe:
		count = str(game.population())
		s.hp = "%d" % game.castle_health()
	text("인구", Vector2(x, at.y + 41), MUTED)
	text(count, Vector2(x + 32, at.y + 41), PAPER)
	draw_rect(Rect2(at.x + 7, at.y + 60, w - 14, 1), PANEL2)
	var cells := [["체력", s.hp], ["방어력", s.armor], ["공격력", s.atk], ["공격속도", s.rate], ["이동속도", s.speed], ["치명타", s.crit]]
	for i in 6:
		var cx := at.x + 8 + (i % 2) * 90
		var cy := at.y + 65 + (i / 2) * 16
		var cw := 80.0 if i % 2 == 0 else 94.0
		text(cells[i][0], Vector2(cx, cy), MUTED)
		text(cells[i][1], Vector2(cx, cy), PAPER, cw, HORIZONTAL_ALIGNMENT_RIGHT)

func menu_rect(i: int) -> Rect2:
	return Rect2(250, 118 + i * 34, 140, 28)

func _draw_menu() -> void:
	hits.clear()
	tip = {}
	draw_rect(Rect2(0, 0, 640, 360), Color(0.04, 0.02, 0.07, 0.8))
	var items := [["계속하기", func(): menu = false]]
	if not phase in ["title", "tree"]:
		items.append(["다시 하기", func():
			menu = false
			_bank()
			new_run(game.king)])
		items.append(["왕 고르기", func():
			menu = false
			_bank()
			battle = null
			phase = "title"])
	items.append(["소리 켜기" if sfx.muted else "소리 끄기", func(): sfx.muted = not sfx.muted])
	items.append(["게임 종료", func():
		_bank()
		get_tree().quit()])
	panel(Rect2(226, 72, 188, 60 + items.size() * 34), Color("171124"), Color("7a6a3c"))
	text_big("잠시 멈춤", Vector2(320, 97), 2, GOLD)
	for i in items.size(): button(menu_rect(i), items[i][0], items[i][1], true, Color("7a3040") if i == 0 else Color("2c2440"))

# ---------------------------------------------------------------- 화면

func _draw() -> void:
	if font == null: return
	hits.clear()
	tip = {}
	if phase in ["title", "tree"]:
		if phase == "tree": _draw_tree()
		else: _draw_title()
		if menu: _draw_menu()
		draw_tip()
		return
	var step := step_now()
	draw_set_transform(fx.offset())
	draw_texture(World.ground(game.king), Vector2.ZERO)
	_draw_tiles()
	fx.draw_ground(self)
	_draw_field()
	fx.draw(self, font)
	draw_set_transform(Vector2.ZERO)
	if battle != null: _draw_battle_hud()
	if fx.flash > 0: draw_rect(Rect2(0, 0, 640, 360), Color(1, 0.97, 0.85, fx.flash * 0.5))
	if phase == "manage":
		_draw_enemy_panel(step.is_empty())
		_draw_hand(step.is_empty())
	_draw_top()
	if phase == "result": _draw_result()
	elif phase == "end": _draw_end()
	elif not step.is_empty(): _draw_step(step)
	elif banner_t > 0: _draw_banner()
	if toast_t > 0:
		var tw := text_w(toast) + 20
		var ty := 236 if phase == "manage" and step.is_empty() else 27  # 고르는 화면에서는 카드 설명과 겹치지 않게 위로
		panel(Rect2(floorf(320 - tw / 2), ty, tw, 22))
		text(toast, Vector2(floorf(320 - tw / 2), ty + 5), GOLD, tw, HORIZONTAL_ALIGNMENT_CENTER)
	if menu: _draw_menu()
	draw_tip()

func _draw_title() -> void:
	var ids := Data.KINGS.keys()
	var k: Dictionary = Data.KINGS[ids[pick_king]]
	var col: Color = k.color
	for i in 24: draw_rect(Rect2(0, i * 15, 640, 15), INK.lerp(col, 0.02 + 0.16 * sin(PI * i / 23.0)))
	for i in 26:  # 떠다니는 불티
		var x := fposmod(i * 97.3 + sin(clock * 0.6 + i) * 14, 640)
		var y := fposmod(i * 53.7 - clock * (8 + i % 5 * 4), 360)
		draw_rect(Rect2(floorf(x), floorf(y), 1 + i % 2, 1 + i % 2), Color(col, 0.35))
	if not Data.errors.is_empty(): text_edge("카드 파일 오류: " + Data.errors[0], Vector2(130, 8), BAD)
	text_big("왕을 고르세요", Vector2(320, 24), 2, PAPER)
	for d in [2, -2, 1, -1, 0]:
		var i := posmod(pick_king + d, ids.size())
		var x: float = 320 + [0, 124, 230][absi(d)] * signf(d) + slide * (1.0 if absi(d) < 2 else 0.8)
		var y: float = [44, 58, 72][absi(d)]
		_draw_king_card(ids[i], Vector2(x - BIG.x / 2, y).floor(), absi(d))
		var r := Rect2(x - BIG.x / 2, y, BIG.x, BIG.y)
		if d == 0: hits.append({"rect": r, "call": new_run.bind(ids[i])})
		else: hits.append({"rect": r, "call": turn.bind(d)})
	button(Rect2(8, 130, 22, 44), "<", turn.bind(-1), true, Color("2c2440"))
	button(Rect2(610, 130, 22, 44), ">", turn.bind(1), true, Color("2c2440"))
	# 아래 정보
	panel(Rect2(24, 264, 592, 88), Color(INK.lerp(col, 0.07), 1), col.darkened(0.45))
	draw_rect(Rect2(24, 264, 3, 88), col)
	text(k.name, Vector2(38, 272), col.lightened(0.3))
	text(k.style, Vector2(46 + text_w(k.name), 272), MUTED)
	para(k.desc, Vector2(38, 290), 210)
	text("난이도", Vector2(38, 330), MUTED)
	for i in 3: icon("skull", Vector2(86 + i * 15, 337)) if i < k.level else draw_rect(Rect2(84 + i * 15, 336, 4, 3), PANEL2)
	text("대표 카드", Vector2(264, 272), MUTED)
	var x := 262.0
	for id in [k.base] + k.start:
		var r := Rect2(x, 290, 50, 54)
		var over := r.has_point(mouse)
		panel(r, INK.lerp(col, 0.22 if over else 0.12), Data.RARITY_COLORS[Data.CARDS[id].rarity] if over else PANEL2)
		match Data.CARDS[id].type:
			"troop": sprite(id, r.get_center() + Vector2(0, 11))
			"enchant", "tome": icon(id, r.get_center())
			_: draw_texture_rect_region(Art.tex(id), Rect2(x + 2, 292, 46, 50), Rect2(10, 30, 46, 50))
		if over: tip = {"at": Vector2(x - 70, 286), "above": true, "card": [id]}
		x += 54
	button(START, "이 왕으로 시작", new_run.bind(ids[pick_king]))
	text("ESC 메뉴", Vector2(560, 6), MUTED)
	text("%d / %d" % [pick_king + 1, ids.size()], Vector2(500, 6), MUTED)
	button(TREE, "스킬트리", func(): phase = "tree", true, Color("35583a"))
	text("강함: %s   약함: %s" % [_names(k.get("beats", {}).keys()), _names(Data.beaten_by(ids[pick_king]))], Vector2(0, 248), col.lerp(PAPER, 0.5), 640, HORIZONTAL_ALIGNMENT_CENTER)
	button(Rect2(484, 272, 22, 24), "<", Progress.set_trial.bind(Progress.trial - 1), Progress.trial > 0, Color("2c2440"))
	button(Rect2(594, 272, 22, 24), ">", Progress.set_trial.bind(Progress.trial + 1), Progress.trial < Progress.max_trial(), Color("2c2440"))
	text("고난 %d단계" % Progress.trial, Vector2(506, 278), BAD if Progress.trial > 0 else PAPER, 88, HORIZONTAL_ALIGNMENT_CENTER)
	if Rect2(484, 272, 132, 24).has_point(mouse):
		var rows := [["고난 %d단계" % Progress.trial, GOLD]]
		for i in range(mini(1, Progress.trial), Progress.trial + 1): rows.append([Data.TRIALS[i], PAPER])
		rows.append(["완주 보상: 점수 %d%s" % [Progress.REWARD[Progress.trial], ", 특수 점수 %d" % Progress.SPECIAL[Progress.trial] if Progress.SPECIAL[Progress.trial] > 0 else ""], GOLD])
		rows.append(["지금 가장 높은 단계를 깨면 다음 단계가 열려요" if Progress.max_trial() < Data.TRIALS.size() - 1 else "모든 단계가 열려 있어요", MUTED])
		tip = {"at": Vector2(420, 266), "above": true, "lines": rows}

func _names(list: Array) -> String:
	return ", ".join(list.map(func(k): return Data.KINGS[k].name))

const NODE := {"small": 14, "big": 22, "high": 26, "key": 30}

func skill_rect(id: String) -> Rect2:
	var at: Array = Data.SKILLS[id].at
	var n: int = NODE[Data.SKILLS[id].size]
	return Rect2(at[0] - n / 2, at[1] - n / 2, n, n)

func way_color(id: String) -> Color:
	return Data.WAYS[Data.SKILLS[id].way][1] if Data.SKILLS[id].has("way") else GOLD

## 배우지 않은 스킬은 배우고, 배운 스킬은 되돌린다
func _click_skill(id: String) -> void:
	if Progress.owned.has(id):
		if Progress.refund(id):
			sfx.play("click")
			_say("%s 되돌림" % Data.SKILLS[id].name)
		else: _say("뒤에 이어진 스킬을 먼저 되돌리세요")
	elif Progress.buy(id): sfx.play("level")
	else: _say(Progress.why_not(id))

static func comma(n: int) -> String:
	return "%d,%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)

func _draw_tree() -> void:
	for i in 24: draw_rect(Rect2(0, i * 15, 640, 15), Color("0d0b18").lerp(Color("1a1630"), i / 23.0))
	for i in 90:
		var s := Vector2(fposmod(i * 137.7, 640), fposmod(i * 61.3, 360)).floor()
		draw_rect(Rect2(s, Vector2(1, 1)), Color(PAPER, 0.18 + 0.2 * sin(clock * 1.5 + i)))
	var c := Vector2(320, 186)
	for w in Data.WAYS:  # 방향마다 색이 도는 바탕
		var mid := skill_rect(w + "_h").get_center()
		Fx.disc(self, mid.lerp(c, 0.12), 92, 44, Color(Data.WAYS[w][1], 0.07))
		Fx.disc(self, mid, 58, 28, Color(Data.WAYS[w][1], 0.07))
	for id in Data.SKILLS:
		for p in Data.SKILLS[id].get("links", []):
			var a := skill_rect(p).get_center()
			var b := skill_rect(id).get_center()
			var on: bool = Progress.owned.has(id) and Progress.owned.has(p)
			var open: bool = Progress.owned.has(id) or Progress.owned.has(p)
			var col := way_color(id)
			draw_line(a, b, INK, 5)
			draw_line(a, b, col if on else (col.darkened(0.5) if open else Color("3a3550")), 3 if on else 1)
	for id in Data.SKILLS:
		var s: Dictionary = Data.SKILLS[id]
		var r := skill_rect(id)
		var has: bool = Progress.owned.has(id)
		var can := Progress.can_buy(id)
		var hit := r.grow(2) if s.size == "small" else r
		var over := hit.has_point(mouse) and not menu
		var col := way_color(id)
		var edge := PAPER if over else (col if has else (col if can and int(clock * 2) % 2 == 0 else col.darkened(0.55)))
		var fill := col.darkened(0.55) if has else Color("171424")
		if s.size == "key":  # 핵심 스킬은 마름모 테두리를 겹친다
			for k in 2: _diamond(r.get_center(), 21 - k * 2, INK if k == 0 else edge)
		panel(r, fill, edge)
		if s.size == "high": draw_rect(r.grow(1), Color(edge, 0.6), false, 1)
		if s.has("icon"): icon(s.icon, r.get_center())
		else: draw_rect(Rect2(r.get_center() - Vector2(2, 2), Vector2(4, 4)), col if has else col.darkened(0.45))
		if not has and not can and s.has("icon"): draw_rect(r.grow(-2), Color(0.07, 0.06, 0.1, 0.55))
		hits.append({"rect": hit, "call": _click_skill.bind(id)})
		if over:
			var rows := [[s.name + {"small": "", "big": "", "high": "  (고급 스킬)", "key": "  (핵심 스킬)"}[s.size], col]]
			for e in s.effects: rows.append([Effects.describe(e).replace("모든 칸 ", "모든 병사 ").replace("전투 시작: ", "").replace(" (피해 2배)", ""), BAD if e.get("value", 0) < 0 else PAPER])
			rows.append(["점수 %d%s" % [int(s.cost), ", 특수 점수 %d" % int(s.special) if s.has("special") else ""], GOLD])
			if has: rows.append(["배웠어요. 다시 누르면 되돌려요" if Progress.can_refund(id) else "배웠어요. 뒤에 이어진 스킬을 먼저 되돌리세요", GOOD])
			elif not can: rows.append([Progress.why_not(id), BAD])
			tip = {"at": Vector2(r.end.x + 8 if r.position.x < 330 else r.position.x - 208, minf(r.position.y - 10, 220)), "lines": rows}
	for w in Data.WAYS:
		var k1 := skill_rect(w + "_k1").get_center()
		var at := k1.lerp(skill_rect(w + "_k2").get_center(), 0.5)
		var box := Rect2(at - Vector2(20, 9), Vector2(40, 18)).abs()
		text_edge(Data.WAYS[w][0], box.position + Vector2(0, 3), Data.WAYS[w][1], box.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		if box.has_point(mouse) and not menu:
			tip = {"at": Vector2(box.end.x + 8 if at.x < 330 else box.position.x - 208, minf(at.y - 10, 250)), "lines": [["%s 빌드" % Data.WAYS[w][0], Data.WAYS[w][1]], [Data.WAYS[w][2], PAPER]]}
	text_big("스킬트리", Vector2(320, 14), 2, PAPER)
	text_edge("점수 " + comma(Progress.points()), Vector2(8, 6), GOLD)
	text_edge("특수 점수 " + comma(Progress.special()), Vector2(8, 22), Color("c79bff"))
	text_edge("찍은 점수 %d/%d" % [Progress.spent(), Progress.BUILD_CAP], Vector2(8, 328), PAPER)
	text_edge("핵심 스킬 %d/%d" % [Progress.keys(), Progress.KEY_CAP], Vector2(8, 343), PAPER)
	text_edge("고난이 높을수록 점수를 더 받고", Vector2(432, 328), MUTED, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	text_edge("특수 점수는 고난 5부터 받아요", Vector2(432, 343), MUTED, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	button(TREE_BACK, "돌아가기", func(): phase = "title", true, Color("2c2440"))
	button(TREE_RESET, "모두 되돌리기", func():
		Progress.reset()
		_say("찍은 점수를 모두 돌려받았어요"), not Progress.owned.is_empty(), Color("2c2440"))
	if toast_t > 0:
		var tw := text_w(toast) + 20
		panel(Rect2(floorf(320 - tw / 2), 176, tw, 22))
		text(toast, Vector2(floorf(320 - tw / 2), 181), GOLD, tw, HORIZONTAL_ALIGNMENT_CENTER)

func _diamond(c: Vector2, n: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -n), c + Vector2(n, 0), c + Vector2(0, n), c + Vector2(-n, 0)]), color)

func _draw_king_card(id: String, at: Vector2, depth: int) -> void:
	var k: Dictionary = Data.KINGS[id]
	var col: Color = k.color
	draw_rect(Rect2(at + Vector2(5, 7), BIG), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(at, BIG), Color("08060c"))
	draw_rect(Rect2(at, BIG).grow(-1), col.darkened(0.15) if depth == 0 else col.darkened(0.5))
	draw_rect(Rect2(at, BIG).grow(-3), Color("0d0a14"))
	draw_rect(Rect2(at + Vector2(5, 5), Vector2(122, 138)), col.darkened(0.6))
	draw_texture(Portraits.tex(id), at + Vector2(6, 6))
	for c in [Vector2(3, 3), Vector2(BIG.x - 9, 3), Vector2(3, BIG.y - 9), Vector2(BIG.x - 9, BIG.y - 9)]:
		draw_rect(Rect2(at + c, Vector2(6, 6)), col.darkened(0.3))
		draw_rect(Rect2(at + c + Vector2(2, 2), Vector2(2, 2)), PAPER)
	text(k.name, at + Vector2(0, 148), PAPER, BIG.x, HORIZONTAL_ALIGNMENT_CENTER)
	text(k.title, at + Vector2(0, 162), col.lerp(MUTED, 0.4), BIG.x, HORIZONTAL_ALIGNMENT_CENTER)
	if depth > 0: draw_rect(Rect2(at, BIG), Color(0.03, 0.02, 0.05, 0.45 + 0.17 * (depth - 1)))

func _draw_tiles() -> void:
	var step := step_now()
	var hot := -1
	if phase == "manage" and step.is_empty(): hot = drop_plot(mouse) if dragging else (Game.plot_at(mouse) if selected >= 0 else hover_plot(mouse))
	elif phase == "battle": hot = hover_plot(mouse)
	elif step.get("t", "") == "unlock": hot = Game.plot_at(mouse)
	var blink := int(clock * 4) % 2 == 0
	for i in 25:
		var c := Game.plot_pos(i)
		var kind := ("open" if (i % 5 + i / 5) % 2 == 0 else "open2") if game.open[i] else "lock%d" % (i % 3)
		draw_texture(World.tile(game.king, kind), c - Vector2(29, 29))
	for i in 25:
		var c := Game.plot_pos(i)
		if step.get("t", "") == "unlock":
			if game.can_unlock(i): diamond(c, PAPER if hot == i else (GOLD if blink else GOLD.darkened(0.3)))
		elif phase == "manage" and selected >= 0 and selected < game.hand.size() and game.can_play(game.hand[selected], i):
			var up: bool = game.plots[i] != null
			diamond(c, PAPER if hot == i else ((GOLD if up else GOOD) if blink else (GOLD if up else GOOD).darkened(0.25)))
		elif hot == i and battle == null: diamond(c, PAPER if game.open[i] else MUTED)
	if hot < 0 or selected >= 0 or not step.is_empty(): return
	if battle != null and game.plots[hot] == null: return
	var c := Game.plot_pos(hot)
	if not game.open[hot]:
		icon("lock", c - Vector2(0, 4))
		tip = {"at": Vector2(330, 40), "lines": [["잠긴 땅", GOLD], ["개척 카드, 변방 이벤트, 칙령으로 드물게 열 수 있어요. 우리 땅과 맞닿은 칸부터 열립니다.", PAPER]]}
	elif game.plots[hot] != null:
		var p: Dictionary = game.plots[hot]
		tip = {"at": Vector2(330, 40), "card": [p.id, p]}
		if Data.CARDS[p.id].effects.any(func(e): return e.get("to", "") == "neighbors"):
			for j in game.neighbor_indices(hot): diamond(Game.plot_pos(j), GOOD)

## 건물과 병사를 앞뒤 순서대로 그린다
func _draw_field() -> void:
	var list := []
	for i in 25:
		if game.plots[i] != null: list.append([Game.plot_pos(i).y + 4, i])
	if battle != null:
		for u in battle.units:
			list.append([u.pos.y, u])
			Fx.disc(self, u.pos + Vector2(0, 1), 11 if u.boss else u.radius + 1, 4 if u.boss else 2, Color(0.05, 0.03, 0.08, 0.4))
	list.sort_custom(func(a, b): return a[0] < b[0])
	for it in list:
		if it[1] is int: _draw_plot(it[1])
		else: _draw_unit(it[1])
	if battle != null:
		for s in battle.shots: _draw_shot(s)
	for i in 25:
		var p = game.plots[i]
		if p == null: continue
		var c := Game.plot_pos(i)
		pips(c + Vector2(-3 * p.lvl, 9), p.lvl, GOLD)
		if battle == null and Data.is_fighter(p.id): _draw_edge(Data.theme_versus(Data.CARDS[p.id].king, game.enemy), c + Vector2(6 + 3 * p.lvl, 11))
		if Data.CARDS[p.id].type == "troop" and battle == null:
			text_edge(str(game.troop_n(p)), c + Vector2(10, -2), PAPER)

## 유리하면 초록 위 화살표, 불리하면 빨간 아래 화살표
func _draw_edge(mult: float, at: Vector2) -> void:
	if mult == 1.0: return
	var up := mult > 1.0
	at = at.floor()
	for pass_no in 2:
		for i in 4:
			var w := i * 2 + 1
			var y := at.y + (i if up else 3 - i) - 2
			if pass_no == 0: draw_rect(Rect2(at.x - i - 1, y - 1, w + 2, 3), INK)
			else: draw_rect(Rect2(at.x - i, y, w, 1), GOOD if up else BAD)

func _draw_plot(i: int) -> void:
	var p: Dictionary = game.plots[i]
	var c := Game.plot_pos(i)
	if Data.CARDS[p.id].type != "troop":
		building(p.id, p.lvl, c)
		return
	if battle != null:
		icon("flag", c - Vector2(0, 4))
		return
	var big: bool = Data.CARDS[p.id].stats.get("size", 5) >= 7
	var n := mini(3 if big else 7, game.troop_n(p))
	var spots := [[0, 5], [-12, 0], [12, 0], [0, -6], [-19, 5], [18, 5], [0, 11]]
	if big: spots = [[0, 5], [-13, -1], [13, -1]]
	var order := spots.slice(0, maxi(1, n))
	order.sort_custom(func(a, b): return a[1] < b[1])
	for k in order.size():
		var bob := int(clock * 2.0 + k * 0.7 + i) % 2
		sprite(p.id, c + Vector2(order[k][0], order[k][1] - bob), "ally", Color.WHITE, p.lvl)

func _draw_unit(u: Battle.U) -> void:
	var side := "ally" if u.side == 0 else "enemy"
	var variant := side
	if u.walking and int(u.age * (5 if u.boss else 8)) % 2 == 1: variant = side + "_step"
	if u.flash > 0: variant = "flash" if u.side == 0 else "flash_enemy"
	var at: Vector2 = u.pos.floor()
	if u.lunge > 0: at += Vector2(u.face * (3 if u.lunge > 0.08 else 1), 0)
	var tint := Color.WHITE
	if u.freeze_t > 0: tint = Color("7fd0ff")
	elif u.dot_t > 0: tint = Color("b4f08a")
	elif u.slow_t > 0: tint = Color("bfe4ff")
	if u.side == 1 and u.lvl >= 3 and not u.boss and int(u.age * 6 + u.pos.x) % 3 == 0:
		draw_rect(Rect2(at.x - 5 + fposmod(u.pos.x * 7 + u.age * 13, 10), at.y - 6 - fposmod(u.age * 17, 10), 2, 2), Color("ff6a4a"))
	sprite(u.id, at + Vector2(0, 1), variant, tint, u.lvl if u.flash <= 0 else 1, (u.face < 0) != (u.side == 1))
	if u.shield > 0: Fx.ring(self, at - Vector2(0, 5), u.radius + 4, 1.0, Color("9ad8ff", 0.7), 1)
	if u.boss:
		draw_rect(Rect2(at.x - 20, at.y - 36, 40, 6), INK)
		draw_rect(Rect2(at.x - 19, at.y - 35, floorf(38 * maxf(0, u.hp / u.maxhp)), 4), Color("dc4a4a"))
	elif u.radius >= 8 and u.hp < u.maxhp:
		draw_rect(Rect2(at.x - 9, at.y - 22, 18, 3), INK)
		draw_rect(Rect2(at.x - 8, at.y - 21, floorf(16 * maxf(0, u.hp / u.maxhp)), 1), GOOD if u.side == 0 else BAD)

func _draw_shot(s: Battle.Shot) -> void:
	var q := s.pos.floor()
	var d := (s.aim - s.pos).normalized()
	match s.kind:
		"arrow", "bolt", "bullet", "quarrel":
			var n: int = {"arrow": 4, "bolt": 7, "bullet": 3, "quarrel": 9}[s.kind]
			for k in n: draw_rect(Rect2((q - d * k * 2).floor(), Vector2(2, 2)), Color.WHITE if k == 0 else (Color("9c6440") if s.kind == "arrow" else Color("c8d0dc")))
		"beam", "bolt_l": pass
		"ball":
			Fx.disc(self, q, 4, 4, INK)
			draw_rect(Rect2(q - Vector2(2, 2), Vector2(2, 2)), Color("93a3b8"))
		"coin": icon("coin", q)
		_:
			var ramp: Array = Fx.ramp_of({"soul": Fx.SOUL, "leaf": Fx.LEAF, "ice": Fx.ICE, "water": Fx.WATER, "blood": Fx.BLOOD}.get(s.kind, Fx.FIRE))
			var big := 3 if s.kind == "fire" else 2
			for k in range(4, -1, -1):
				var p := (q - d * k * 4).floor()
				var w := maxi(1, big - k / 2)
				draw_rect(Rect2(p.x - w, p.y - w, w * 2, w * 2), ramp[mini(k, ramp.size() - 1)])
			Fx.disc(self, Vector2(q.x, q.y + 12), 6, 2, Color(ramp[1], 0.25))

func _draw_battle_hud() -> void:
	var k := maxf(0, battle.castle_hp / battle.castle_max)
	panel(Rect2(8, 28, 160, 20), Color("3a1828"))
	draw_rect(Rect2(10, 30, floorf(156 * k), 16), Color.WHITE if battle.castle_hit > 0.06 else (Color("4c9a44") if k > 0.4 else Color("c23a3a")))
	text_edge("성 %d" % ceili(battle.castle_hp), Vector2(8, 32), PAPER, 160, HORIZONTAL_ALIGNMENT_CENTER)
	text_edge("아군 %d" % battle.alive[0], Vector2(176, 32), GOOD)
	var foe := "적 %d" % battle.alive[1]
	text_edge(foe, Vector2(500, 31), BAD)
	if battle.time > Battle.FATIGUE_AT and phase == "battle":
		text_edge("장기전! 모두의 공격이 거세집니다", Vector2(0, 31), BAD, 640, HORIZONTAL_ALIGNMENT_CENTER)
	if phase == "battle":
		for s in [1, 2, 4]:
			var i: int = [1, 2, 4].find(s)
			button(Rect2(536 + i * 33, 27, 31, 20), "x%d" % s, func(): speed = s, true, Color("7a3040") if speed == s else Color("2c2440"))

func _draw_enemy_panel(active: bool) -> void:
	var boss := game.year in Data.BOSS_YEARS
	var k: Dictionary = Data.KINGS[game.enemy]
	var p := Rect2(446, 28, 186, 176)
	panel(p, INK.lerp(k.color, 0.1), k.color.darkened(0.2))
	var face := Rect2(p.end.x - 66, p.position.y + 5, 60, 68)
	draw_rect(face.grow(1), k.color.darkened(0.4))
	draw_texture_rect_region(Portraits.tex(game.enemy), face, Rect2(30, 20, 60, 68))
	var x := p.position.x + 9
	text("왕의 침공!" if boss else "이번 해의 적", Vector2(x, 35), BAD if boss else MUTED)
	var duel := Data.king_edge(game.king, game.enemy)
	if duel != 0:
		text("유리" if duel > 0 else "불리", Vector2(x + text_w("왕의 침공! " if boss else "이번 해의 적 ") + 2, 35), GOOD if duel > 0 else BAD)
		if Rect2(x, 32, 118, 50).has_point(mouse) and active: tip = {"at": Vector2(236, 40), "lines": [["왕의 상성", GOLD], [Data.theme_why(game.king, game.enemy), PAPER], ["%s 병사는 %s 병사에게 피해를 %.1f배 주고 %.1f배 받아요. 다른 왕의 카드를 섞으면 달라져요." % [Data.king_name(game.king), k.name, Data.theme_versus(game.king, game.enemy), Data.theme_versus(game.enemy, game.king)], GOOD if duel > 0 else BAD]]}
	text(k.name, Vector2(x, 50), k.color.lightened(0.3))
	text("전력 %d" % worth, Vector2(x, 69), PAPER)
	if prev_worth > 0 and worth != prev_worth:
		var ratio := roundi((float(worth) / prev_worth - 1) * 100)
		text("%s%d%%" % ["+" if ratio >= 0 else "", ratio], Vector2(x + text_w("전력 %d " % worth) + 3, 69), BAD if ratio >= 0 else GOOD)
	var threat := clampi(1 + game.year / 4, 1, 6)
	for i in threat: icon("skull", Vector2(x + 5 + i * 13, 93))
	draw_rect(Rect2(p.position.x + 6, 107, p.size.x - 12, 1), PANEL2)
	var army := game.enemy_army()
	var gap := minf(44, 168.0 / army.size())
	var mine := game.main_class()
	for i in army.size():
		var at := Vector2(p.position.x + 10 + gap * i + gap / 2, 131)
		sprite(army[i].id, at, "enemy", Color.WHITE, army[i].lvl)
		pips(at + Vector2(-3 * army[i].lvl, 3), army[i].lvl, BAD)
		text("x%d" % army[i].n, Vector2(at.x - 20, 139), PAPER, 40, HORIZONTAL_ALIGNMENT_CENTER)
		var cls := Data.class_of(army[i].id)
		var edge := Data.versus(cls, mine) if mine != "" else 1.0
		text(Data.CLASSES[cls], Vector2(at.x - 20, 152), BAD if edge > 1 else (GOOD if edge < 1 else MUTED), 40, HORIZONTAL_ALIGNMENT_CENTER)
		var hunter: bool = game.guard != "" and i == army.size() - 1
		if hunter: text_edge("!", at + Vector2(9, -20), BAD)
		if Rect2(at.x - gap / 2, 110, gap, 52).has_point(mouse) and active: tip = {"at": Vector2(250, 60), "foe": true, "extra": [["우리 %s을 노리고 온 대비 부대" % Data.CLASSES[mine], BAD]] if hunter else [], "card": [army[i].id, {"lvl": army[i].lvl, "atk": 1.0, "hp": 1.0, "haste": 1.0, "armor": 0.0, "count": army[i].n - int(Data.stat(army[i].id, "count", army[i].lvl)), "fx": k.trait if game.foe_has_trait() else []}]}
	var note: String = ""
	if game.foe_has_trait(): note = "왕의 힘: " + ", ".join(Effects.describe_all(k.trait))
	else: note = k.style
	para(note, Vector2(x, 168), p.size.x - 18, MUTED)
	if not active: return
	if game.year < Data.FINAL_YEAR and Data.KINGS.has(game.enemy_after):
		var later := Data.king_edge(game.king, game.enemy_after)
		text("내년: %s%s" % [Data.king_name(game.enemy_after), ["  불리", "", "  유리"][later + 1]], Vector2(446, 240), [BAD, MUTED, GOOD][later + 1], 186, HORIZONTAL_ALIGNMENT_CENTER)
	var ok := game.ready_to_fight()
	button(FIGHT, "전투 시작" if ok else ("성을 먼저 지으세요" if not game.has_base() else "카드를 %d장 더 쓰세요" % (game.hand.size() - Data.HAND_LIMIT)), start_battle, ok)

func _draw_top() -> void:
	draw_rect(Rect2(0, 0, 640, 23), INK)
	draw_rect(Rect2(0, 22, 640, 1), PANEL2)
	icon("heart", Vector2(12, 11))
	text(str(game.lives), Vector2(20, 5))
	icon("coin", Vector2(44, 11))
	text(str(game.gold), Vector2(52, 5), GOLD)
	text("%d년" % game.year, Vector2(92, 5))
	if not game.decrees.is_empty():
		icon("scroll", Vector2(138, 11))
		if Rect2(126, 0, 24, 22).has_point(mouse):
			var lines := [["왕실 칙령", GOLD]]
			for d in game.decrees: lines.append([Data.DECREES[d].name + ": " + decree_text(d), PAPER])
			tip = {"at": Vector2(100, 26), "lines": lines}
	for y in range(1, Data.FINAL_YEAR + 1):
		var c := Vector2(172 + (y - 1) * 24, 11)
		if y < Data.FINAL_YEAR: draw_rect(Rect2(c.x + 9, 11, 6, 1), PANEL2)
		var what: String = Data.CALENDAR.get(y, "event")
		if y in Data.BOSS_YEARS: what = "boss"
		var info: Array = {
			"boss": ["skull", "왕이 직접 쳐들어옵니다. 이기면 희귀 이상 카드"], "council": ["scroll", "전투 뒤 왕실 회의: 칙령을 고릅니다"],
			"shop": ["bag", "전투 뒤 상인 방문: 카드를 삽니다"], "frontier": ["flag", "전투 뒤 변방 이벤트: 땅을 넓힐 기회"],
			"diplomat": ["heart", "전투 뒤 외교: 화친하거나 전쟁을 선포합니다"], "event": ["", "전투 뒤 무작위 이벤트"]}[what]
		if y == game.year: draw_rect(Rect2(c.x - 9, 1, 18, 20), Color("7a3040"))
		if info[0] != "": icon(info[0], c)
		else: text("?", Vector2(c.x - 10, 5), PAPER, 20, HORIZONTAL_ALIGNMENT_CENTER)
		if y < game.year: draw_rect(Rect2(c.x - 9, 2, 18, 18), Color(INK, 0.7))
		if Rect2(c.x - 12, 0, 24, 22).has_point(mouse): tip = {"at": Vector2(c.x - 60, 26), "lines": [["%d년" % y, GOLD], [info[1], PAPER]]}

func decree_text(id: String) -> String:
	return Data.DECREES[id].get("desc", ", ".join(Effects.describe_all(Data.DECREES[id].effects)))

func hand_x(i: int) -> float:
	var n := game.hand.size()
	var gap := minf(CARD.x + 5, 520.0 / maxf(1, n))
	return floorf(272.0 - (gap * (n - 1) + CARD.x) / 2 + i * gap)

func _draw_hand(active: bool) -> void:
	draw_rect(Rect2(0, 252, 640, 108), Color(0.05, 0.03, 0.08, 0.55))
	draw_rect(Rect2(0, 252, 640, 1), Color(PANEL2, 0.8))
	var n := game.hand.size()
	var hover := -1
	var moving := dragging and mouse.distance_to(press_at) > 8
	if not moving and active:
		for i in n:
			if Rect2(hand_x(i), HAND_Y - 8, CARD.x, CARD.y + 8).has_point(mouse): hover = i
	for i in n:
		if active: hits.append({"rect": Rect2(hand_x(i), HAND_Y - 8, CARD.x, CARD.y + 8), "call": select_card.bind(i)})
		if i != hover and i != selected: draw_card(game.hand[i], Vector2(hand_x(i), HAND_Y))
	text("ESC 메뉴" + (" · 고난 %d" % game.trial if game.trial > 0 else ""), Vector2(8, 343), MUTED)
	if not active: return
	for i in [selected, hover]:
		if i < 0 or i >= n: continue
		var at := Vector2(hand_x(i), HAND_Y - 8)
		if i == selected and moving: at = mouse + Vector2(14, 10)  # 놓을 칸을 가리지 않게
		draw_card(game.hand[i], at, i == selected)
		if i == hover: tip = {"at": Vector2(at.x - 58, at.y - 4), "above": true, "card": [game.hand[i]]}
	button(TRASH, "버리기" if selected < 0 else "버리기 +%d" % Game.discard_value(game.hand[selected]), discard_selected, selected >= 0, Color("5a2c34"))
	var hint := "준비 완료!"
	if selected >= 0: hint = "반짝이는 칸에 놓으세요"
	elif not game.has_base(): hint = "카드를 끌어서 땅에 놓으세요"
	elif not game.ready_to_fight(): hint = "손에 %d장만 남기면 전투!" % Data.HAND_LIMIT
	para(hint, Vector2(548, 272), 84, GOLD, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_banner() -> void:
	var a := clampf(banner_t * 3, 0, 1)
	draw_rect(Rect2(0, 100, 640, 62), Color(0.1, 0.02, 0.05, 0.85 * a))
	draw_rect(Rect2(0, 100, 640, 2), Color(BAD, a))
	draw_rect(Rect2(0, 160, 640, 2), Color(BAD, a))
	if a > 0.5:
		text_big(banner[0], Vector2(320, 124), 2, BAD)
		text_edge(banner[1], Vector2(0, 141), PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_result() -> void:
	draw_rect(Rect2(0, 118, 640, 120), Color(0.05, 0.03, 0.08, 0.6))
	text_big("승리!" if result_won else "패배...", Vector2(320, 150), 4, GOLD if result_won else BAD)
	text_edge("+%d골드" % game.win_gold() if result_won else "목숨을 하나 잃었습니다", Vector2(0, 184), PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)
	if wait <= 0: button(Rect2(270, 204, 100, 26), "계속", _after_result)

func card_row_x(n: int, i: int) -> float:
	return 320 - (n * 92 - 20) / 2.0 + i * 92

func _draw_step(s: Dictionary) -> void:
	if s.t == "unlock":
		var w := 330.0
		panel(Rect2(446 - 0, 212, 186, 34) if phase == "manage" else Rect2(320 - w / 2, 262, w, 34), PANEL, GOLD)
		if phase == "manage": text("열 땅을 고르세요 (%d칸)" % s.n, Vector2(446, 222), GOLD, 186, HORIZONTAL_ALIGNMENT_CENTER)
		else: text("새 땅을 얻었습니다. 열 칸을 고르세요 (%d칸)" % s.n, Vector2(320 - w / 2, 272), GOLD, w, HORIZONTAL_ALIGNMENT_CENTER)
		return
	hits.clear()
	tip = {}
	draw_rect(Rect2(0, 23, 640, 337), Color(0.05, 0.03, 0.08, 0.82))
	match s.t:
		"pick", "shop":
			var shop: bool = s.t == "shop"
			var taken: Array = s.sold if shop else s.get("taken", [])
			text_big("떠돌이 상인" if shop else s.title, Vector2(320, 62), 2, GOLD)
			text_edge("가진 골드: %d   한 장 살 때마다 남은 카드 값이 두 배가 돼요" % game.gold if shop else "%d장 %s받을 수 있어요" % [mini(s.count, s.options.size()) - taken.size(), "더 " if not taken.is_empty() else ""], Vector2(0, 82), PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)
			var n: int = s.options.size()
			for i in n:
				var id: String = s.options[i]
				var at := Vector2(card_row_x(n, i), 118)
				var over := Rect2(at, CARD).has_point(mouse)
				text_edge(Data.RARITY_NAMES[Data.CARDS[id].rarity], at + Vector2(0, -16), Data.RARITY_COLORS[Data.CARDS[id].rarity], CARD.x, HORIZONTAL_ALIGNMENT_CENTER)
				draw_card(id, at - Vector2(0, 3 if over else 0), over and not taken.has(i), taken.has(i))
				hits.append({"rect": Rect2(at, CARD), "call": choose.bind(i)})
				if taken.has(i): text_edge("구매함" if shop else "받음", at + Vector2(0, 40), GOOD, CARD.x, HORIZONTAL_ALIGNMENT_CENTER)
				elif shop:
					icon("coin", at + Vector2(24, 106))
					text(str(game.price(id)), at + Vector2(34, 100), GOLD if game.gold >= game.price(id) else BAD)
				if over: tip = {"at": Vector2(at.x - 58, 236), "card": [id]}
			if s.has("from"):
				var cost := game.reroll_cost()
				button(REROLL, "새로고침 %d골드" % cost, reroll, true, Color("35583a") if game.can_reroll() else Color("35304a"))
			button(Rect2(270, 330, 100, 24), "떠나기" if shop else ("받지 않기" if taken.is_empty() else "그만 받기"), leave, true, Color("2c2440"))
		"event":
			var ev: Dictionary = Data.EVENTS[s.id]
			panel(Rect2(110, 40, 420, 306), Color("171124"), Color("7a6a3c"))
			Fx.disc(self, Vector2(160, 88), 30, 28, Color("332848"))
			icon(ev.art, Vector2(160, 88), 3)
			text_big(ev.name, Vector2(214 + text_w(ev.name), 66), 2, GOLD)
			para(ev.text, Vector2(214, 86), 296)
			for i in s.choices.size(): _draw_choice(s.choices[i], i, Rect2(126, 134 + i * 68, 388, 62))
		"council":
			text_big("왕실 회의", Vector2(320, 62), 2, GOLD)
			text_edge("칙령 하나를 고르세요. 끝까지 이어집니다.", Vector2(0, 82), PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)
			for i in s.options.size():
				var r := decree_rect(i)
				var over := r.has_point(mouse)
				panel(r, Color("2a2040") if over else Color("171124"), GOLD if over else PANEL2)
				icon("scroll", Vector2(r.get_center().x, 136), 2)
				text(Data.DECREES[s.options[i]].name, Vector2(r.position.x, 158), GOLD, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
				para(decree_text(s.options[i]), Vector2(r.position.x + 10, 180), r.size.x - 20, PAPER, HORIZONTAL_ALIGNMENT_CENTER)
				hits.append({"rect": r, "call": choose.bind(i)})
		"diplomat":
			text_big("외교 사절", Vector2(320, 48), 2, GOLD)
			text_edge("화친하면 다시는 만나지 않고, 전쟁하면 더 자주 더 세게 오지만 전리품 등급이 오릅니다.", Vector2(0, 66), PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)
			for i in s.options.size():
				var at := Vector2(320 - (3 * 156 - 24) / 2 + i * 156, 92)
				_draw_king_card(s.options[i], at, 0)
				button(Rect2(at.x, 278, 64, 26), "화친", diplomacy.bind(i, true), true, Color("2f5a48"))
				button(Rect2(at.x + 68, 278, 64, 26), "전쟁", diplomacy.bind(i, false))

func decree_rect(i: int) -> Rect2:
	return Rect2(82 + i * 164, 112, 148, 132)

func _draw_choice(ch: Dictionary, i: int, r: Rect2) -> void:
	var ok := game.can_choose(ch)
	var over := r.has_point(mouse)
	panel(r, Color("33264c") if over and ok else Color("211a34"), GOLD if over and ok else PANEL2)
	text(ch.label, r.position + Vector2(12, 8), GOLD if ok else MUTED)
	if ch.has("risk"):
		var big: bool = ch.risk == "big"
		text("큰 위험" if big else "작은 위험", r.position + Vector2(20 + text_w(ch.label), 8), (BAD if big else Color("ffb43c")) if ok else MUTED)
	var cost := int(ch.get("cost", 0))
	if cost > 0:
		icon("coin", Vector2(r.end.x - 42, r.position.y + 14))
		text(str(cost), Vector2(r.end.x - 34, r.position.y + 8), GOLD if ok else BAD)
	if ch.has("good"):  # 손해와 이득을 나란히 보여 준다
		para("위험: " + ch.bad, r.position + Vector2(12, 25), r.size.x - 24, BAD if ok else MUTED)
		para("이득: " + ch.good, r.position + Vector2(12, 42), r.size.x - 24, GOOD if ok else MUTED)
	else:
		var note: String = ch.get("note", ", ".join(Effects.describe_all(ch.effects)))
		para(note if note != "" else "아무 일도 일어나지 않습니다", r.position + Vector2(12, 27), r.size.x - 24, PAPER if ok else MUTED)
	hits.append({"rect": r, "call": choose.bind(i)})

func _draw_end() -> void:
	hits.clear()
	tip = {}
	draw_rect(Rect2(0, 23, 640, 337), Color(0.05, 0.03, 0.08, 0.82))
	var win := game.victory
	text_big("왕국을 지켜 냈습니다" if win else "왕국이 무너졌습니다", Vector2(320, 50), 3, GOLD if win else BAD)
	_draw_king_card(game.king, Vector2(320 - BIG.x / 2, 84).floor(), 0 if win else 1)
	text_edge("%d년까지 버텼습니다" % game.year if not win else "%d년 동안 모든 왕을 물리쳤습니다" % game.year, Vector2(0, 270), PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)
	text_edge("스킬 점수 +%d점" % earned[0] + ("   특수 점수 +%d점" % earned[1] if earned[1] > 0 else "") + ("   고난 %d단계가 열렸습니다!" % Progress.top_trial if opened else ""), Vector2(0, 286), GOLD, 640, HORIZONTAL_ALIGNMENT_CENTER)
	button(TREE_END, "스킬트리", func(): phase = "tree", true, Color("35583a"))
	button(Rect2(140, 310, 110, 28), "다시 하기", new_run.bind(game.king))
	button(Rect2(390, 310, 110, 28), "왕 고르기", func(): phase = "title", true, Color("2c2440"))
