extends SceneTree
## 병력 카드끼리 1대1로 붙여 너무 센 카드와 천적을 찾는다. 테마 상성은 끄고 병종과 행동만 본다.
## godot --headless --path . --script res://tests/duel.gd -- <맡을 몫> <전체 몫> [한 쌍의 판 수]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var part := int(a[0])
	var parts := int(a[1])
	var rounds := int(a[2]) if a.size() > 2 else 4
	var ids: Array = Data.CARDS.keys().filter(func(id): return Data.CARDS[id].type == "troop" and Data.CARDS[id].king != "mine")
	for i in ids.size():
		if i % parts != part: continue
		var line := []
		for foe in ids:
			if foe == ids[i]: continue
			var points := 0.0
			for r in rounds: points += _fight(ids[i], foe, r)
			line.append("%s=%d" % [foe, roundi(points * 100 / rounds)])
		print("VS %s %s %s" % [ids[i], Data.CARDS[ids[i]].rarity, " ".join(line)])
	quit()

## 이기면 1, 비기면 0.5. 양쪽 모두 2레벨 두 칸, 앞줄에 같은 검병을 세워 뒷줄을 노리는 행동도 드러나게 한다
func _fight(x: String, y: String, r: int) -> float:
	var b := Battle.new()
	b.rng.seed = r * 91 + 7
	b.castle_pos = Vector2(-9999, -9999)
	b.castle_hp = 1e9
	for side in 2:
		_line(b, side, "swordsman", 6, 0.0)
		var id: String = [x, y][side]
		_line(b, side, id, int(Data.stat(id, "count", 2)) * 2, 40.0 if Data.stat(id, "range", 1) > 40 else 16.0)
	while not b.over and b.time < 60 and b.alive[0] > 0:
		b.step(1.0 / 30.0)
		b.events.clear()
	if b.alive[0] > 0 and b.alive[1] > 0: return 0.5
	return 1.0 if b.alive[0] > 0 else 0.0

func _line(b: Battle, side: int, id: String, n: int, back: float) -> void:
	var fx := {}
	for e in Data.CARDS[id].effects: b._attach(fx, e, 2, "self", [], Vector2.ZERO)
	for k in n:
		var u := b.make(side, id, 2, fx)
		u.theme = ""
		u.pos = Vector2(320 + (60 + back) * (-1 if side == 0 else 1), 200 + b.rng.randf_range(-60, 60))
		b._add(u)
