extends SceneTree
## 카드와 이벤트 JSON이 정해진 형식에 맞는지 검사한다. 카드를 고친 뒤 돌려 보면 된다.
## godot --headless --path . --script res://tests/check_cards.gd

var bad := 0

func _init() -> void:
	for e in Data.errors: _fail(e)
	for id in Data.CARDS:
		var c: Dictionary = Data.CARDS[id]
		if not c.rarity in Data.RARITIES: _fail("%s: 등급 %s 은 없습니다" % [id, c.rarity])
		if not c.type in Data.TYPES: _fail("%s: 종류 %s 는 없습니다" % [id, c.type])
		if Data.is_fighter(id):
			for k in ["atk", "cd", "range"] + (["count", "hp", "speed"] if c.type == "troop" else []):
				if not c.get("stats", {}).has(k): _fail("%s: stats에 %s 이 없습니다" % [id, k])
		if c.type in ["enchant", "tome", "building"] and c.effects.is_empty(): _fail("%s: 효과가 없습니다" % id)
		_effects(id, c.effects, true)
	for id in Data.CARDS:
		var hunt: String = Data.CARDS[id].get("stats", {}).get("hunt", "")
		if hunt != "" and not Data.HUNTS.has(hunt): _fail("카드 %s: hunt는 %s 중 하나여야 합니다" % [id, ", ".join(Data.HUNTS.keys())])
	for k in Data.KINGS:
		for id in Data.KINGS[k].start + Data.KINGS[k].army:
			if not Data.CARDS.has(id): _fail("왕 %s: 카드 %s 가 없습니다" % [k, id])
		if not Data.KINGS[k].has("base"): _fail("왕 %s: 성 카드가 없습니다" % k)
	for id in Data.EVENTS:
		var said := []
		for ch in Data.EVENTS[id].choices:
			var t: String = str(ch.get("cost", 0)) + ch.get("good", "") + ch.get("note", ", ".join(Effects.describe_all(ch.effects)))
			if said.has(t): _fail("이벤트 %s: 선택지 설명이 똑같습니다: %s" % [id, t])
			said.append(t)
			_risk("이벤트 " + id, ch)
		for ch in Data.EVENTS[id].choices: _effects("이벤트 " + id, ch.effects, false)
	for id in Data.EVENTS:
		var safe: Array = Data.EVENTS[id].choices.filter(func(c): return not c.has("risk"))
		if safe.size() != 2: _fail("이벤트 %s: 이득만 있는 선택지는 2개여야 합니다 (지금 %d개)" % [id, safe.size()])
		if not safe.any(func(c): return c.get("cost", 0) == 0): _fail("이벤트 %s: 공짜 선택지가 하나는 있어야 합니다" % id)
	for ch in Data.RISKS:
		if not ch.has("risk"): _fail("risks.json: \"%s\"에 risk가 없습니다" % ch.label)
		_risk("risks.json", ch)
		_effects("risks.json", ch.effects, false)
	for id in Data.DECREES: _effects("칙령 " + id, Data.DECREES[id].effects, true)
	for id in Data.SKILLS:
		_effects("스킬 " + id, Data.SKILLS[id].effects, true)
		var s: Dictionary = Data.SKILLS[id]
		for p in s.get("links", []):
			if not Data.SKILLS.has(p): _fail("스킬 %s: 이어진 스킬 %s 가 없습니다" % [id, p])
		if id != "root" and s.get("links", []).is_empty(): _fail("스킬 %s: 이어진 스킬이 없습니다" % id)
		if s.size != "small" and not Art.has_icon(s.get("icon", "")): _fail("스킬 %s: 그림이 없습니다" % id)
		if (s.size in ["high", "key"]) != s.has("special"): _fail("스킬 %s: 고급과 핵심 스킬에만 special이 필요합니다" % id)
		if s.size == "key" and not s.effects.any(func(e): return e.value < 0): _fail("스킬 %s: 핵심 스킬에는 손해도 있어야 합니다" % id)
	if not Progress._joined(Data.SKILLS.keys()): _fail("스킬트리가 모두 이어져 있지 않습니다")
	for k in Data.KINGS:
		if Data.KINGS[k].get("beats", {}).size() != Data.beaten_by(k).size(): _fail("왕 %s: 강한 상대와 약한 상대의 수가 다릅니다" % k)
	for id in Data.CARDS:
		var cls := Data.class_of(id)
		if cls != "" and not Data.CLASSES.has(cls): _fail("%s: 병종 %s 은 없습니다" % [id, cls])
	print("CARDS 카드 %d장, 왕 %d명, 이벤트 %d개, 칙령 %d개, 문제 %d개" % [Data.CARDS.size(), Data.KINGS.size(), Data.EVENTS.size(), Data.DECREES.size(), bad])
	quit(1 if bad > 0 else 0)

func _effects(owner: String, list: Array, need_when: bool) -> void:
	var known := []
	for m in (Effects as GDScript).get_script_method_list(): known.append(m.name)
	for e in list:
		if not Effects.INFO.has(e.do):
			_fail("%s: 효과 %s 는 없습니다" % [owner, e.do])
			continue
		if not known.has("do_" + e.do): _fail("효과 %s 의 함수 do_%s 가 없습니다" % [e.do, e.do])
		if need_when and not Effects.WHEN.has(e.get("when", "")): _fail("%s: when %s 은 없습니다" % [owner, e.get("when", "(빈칸)")])
		if e.get("when", "") in ["timer", "castle_timer"] and not e.has("every"): _fail("%s: every(초)가 필요합니다" % owner)
		if e.has("card") and not Data.CARDS.has(e.card): _fail("%s: 카드 %s 가 없습니다" % [owner, e.card])
		if Effects.describe(e).contains("{"): _fail("%s: 설명을 만들 수 없습니다" % owner)
		for k in ["effects", "win", "lose"]:
			if e.has(k): _effects(owner, e[k], false)

func _risk(owner: String, ch: Dictionary) -> void:
	if ch.has("risk"):
		if not ch.risk in ["small", "big"]: _fail("%s: \"%s\"의 risk는 small이나 big이어야 합니다" % [owner, ch.label])
		if not ch.has("good") or not ch.has("bad"): _fail("%s: \"%s\"는 good과 bad를 모두 적어야 합니다" % [owner, ch.label])
	elif _hurts(ch.effects): _fail("%s: \"%s\"는 손해가 있으니 risk를 적어야 합니다" % [owner, ch.label])

## 손해가 있는 선택지인지
func _hurts(list: Array) -> bool:
	return list.any(func(e): return e.do in ["enemy_power", "enemy_forever", "bounty", "gamble"] or (e.get("value", 0) is float and e.value < 0))

func _fail(s: String) -> void:
	bad += 1
	print("문제: ", s)
