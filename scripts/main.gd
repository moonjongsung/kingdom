extends Node2D
## 화면과 조작. 규칙은 game.gd, 전투 계산은 battle.gd, 이펙트는 fx.gd에 있다.

const INK := Color("1a1423")
const PANEL := Color("2c2440")
const PANEL2 := Color("443a63")
const PAPER := Color("f4eedb")
const GOLD := Color("ffd75e")
const MUTED := Color("b8adcf")
const GOOD := Color("a4e07a")
const BAD := Color("ff8d7a")
const CARD := Vector2(70, 92)
const HAND_Y := 264.0
const STEP := 1.0 / 60.0
const TRASH := Rect2(548, 316, 84, 36)

var game: Game
var battle: Battle
var fx := Fx.new()
var sfx := Sfx.new()
var font: Font
var bg: Texture2D
var wall_tex: Texture2D
var phase := "title"
var clock := 0.0
var speed := 1
var accum := 0.0
var wait := 0.0
var result_won := false
var options: Array = []
var picks := 0
var sold := {}
var queue: Array[String] = []
var selected := -1
var dragging := false
var press_at := Vector2.ZERO
var mouse := Vector2.ZERO
var hits: Array[Dictionary] = []
var tip: Dictionary = {}
var lift := {}
var toast := ""
var toast_t := 0.0

func _ready() -> void:
	add_child(sfx)
	var f := SystemFont.new()
	# 윈도우의 굴림은 12픽셀용 도트 글꼴을 품고 있어서 도트 화면과 잘 맞는다
	f.font_names = PackedStringArray(["Gulim", "GulimChe", "Dotum", "Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR"])
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NORMAL
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.disable_embedded_bitmaps = false
	font = f
	bg = Buildings.paint_background(7)
	wall_tex = Buildings.paint_wall()

func new_run(k: String, seed_value: int = -1) -> void:
	game = Game.new()
	game.start(k, seed_value)
	fx.clear()
	battle = null
	speed = 1
	_enter_manage()

func _enter_manage() -> void:
	phase = "manage"
	selected = -1
	battle = null
	for i in game.grown:
		fx.number(game.plot_pos(i), "UP", GOOD)
		fx.burst(game.plot_pos(i), 5, Fx.LEAF, 25, 0.6, 2, -40, 15)
	if not game.grown.is_empty(): sfx.play("level")

func start_battle() -> void:
	if phase != "manage" or not game.ready_to_fight(): return
	selected = -1
	fx.clear()
	battle = game.make_battle()
	phase = "battle"
	accum = 0.0
	wait = 0.6
	sfx.play("horn")

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	clock += delta
	toast_t = maxf(0, toast_t - delta)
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
		if phase == "result":
			wait -= delta
	queue_redraw()

func _end_battle() -> void:
	result_won = battle.won
	game.finish_battle(result_won)
	phase = "result"
	wait = 0.8
	sfx.play("win" if result_won else "lose")

func _after_result() -> void:
	if wait > 0: return
	if game.victory or game.is_over():
		phase = "end"
		return
	queue.assign(game.events)
	if result_won:
		options = game.loot_options()
		picks = mini(1 + int(game.decrees.get("plunder", 0)), options.size())
		phase = "loot"
	else: _next_event()

func _next_event() -> void:
	sold.clear()
	if queue.is_empty():
		game.next_year()
		_enter_manage()
		return
	phase = queue.pop_front()
	match phase:
		"council": options = game.decree_options()
		"shop": options = game.shop_options()
		"land":
			game.expand()
			sfx.play("level")

func _say(text: String) -> void:
	toast = text
	toast_t = 1.8

# --- 입력 ---

func _input(e: InputEvent) -> void:
	if e is InputEventMouse: mouse = e.position
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			press_at = mouse
			_press()
		else: _release()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		selected = -1
		dragging = false
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE: selected = -1
			KEY_M:
				sfx.muted = not sfx.muted
				_say("소리 끔" if sfx.muted else "소리 켬")
			KEY_F11:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
			KEY_SPACE, KEY_ENTER:
				if phase == "manage":
					if game.ready_to_fight(): start_battle()
				elif phase == "result": _after_result()

