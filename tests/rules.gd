extends SceneTree
## 상성, 관통, 스킬트리, 고난 단계, 저장이 말한 대로 움직이는지 숫자로 확인한다.
## godot --headless --path . --script res://tests/rules.gd

var fails := 0
var count := 0

func _check(ok: bool, what: String) -> void:
	count += 1
	if not ok:
		fails += 1
		print("안 됨: ", what)

func _quiet(ok: bool, what: String) -> void:
	if not ok: _check(false, what)

func _init() -> void:
	Progress.path = ""
	# 병종 상성: 다섯 병종이 한 바퀴 돈다
	var c := "shoot"
	for i in 5: c = Data.BEATS[c]
	_check(c == "shoot" and Data.BEATS.size() == 5, "병종이 한 바퀴 돈다")
	for k in Data.CLASSES: _check(Data.versus(Data.class_of(Data.COUNTERS[k]), k) == Data.STRONG or Data.CARDS[Data.COUNTERS[k]].stats.has("hunt"), "대비 부대가 %s에 강하다" % k)
	_check(is_equal_approx(_hit("crossbow", "archer") / _hit("crossbow", "archer", true), Data.STRONG), "석궁이 궁수에게 주는 피해")
	_check(is_equal_approx(_hit("archer", "crossbow") / _hit("archer", "crossbow", true), Data.WEAK), "궁수가 석궁에게 주는 피해")
	# 방어력: 리그 오브 레전드 공식
	for q in [[0, 1.0], [50, 0.6667], [100, 0.5], [200, 0.3333], [300, 0.25], [-50, 1.3333]]: _check(absf(Data.armor_mult(q[0]) - q[1]) < 0.001, "방어력 %d" % q[0])
	_check(is_equal_approx(_armored(0.35) , 20.0 * 100 / 165), "관통 35%%면 방어력 100이 65처럼")
	# 노리는 상대: 늑대는 검병을 지나쳐 궁수에게, 창병이 있으면 창병에게
	_check(_hunts("wolf", ["swordsman", "archer"]) == "archer", "늑대는 원거리부터 노린다")
	_check(_hunts("wolf", ["fishman", "archer"]) == "fishman", "창병은 늑대를 붙잡는다")
	_check(_hunts("giantslayer", ["swordsman", "treant"]) == "treant", "거인 사냥꾼은 거인부터 노린다")
	_check(_hunts("swordsman", ["swordsman", "archer"]) == "swordsman", "검병은 가까운 적부터")
	# 첫 두 해에는 불리한 왕이 오지 않는다
	for s in 60:
		var early := Game.new()
		early.start("tide", s, 0, [])
		_quiet(Data.king_edge("tide", early.enemy) >= 0 and Data.king_edge("tide", early.enemy_after) >= 0, "처음에는 불리한 왕이 없다")
	# 테마 상성
	_check(is_equal_approx(_themed("fishman", "imp"), Data.THEME_STRONG) and is_equal_approx(_themed("imp", "fishman"), Data.THEME_WEAK), "물이 불에 강하다")
	_check(_themed("fishman", "swordsman") == 1.0, "상관없는 테마는 그대로")
	for k in Data.KINGS:
		for o in Data.KINGS[k].beats: _check(not Data.KINGS[o].beats.has(k) and Data.theme_why(o, k) != "", "%s와 %s의 상성" % [k, o])
	# 관통: 한 줄로 선 궁수는 모두 맞고 옆에 선 궁수는 맞지 않는다
	var b := Battle.new()
	b.castle = Battle.U.new()
	var shooter := b.make(0, "crossbow", 1, {"hit": [[Data.CARDS.crossbow.effects[0], 1]]})
	shooter.pos = Vector2(100, 200)
	shooter.crit = 0
	b._add(shooter)
	var line := []
	for i in 4:
		var u := b.make(1, "archer", 1, {})
		u.maxhp = 999
		u.hp = 999
		u.pos = Vector2(180 + i * 25, 200) if i < 3 else Vector2(200, 240)
		b._add(u)
		line.append(u)
	b.strike(shooter, line[0], line[0].pos, 20.0)
	_check(line[0].hp < 999 and line[1].hp < 999 and line[2].hp < 999, "관통이 한 줄을 모두 맞힌다")
	_check(line[3].hp == 999, "줄 밖의 적은 맞지 않는다")
	# 스킬: 병사의 능력치와 왕국에 실제로 들어간다
	var plain := _run(0, [])
	var strong := _run(0, ["root", "might1", "crit1", "vigor1", "guard1", "gold1", "life1"])
	var p := _soldier(plain)
	var s := _soldier(strong)
	_check(is_equal_approx(s.atk / p.atk, 1.05), "날 선 칼 공격력")
	_check(is_equal_approx(s.maxhp / p.maxhp, 1.06), "튼튼한 몸 체력")
	_check(is_equal_approx(s.armor - p.armor, 5.0), "두꺼운 가죽 방어력")
	_check(is_equal_approx(s.crit - p.crit, 0.04), "급소 찌르기 치명타")
	_check(strong.gold - plain.gold == 6 and strong.lives == 4, "골드와 목숨 스킬")
	_check(strong.castle_health() > plain.castle_health(), "성 체력 스킬")
	# 고난 단계
	var last := 0.0
	for t in Data.TRIALS.size():
		var g := _run(t, [])
		_check(g.enemy_mult() > last, "고난 %d단계의 적이 더 세다" % t)
		last = g.enemy_mult()
	_check(_run(5, []).lives == 2 and _run(2, []).price("tax") > plain.price("tax"), "고난 단계의 목숨과 상점 값")
	# 상점: 살 때마다 두 배, 새로고침은 30 60 90
	var shop := _run(0, [])
	shop.gold = 1000
	shop.queue.assign([{"t": "shop", "options": ["farm", "tax", "archer"], "sold": [], "from": [["steel"], "common", 0.0, []]}])
	_check(shop.price("farm") == 12 and shop.buy(0) and shop.price("tax") == 24 and shop.buy(1) and shop.price("archer") == 48, "살 때마다 값이 두 배")
	var paid := []
	for i in 3:
		var had := shop.gold
		shop.reroll()
		paid.append(had - shop.gold)
	_check(paid == [30, 60, 90], "새로고침 30 60 90")
	_check(shop.queue[0].sold.is_empty() and shop.price("farm") == 48, "새로고침해도 오른 값은 그대로")
	shop.gold = 100
	_check(not shop.reroll() and shop.gold == 100, "골드가 모자라면 새로고침 불가")
	# 이벤트: 기본은 이득만, 작은 위험은 가끔, 큰 위험은 드물게
	var seen := {"": 0, "small": 0, "big": 0}
	var ev := _run(0, [])
	for i in 10000:
		var list: Array = ev.event_step(Data.EVENTS.keys()[i % Data.EVENTS.size()]).choices
		_quiet(not list[0].has("risk") and not list[1].has("risk") and list.size() <= 3, "기본 선택지 두 개는 이득만")
		seen[list[2].risk if list.size() > 2 else ""] += 1
	print("위험 선택지: 없음 %d%%, 작은 위험 %d%%, 큰 위험 %d%%" % [seen[""] / 100, seen.small / 100, seen.big / 100])
	_check(absf(seen.small / 10000.0 - Data.SMALL_RISK) < 0.02 and absf(seen.big / 10000.0 - Data.BIG_RISK) < 0.01, "위험 선택지 확률")
	# 전설은 마지막 해에도 드물다
	var rare := _run(0, [])
	for y in [1, 20]:
		rare.year = y
		var hits := 0
		for i in 20000: if rare.roll_rarity() == 3: hits += 1
		print("전설 확률 %d년: %.1f%%" % [y, hits / 200.0])
		_check(hits < 500, "%d년 전설 확률 2.5%% 아래" % y)
	# 점수와 저장
	Progress.path = "user://test_progress.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	Progress.restore()
	_check(not Progress.buy("root"), "점수가 없으면 배울 수 없다")
	plain.kings_beaten = 3
	plain.victory = true
	Progress.finish(plain)
	_check(Progress.points == 5 and Progress.top_trial == 1, "완주하면 5점과 다음 단계")
	_check(not Progress.buy("crit1") and Progress.buy("root") and Progress.buy("might1") and Progress.buy("crit1"), "아래 가지부터 배운다")
	Progress.restore()
	_check(Progress.points == 2 and Progress.owned == ["root", "might1", "crit1"] and Progress.top_trial == 1, "껐다 켜도 남는다")
	Progress.reset()
	_check(Progress.points == 5 and Progress.owned.is_empty(), "다시 찍기")
	var f := FileAccess.open(Progress.path, FileAccess.WRITE)
	f.store_string("{깨진 파일")
	f.close()
	Progress.restore()
	_check(Progress.points == 0 and FileAccess.file_exists(Progress.path + ".broken"), "깨진 저장 파일은 따로 남긴다")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path + ".broken"))
	Progress.path = ""
	print("RULES 검사 %d개, 실패 %d개" % [count, fails])
	quit(1 if fails > 0 else 0)

