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

func _init() -> void:
	Progress.path = ""
	# 병종 상성: 다섯 병종이 한 바퀴 돈다
	var c := "shoot"
	for i in 5: c = Data.BEATS[c]
	_check(c == "shoot" and Data.BEATS.size() == 5, "병종이 한 바퀴 돈다")
	for k in Data.CLASSES: _check(Data.versus(Data.class_of(Data.COUNTERS[k]), k) == Data.STRONG, "대비 부대가 %s에 강하다" % k)
	_check(is_equal_approx(_hit("crossbow", "archer") / _hit("crossbow", "archer", true), Data.STRONG), "석궁이 궁수에게 주는 피해")
	_check(is_equal_approx(_hit("archer", "crossbow") / _hit("archer", "crossbow", true), Data.WEAK), "궁수가 석궁에게 주는 피해")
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
	_check(strong.gold - plain.gold == 12 and strong.lives == 4, "골드와 목숨 스킬")
	_check(strong.castle_health() > plain.castle_health(), "성 체력 스킬")
	# 고난 단계
	var last := 0.0
	for t in Data.TRIALS.size():
		var g := _run(t, [])
		_check(g.enemy_mult() > last, "고난 %d단계의 적이 더 세다" % t)
		last = g.enemy_mult()
	_check(_run(5, []).lives == 2 and _run(2, []).price("tax") > plain.price("tax"), "고난 단계의 목숨과 상점 값")
	# 점수와 저장
	Progress.path = "user://test_progress.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	Progress.restore()
	_check(not Progress.buy("root"), "점수가 없으면 배울 수 없다")
	plain.kings_beaten = 3
	plain.victory = true
	_check(Progress.finish(plain) and Progress.points == 5 and Progress.top_trial == 1, "완주하면 5점과 다음 단계")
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
	if neutral: x.kind = ""
	y.hp = 999
	b.damage(x, y, 20.0)
	return 999 - y.hp

func _run(trial: int, skills: Array) -> Game:
	var g := Game.new()
	g.start("steel", 7, trial, skills)
	g.queue.clear()
	g.play(0, 6)
	g.play(0, 7)
	return g

func _soldier(g: Game) -> Battle.U:
	return g.make_battle().sides[0][0]