func _press() -> void:
	for i in range(hits.size() - 1, -1, -1):
		if hits[i].rect.has_point(mouse):
			sfx.play("click")
			hits[i].call.call()
			return
	if phase != "manage": return
	var plot := plot_at(mouse)
	if selected >= 0 and plot >= 0: play_selected(plot)
	elif selected >= 0: selected = -1

func _release() -> void:
	if dragging and selected >= 0 and mouse.distance_to(press_at) > 8:
		var plot := drop_plot(mouse)
		if TRASH.has_point(mouse): discard_selected()
		elif plot >= 0: play_selected(plot)
		# 다른 곳에서 놓으면 고른 상태로 둔다. 손이 흔들려도 취소되지 않는다
	dragging = false

func plot_at(p: Vector2) -> int:
	var c := floori((p.x - Game.GRID_X) / Game.CELL)
	var r := floori((p.y - Game.GRID_Y) / Game.CELL_H)
	if c < 0 or r < 0 or c >= Game.COLS or r >= Game.ROWS: return -1
	return r * Game.COLS + c

## 칸을 조금 벗어나 놓아도 가장 가까운 칸으로 붙인다
func drop_plot(p: Vector2) -> int:
	if plot_at(p) >= 0: return plot_at(p)
	var best := -1
	var best_d := 44.0
	for i in game.plots.size():
		var d := p.distance_to(game.plot_pos(i))
		if game.is_open(i) and d < best_d:
			best_d = d
			best = i
	return best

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
	var at := game.plot_pos(plot)
	var c: Dictionary = Data.CARDS[id]
	if c.type in ["enchant", "tome"] or had != null:
		sfx.play("level")
		fx.burst(at, 22, Fx.GOLD, 75, 0.7, 3, 60, 40)
		fx.mark("ring", at, 0.35, 26).color = GOLD
	else:
		sfx.play("place")
		fx.smoke(at + Vector2(0, 18), 14, 20, ["f4eedb", "c2b59c", "93806c"])

func _why_not(id: String, plot: int) -> String:
	if not game.is_open(plot): return "아직 우리 땅이 아니에요"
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
	match phase:
		"loot":
			if sold.has(i):
				_say("이미 받은 카드예요. 다른 카드를 고르세요")
				return
			sold[i] = true
			game.hand.append(options[i])
			picks -= 1
			if picks > 0: _say("약탈 허가! 한 장 더 고르세요")
			if picks <= 0: _next_event()
		"council":
			game.take_decree(options[i])
			sfx.play("level")
			_next_event()
		"shop":
			var cost := game.price(options[i])
			if sold.has(i): return
			if game.gold < cost:
				_say("골드가 모자라요")
				return
			game.gold -= cost
			sold[i] = true
			game.hand.append(options[i])

# --- 그리기 도우미 ---

func text(s: String, at: Vector2, color: Color = PAPER, width: float = -1, align := HORIZONTAL_ALIGNMENT_LEFT, size: int = 12) -> void:
	draw_string(font, (at + Vector2(0, size - 2)).floor(), s, align, width, size, color)

func text_edge(s: String, at: Vector2, color: Color = PAPER, width: float = -1, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]: text(s, at + o, INK, width, align)
	text(s, at, color, width, align)