func _hit(a: String, d: String, neutral: bool = false) -> float:
	var b := Battle.new()
	var x := b.make(0, a, 1, {})
	var y := b.make(1, d, 1, {})
	x.theme = ""
	if neutral: x.kind = ""
	y.hp = 999
	b.damage(x, y, 20.0)
	return 999 - y.hp

## 첫 번째 적은 20, 두 번째 적은 120 떨어져 있을 때 누구를 고르는지
func _hunts(id: String, foes: Array) -> String:
	var b := Battle.new()
	for i in foes.size():
		var o := b.make(1, foes[i], 1, {})
		o.pos = Vector2(220 + 100 * i, 200)
		b._add(o)
	var u := b.make(0, id, 1, {})
	u.pos = Vector2(200, 200)
	return b.find_target(u).id

func _armored(pen: float) -> float:
	var b := Battle.new()
	var x := Battle.U.new()
	var y := Battle.U.new()
	x.pen = pen
	y.side = 1
	y.armor = 100
	y.hp = 999
	b.damage(x, y, 20.0)
	return 999 - y.hp

func _themed(a: String, d: String) -> float:
	var b := Battle.new()
	var x := b.make(0, a, 1, {})
	var y := b.make(1, d, 1, {})
	x.kind = ""
	x.pen = 0
	y.armor = 0
	y.hp = 999
	b.damage(x, y, 20.0)
	return (999 - y.hp) / 20.0

func _run(trial: int, skills: Array) -> Game:
	var g := Game.new()
	g.start("steel", 7, trial, skills)
	g.queue.clear()
	g.play(0, 6)
	g.play(0, 7)
	return g

func _soldier(g: Game) -> Battle.U:
	return g.make_battle().sides[0][0]