## 12픽셀 글자를 정수배로 키워 도트 느낌을 유지한다
func text_big(s: String, center: Vector2, scale_by: int, color: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_set_transform((center - Vector2(w * scale_by / 2.0, 6 * scale_by)).floor(), 0, Vector2(scale_by, scale_by))
	text_edge(s, Vector2.ZERO, color)
	draw_set_transform(Vector2.ZERO)

## 한글은 기본 줄바꿈이 낱말 가운데를 자르므로 띄어쓰기에서만 줄을 바꾼다
func wrap_text(s: String, width: float) -> String:
	var out := ""
	var line := ""
	for word in s.split(" "):
		var next := word if line == "" else line + " " + word
		if line != "" and font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > width:
			out += line + "\n"
			line = word
		else: line = next
	return out + line

func panel(r: Rect2, fill: Color = PANEL, edge: Color = PANEL2) -> void:
	draw_rect(Rect2(r.position + Vector2(1, 0), r.size - Vector2(2, 0)), INK)
	draw_rect(Rect2(r.position + Vector2(0, 1), r.size - Vector2(0, 2)), INK)
	draw_rect(r.grow(-1), edge)
	draw_rect(r.grow(-2), fill)

func button(r: Rect2, label: String, cb: Callable, enabled: bool = true, color: Color = Color("3f7d4e")) -> void:
	var over := enabled and r.has_point(mouse)
	var base := color if enabled else Color("4b465c")
	panel(r, base.lightened(0.15) if over else base, base.lightened(0.35))
	draw_rect(Rect2(r.position.x + 2, r.end.y - 4, r.size.x - 4, 2), base.darkened(0.3))
	text(label, Vector2(r.position.x, r.position.y + r.size.y / 2 - 7), PAPER if enabled else Color("8a8299"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if enabled: hits.append({"rect": r, "call": cb})

func sprite(id: String, feet: Vector2, variant: String = "ally", tint: Color = Color.WHITE) -> void:
	var t := Art.tex(id, variant)
	draw_texture(t, Vector2(floorf(feet.x - t.get_width() / 2.0), floorf(feet.y - t.get_height() + 1)), tint)

func icon(id: String, center: Vector2) -> void:
	var t := Art.tex(id)
	draw_texture(t, (center - t.get_size() / 2).floor())

func draw_card(id: String, at: Vector2, glow: bool = false, dim: bool = false) -> void:
	at = at.floor()
	var c: Dictionary = Data.CARDS[id]
	var kc: Color = Data.KINGS[c.king].color
	draw_rect(Rect2(at + Vector2(2, 3), CARD), Color(0, 0, 0, 0.3))
	if glow: draw_rect(Rect2(at, CARD).grow(2), GOLD)
	panel(Rect2(at, CARD), PAPER, kc)
	draw_rect(Rect2(at + Vector2(2, 2), Vector2(CARD.x - 4, 16)), kc.darkened(0.35))
	text(c.name, at + Vector2(0, 4), Color.WHITE, CARD.x, HORIZONTAL_ALIGNMENT_CENTER)
	var art := Rect2(at + Vector2(5, 21), Vector2(60, 48))
	draw_rect(art, INK)
	draw_rect(art.grow(-1), kc.lerp(Color("2c2440"), 0.55))
	Fx.disc(self, art.get_center() + Vector2(0, 14), 22, 6, kc.lerp(Color("2c2440"), 0.25))
	var mid := art.get_center()
	match c.type:
		"troop":
			sprite(id, mid + Vector2(-13, 13))
			sprite(id, mid + Vector2(13, 13))
			sprite(id, mid + Vector2(0, 19))
		"enchant", "tome":
			var t := Art.tex(id)
			draw_texture_rect(t, Rect2((mid - t.get_size()).floor(), t.get_size() * 2), false)
		_: icon(id, mid + Vector2(0, 3))
	text(Data.TYPE_NAMES[c.type], at + Vector2(0, 74), kc.darkened(0.45), CARD.x, HORIZONTAL_ALIGNMENT_CENTER)
	if dim: draw_rect(Rect2(at, CARD), Color(0.1, 0.08, 0.14, 0.65))

func card_tip(id: String, plot = null) -> Array:
	var c: Dictionary = Data.CARDS[id]
	var out := [[c.name + ("  Lv.%d" % plot.lvl if plot != null else ""), GOLD],
		["%s / %s" % [Data.KINGS[c.king].name, Data.TYPE_NAMES[c.type]], MUTED]]
	if plot == null:
		var s := Data.stat_text(id, 1)
		if s != "": out.append([s, PAPER])
	else:
		var i: int = plot.lvl - 1
		match c.type:
			"troop":
				out.append(["병사 %d  체력 %d  공격 %d" % [c.count[i] + int(plot.count), roundi(c.hp[i] * plot.hp), roundi(c.atk[i] * plot.atk)], PAPER])
			"tower", "base": out.append(["공격 %d" % roundi(c.atk[i] * plot.atk), PAPER])
			_: out.append([Data.stat_text(id, plot.lvl), PAPER])
		if plot.haste > 1.0: out.append(["공격 속도 +%d%%" % roundi((plot.haste - 1) * 100), GOOD])
		if plot.leech > 0: out.append(["흡혈 %d%%" % roundi(plot.leech * 100), GOOD])
		if plot.poison > 0: out.append(["독 %d%%" % roundi(plot.poison * 100), GOOD])
		if plot.splash > 0: out.append(["공격이 주변으로 번짐", GOOD])
		if plot.lvl < Data.MAX_LEVEL: out.append(["같은 카드를 겹치면 레벨 업", MUTED])
	out.append([c.desc, PAPER])
	return out

func draw_tip() -> void:
	if tip.is_empty(): return
	var w := 184.0
	var h := 8.0
	for l in tip.lines: h += font.get_multiline_string_size(wrap_text(l[0], w - 16), HORIZONTAL_ALIGNMENT_LEFT, w - 14, 12).y + 3
	var at: Vector2 = tip.at
	at.x = clampf(at.x, 4, 636 - w)
	at.y = clampf(at.y if not tip.get("above", false) else at.y - h, 26, 356 - h)
	panel(Rect2(at.floor(), Vector2(w, ceilf(h))))
	var y := at.floor().y + 6
	for l in tip.lines:
		draw_multiline_string(font, Vector2(at.floor().x + 7, y + 10), wrap_text(l[0], w - 16), HORIZONTAL_ALIGNMENT_LEFT, w - 14, 12, -1, l[1])
		y += font.get_multiline_string_size(wrap_text(l[0], w - 16), HORIZONTAL_ALIGNMENT_LEFT, w - 14, 12).y + 3

# --- 화면 ---

func _draw() -> void:
	if font == null: return
	hits.clear()
	tip = {}
	if phase == "title":
		_draw_title()
		draw_tip()
		return
	var off := fx.offset()
	draw_set_transform(off)
	draw_texture(bg, Vector2.ZERO)
	draw_rect(Rect2(-4, 250, 648, 114), Color(0.1, 0.08, 0.14, 0.35))
	fx.draw_ground(self)
	_draw_plots()
	draw_texture(wall_tex, Vector2(233, 66))
	if battle != null: _draw_units()
	elif phase == "manage": _draw_enemy_preview()
	fx.draw(self, font)
	draw_set_transform(Vector2.ZERO)
	if battle != null: _draw_battle_hud()
	if fx.flash > 0: draw_rect(Rect2(0, 0, 640, 360), Color(1, 0.97, 0.85, fx.flash * 0.5))
	_draw_top()
	if phase == "manage": _draw_hand()
	if phase in ["result", "loot", "shop", "council", "land", "end"]: _draw_modal()
	if toast_t > 0:
		var tw := font.get_string_size(toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 20
		var ty := 232 if phase == "manage" else 27  # 고르는 화면에서는 카드 설명과 겹치지 않게 위로
		panel(Rect2(floorf(320 - tw / 2), ty, tw, 22))
		text(toast, Vector2(floorf(320 - tw / 2), ty + 5), GOLD, tw, HORIZONTAL_ALIGNMENT_CENTER)
	draw_tip()

func _draw_title() -> void:
	draw_texture(bg, Vector2.ZERO)
	draw_rect(Rect2(0, 0, 640, 360), Color(0.1, 0.07, 0.18, 0.45))
	text_big("킹덤", Vector2(320, 48), 4, GOLD)
	text_edge("15년 동안 왕국을 지켜 내세요. 다스릴 왕을 고르세요.", Vector2(0, 84), PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)
	var i := 0
	for k in Data.KINGS:
		var r := Rect2(24 + i * 150, 110, 142, 196)
		var over := r.has_point(mouse)
		var col: Color = Data.KINGS[k].color
		panel(r, PANEL.lerp(col, 0.25 if over else 0.08), col if over else PANEL2)
		Fx.disc(self, Vector2(r.get_center().x, 214), 46, 10, col.darkened(0.45))
		var t := Art.tex(Data.KINGS[k].base)
		draw_texture_rect(t, Rect2(r.position.x + 8, 134, t.get_width() * 2, t.get_height() * 2), false, Color(1, 1, 1, 1))
		var u := Art.tex("king_" + k)
		var bob := int(clock * 3) % 2 if over else 0
		draw_texture_rect(u, Rect2(r.position.x + 84, 168 + bob * 2, u.get_width() * 2, u.get_height() * 2), false)
		text(Data.KINGS[k].name, Vector2(r.position.x, 117), GOLD if over else PAPER, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		draw_multiline_string(font, Vector2(r.position.x + 8, 240), wrap_text(Data.KINGS[k].perk, r.size.x - 18), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 16, 12, -1, PAPER)
		hits.append({"rect": r, "call": new_run.bind(k)})
		i += 1
	text_edge("M 소리   F11 전체 화면", Vector2(0, 330), MUTED, 640, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_plots() -> void:
	var hot := (drop_plot(mouse) if dragging else plot_at(mouse)) if phase == "manage" else -1
	for i in game.plots.size():
		var c := game.plot_pos(i)
		var r := Rect2(c.x - 21, c.y - 24, 42, 49)
		if not game.is_open(i):
			for k in 3: _draw_tree(Vector2(c.x - 12 + k * 12, c.y + 4 + (k % 2) * 12))
			continue
		draw_rect(Rect2(r.position + Vector2(2, 0), r.size - Vector2(4, 0)), Color("8c7348"))
		draw_rect(Rect2(r.position + Vector2(0, 2), r.size - Vector2(0, 4)), Color("8c7348"))
		draw_rect(r.grow(-2), Color("b39a62"))
		draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(38, 2)), Color("c9b27c"))
		var p = game.plots[i]
		if p != null:
			var type: String = Data.CARDS[p.id].type
			var away := battle != null and type == "troop"
			if type == "troop":
				if away:
					icon("flag", c)
				else:
					var n := mini(6, int(Data.CARDS[p.id].count[p.lvl - 1]) + int(p.count))
					for k in n:
						var bob := int(clock * 2.0 + k * 0.7 + i) % 2
						sprite(p.id, Vector2(c.x - 12 + (k % 3) * 12, c.y + 4 + (k / 3) * 14 - bob))
			else: draw_texture(Art.tex(p.id), Vector2(c.x - 19, c.y - 19))
			for l in p.lvl:
				draw_rect(Rect2(r.position.x + 3 + l * 6, r.position.y + 3, 5, 5), INK)
				draw_rect(Rect2(r.position.x + 4 + l * 6, r.position.y + 4, 3, 3), GOLD)
			if type == "troop":
				var total := int(Data.CARDS[p.id].count[p.lvl - 1]) + int(p.count)
				text_edge(str(total), Vector2(r.position.x, r.end.y - 13), PAPER, r.size.x - 3, HORIZONTAL_ALIGNMENT_RIGHT)
			if hot == i and selected < 0:
				tip = {"at": Vector2(256, c.y - 30), "lines": card_tip(p.id, p)}
				if Data.CARDS[p.id].type == "building":
					for j in game.neighbor_indices(i): _frame(game.plot_pos(j), GOOD)
		if phase == "manage" and selected >= 0 and game.can_play(game.hand[selected], i):
			_frame(c, GOLD if hot == i else (GOOD if int(clock * 4) % 2 == 0 else GOOD.darkened(0.25)))
		elif hot == i: _frame(c, PAPER)

func _draw_tree(at: Vector2) -> void:
	draw_rect(Rect2(at.x - 1, at.y, 3, 5), Color("5e3a30"))
	Fx.disc(self, at + Vector2(0, -5), 9, 8, Color("2f6b41"))
	Fx.disc(self, at + Vector2(-1, -7), 6, 5, Color("4f9a4c"))

func _frame(c: Vector2, color: Color) -> void:
	var r := Rect2(c.x - 22, c.y - 25, 44, 51)
	draw_rect(Rect2(r.position + Vector2(2, 0), Vector2(r.size.x - 4, 2)), color)
	draw_rect(Rect2(r.position.x + 2, r.end.y - 2, r.size.x - 4, 2), color)
	draw_rect(Rect2(r.position + Vector2(0, 2), Vector2(2, r.size.y - 4)), color)
	draw_rect(Rect2(r.end.x - 2, r.position.y + 2, 2, r.size.y - 4), color)

func _draw_units() -> void:
	var list := battle.units.duplicate()
	list.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	for u in list:
		Fx.disc(self, u.pos + Vector2(0, 1), 11 if u.boss else 6, 4 if u.boss else 2, Color(0.1, 0.08, 0.14, 0.35))
	for u in list:
		var dir := 1 if u.side == 0 else -1
		var side := "ally" if u.side == 0 else "enemy"
		var variant := side
		if u.walking and int(u.age * (5 if u.boss else 8)) % 2 == 1: variant = side + "_step"
		if u.flash > 0: variant = "flash" if u.side == 0 else "flash_enemy"
		var at: Vector2 = u.pos.floor()
		if u.lunge > 0: at.x += dir * (3 if u.lunge > 0.08 else 1)
		sprite(u.id, at + Vector2(0, 1), variant, Color("b4f08a") if u.dot_t > 0 else Color.WHITE)
		if u.boss:
			draw_rect(Rect2(at.x - 16, at.y - 32, 32, 5), INK)
			draw_rect(Rect2(at.x - 15, at.y - 31, floorf(30 * maxf(0, u.hp / u.maxhp)), 3), Color("dc4a4a"))
	for s in battle.shots:
		var q := s.pos.floor()
		var d := (s.aim - s.pos).normalized()
		match s.kind:
			"arrow", "bolt":
				var n := 4 if s.kind == "arrow" else 7
				for k in n:
					var p := (q - d * k * 2).floor()
					draw_rect(Rect2(p, Vector2(2, 2)), Color.WHITE if k == 0 else (Color("9c6440") if s.kind == "arrow" else Color("93a3b8")))
			_:
				var ramp: Array = Fx.ramp_of({"soul": Fx.SOUL, "leaf": Fx.LEAF}.get(s.kind, Fx.FIRE))
				var big := 3 if s.kind == "fire" else 2
				for k in range(4, -1, -1):
					var p := (q - d * k * 4).floor()
					var w := maxi(1, big - k / 2)
					draw_rect(Rect2(p.x - w, p.y - w, w * 2, w * 2), ramp[mini(k, ramp.size() - 1)])
				Fx.disc(self, Vector2(q.x, q.y + 14), 6, 2, Color(ramp[1], 0.25))

func _draw_battle_hud() -> void:
	var w := 120.0
	var r := Rect2(184, 27, w, 14)
	panel(r, Color("3a2438"))
	var k := maxf(0, battle.wall_hp / battle.wall_max)
	draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(floorf((w - 4) * k), 10)), Color.WHITE if battle.wall_hit > 0.06 else (Color("6cbf52") if k > 0.4 else Color("dc4a4a")))
	text_edge("성벽 %d" % ceili(battle.wall_hp), r.position + Vector2(0, 1), PAPER, w, HORIZONTAL_ALIGNMENT_CENTER)
	text_edge("아군 %d   적 %d" % [battle.alive[0], battle.alive[1]], Vector2(320, 28))
	if battle.time > Battle.FATIGUE_AT and phase == "battle":
		text_edge("장기전! 모두의 공격이 거세집니다", Vector2(320, 44), BAD)
	if phase == "battle":
		for s in [1, 2, 4]:
			var i: int = [1, 2, 4].find(s)
			button(Rect2(536 + i * 33, 26, 31, 18), "x%d" % s, func(): speed = s, true, Color("3f7d4e") if speed == s else Color("4b4270"))

func _draw_enemy_preview() -> void:
	var boss := game.year in Data.BOSS_YEARS
	var k: Dictionary = Data.KINGS[game.enemy]
	var p := Rect2(438, 78, 190, 124)
	panel(p, PANEL, k.color)
	text("이번 해의 적" if not boss else "왕이 직접 옵니다!", p.position + Vector2(10, 7), MUTED if not boss else BAD)
	text(k.name, p.position + Vector2(10, 22), k.color.lightened(0.35))
	var t := Art.tex("king_" + game.enemy, "enemy")
	Fx.disc(self, Vector2(592, 131), 22, 5, INK)
	draw_texture_rect(t, Rect2(592 - t.get_width(), 86 + int(clock * 2) % 2, t.get_width() * 2, t.get_height() * 2), false)
	var x := p.position.x + 20
	for id in k.army:
		sprite(id, Vector2(x, 141), "enemy")
		var n := Battle.army_count(id, game.year)
		text("x%d" % n, Vector2(x + 10, 129))
		x += 46
	var ok := game.ready_to_fight()
	button(Rect2(448, 164, 170, 28), "전투 시작" if ok else ("성을 먼저 지으세요" if not game.has_base() else "카드를 %d장 더 쓰세요" % (game.hand.size() - Data.HAND_LIMIT)), start_battle, ok)

func _draw_top() -> void:
	draw_rect(Rect2(0, 0, 640, 23), INK)
	draw_rect(Rect2(0, 22, 640, 1), PANEL2)
	for i in game.lives: icon("heart", Vector2(12 + i * 12, 11))
	var gx := 20 + maxi(3, game.lives) * 12
	icon("coin", Vector2(gx, 11))
	text(str(game.gold), Vector2(gx + 8, 5), GOLD)
	text("%d년" % game.year, Vector2(gx + 40, 5))
	if not game.decrees.is_empty():
		icon("scroll", Vector2(gx + 84, 11))
		if Rect2(gx + 72, 0, 24, 22).has_point(mouse):
			var lines := [["왕실 칙령", GOLD]]
			for d in game.decrees: lines.append(["%s%s: %s" % [Data.DECREES[d].name, " x%d" % game.decrees[d] if game.decrees[d] > 1 else "", Data.DECREES[d].desc], PAPER])
			tip = {"at": Vector2(gx + 60, 26), "lines": lines}
	for y in range(1, Data.FINAL_YEAR + 1):
		var c := Vector2(216 + (y - 1) * 29, 11)
		if y < Data.FINAL_YEAR: draw_rect(Rect2(c.x + 9, 11, 11, 1), PANEL2)
		var kind := ""
		var label := ""
		if y in Data.BOSS_YEARS:
			kind = "skull"
			label = "왕이 직접 쳐들어옵니다"
		elif y in Data.COUNCIL_YEARS:
			kind = "scroll"
			label = "전투 뒤 왕실 회의: 칙령을 고릅니다"
		elif y in Data.SHOP_YEARS:
			kind = "bag"
			label = "전투 뒤 상인 방문: 카드를 삽니다"
		elif y in Data.LAND_YEARS:
			kind = "flag"
			label = "전투 뒤 영토가 넓어집니다"
		if y == game.year: draw_rect(Rect2(c.x - 9, 1, 18, 20), Color("6a5a9c"))
		if kind != "": icon(kind, c)
		else: draw_rect(Rect2(c.x - 2, 9, 4, 4), PAPER if y >= game.year else Color("6e6488"))
		if y < game.year: draw_rect(Rect2(c.x - 8, 2, 16, 18), Color(INK, 0.6))
		if Rect2(c.x - 12, 0, 24, 22).has_point(mouse):
			tip = {"at": Vector2(c.x - 60, 26), "lines": [["%d년" % y, GOLD], [label if label != "" else "평범한 전투", PAPER]]}

func _draw_hand() -> void:
	var n := game.hand.size()
	var gap := minf(CARD.x + 6, 520.0 / maxf(1, n))
	var x0 := 276.0 - (gap * (n - 1) + CARD.x) / 2
	var hover := -1
	if not (dragging and mouse.distance_to(press_at) > 8):
		for i in n:
			if Rect2(x0 + i * gap, HAND_Y - 8, CARD.x, CARD.y + 8).has_point(mouse): hover = i
	for i in n:
		var r := Rect2(x0 + i * gap, HAND_Y, CARD.x, CARD.y)
		hits.append({"rect": Rect2(r.position - Vector2(0, 8), r.size + Vector2(0, 8)), "call": select_card.bind(i)})
		if i != hover and i != selected: draw_card(game.hand[i], r.position)
	for i in [selected, hover]:
		if i < 0 or i >= n: continue
		var at := Vector2(x0 + i * gap, HAND_Y - 8)
		if i == selected and dragging and mouse.distance_to(press_at) > 8: at = mouse + Vector2(12, 8)  # 놓을 칸을 가리지 않게
		draw_card(game.hand[i], at, i == selected)
		if i == hover: tip = {"at": Vector2(at.x - 56, at.y - 4), "above": true, "lines": card_tip(game.hand[i])}
	button(TRASH, "버리기 +5골드", discard_selected, selected >= 0, Color("8a4a3a"))
	var hint := ""
	if selected >= 0: hint = "반짝이는 칸에 놓으세요"
	elif not game.has_base(): hint = "카드를 끌어서 칸에 놓으세요"
	elif not game.ready_to_fight(): hint = "손에 2장만 남기면 전투!"
	else: hint = "준비 완료!"
	draw_multiline_string(font, Vector2(548, 280), hint, HORIZONTAL_ALIGNMENT_CENTER, 86, 12, -1, GOLD)

func _draw_modal() -> void:
	hits.clear()
	if phase == "result":
		text_big("승리!" if result_won else "패배...", Vector2(320, 140), 4, GOLD if result_won else BAD)
		text_edge("+10골드" if result_won else "목숨을 하나 잃었습니다", Vector2(0, 172), PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)
		if wait <= 0:
			button(Rect2(270, 196, 100, 26), "계속", _after_result)
		return
	draw_rect(Rect2(0, 23, 640, 337), Color(0.08, 0.05, 0.14, 0.72))
	var title: String = {"loot": "전리품을 고르세요", "council": "왕실 회의", "shop": "떠돌이 상인", "land": "영토 확장", "end": ""}[phase]
	var sub: String = {"loot": "%s의 카드를 %d장 %s받을 수 있어요" % [Data.KINGS[game.enemy].name, picks, "더 " if not sold.is_empty() else ""], "council": "칙령 하나를 고르세요. 끝까지 이어집니다.", "shop": "가진 골드: %d" % game.gold, "land": "새 땅 세 칸이 열렸습니다.", "end": ""}[phase]
	if title != "":
		text_big(title, Vector2(320, 64), 2, GOLD)
		text_edge(sub, Vector2(0, 84), PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)
	match phase:
		"loot", "shop":
			var n := options.size()
			for i in n:
				var at := Vector2(320 - (n * 90 - 20) / 2 + i * 90, 116)
				var over := Rect2(at, CARD).has_point(mouse)
				draw_card(options[i], at - Vector2(0, 3 if over else 0), over and not sold.has(i), sold.has(i))
				hits.append({"rect": Rect2(at, CARD), "call": choose.bind(i)})
				if sold.has(i): text_edge("받음" if phase == "loot" else "구매함", at + Vector2(0, 40), GOOD, CARD.x, HORIZONTAL_ALIGNMENT_CENTER)
				if phase == "shop":
					icon("coin", at + Vector2(22, 104))
					text(str(game.price(options[i])), at + Vector2(32, 98), GOLD if game.gold >= game.price(options[i]) else BAD)
				if over: tip = {"at": Vector2(at.x - 56, 232), "lines": card_tip(options[i])}
			button(Rect2(270, 326, 100, 24), ("받지 않기" if sold.is_empty() else "그만 받기") if phase == "loot" else "떠나기", _next_event, true, Color("4b4270"))
		"council":
			for i in options.size():
				var r := Rect2(82 + i * 164, 116, 148, 96)
				var over := r.has_point(mouse)
				panel(r, PANEL2 if over else PANEL, GOLD if over else PANEL2)
				icon("scroll", Vector2(r.get_center().x, 130))
				text(Data.DECREES[options[i]].name, Vector2(r.position.x, 142), GOLD, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
				draw_multiline_string(font, Vector2(r.position.x + 8, 174), wrap_text(Data.DECREES[options[i]].desc, r.size.x - 18), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 16, 12, -1, PAPER)
				hits.append({"rect": r, "call": choose.bind(i)})
		"land":
			icon("flag", Vector2(320, 130))
			button(Rect2(270, 160, 100, 26), "좋아요", _next_event)
		"end":
			var win := game.victory
			text_big("왕국을 지켜 냈습니다!" if win else "왕국이 무너졌습니다", Vector2(320, 90), 3, GOLD if win else BAD)
			var u := Art.tex("king_" + game.king)
			draw_texture_rect(u, Rect2(320 - u.get_width() * 1.5, 122, u.get_width() * 3, u.get_height() * 3), false, Color.WHITE if win else Color("8a80a0"))
			text_edge("%s, %d년" % [Data.KINGS[game.king].name, game.year], Vector2(0, 204), PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)
			button(Rect2(200, 232, 110, 28), "다시 하기", new_run.bind(game.king))
			button(Rect2(330, 232, 110, 28), "왕 고르기", func(): phase = "title", true, Color("4b4270"))
