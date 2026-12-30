class_name Effects
## 카드, 칙령, 이벤트가 함께 쓰는 효과 모음.
##
## 새 효과를 추가하는 법
##  1. INFO에 한 줄을 넣는다. (어디에 쓰는지, 설명 글, 숫자 표시 방법)
##  2. 아래에 같은 이름의 함수 do_<이름>(c: Ctx) 를 만든다.
## 그러면 JSON에서 {"when": ..., "do": "<이름>", "value": ...} 로 바로 쓸 수 있고, 설명도 자동으로 붙는다.

class Ctx:
	var e: Dictionary = {}
	var v := 0.0             # 레벨에 맞는 value
	var lvl := 1
	var game: Game = null    # 왕국 효과일 때
	var plot := -1           # 왕국 효과의 대상 칸
	var source := -1         # 효과를 낸 칸
	var battle: Battle = null
	var unit: Battle.U = null    # 효과를 가진 병사나 탑
	var target: Battle.U = null  # 맞은 적, 쓰러뜨린 적
	var dmg := 0.0
	var pos := Vector2.ZERO
	var side := 0

## kind: kingdom = 왕국에서 바로 일어남, unit = 병사와 탑이 전투 중에 가짐, battle = 전투에 한 번 또는 성이 일으킴
## fmt: pct 25%, num 3, sec 1.5초, none
## needs: 대상 칸 조건 (troop 병력만, fighter 싸우는 칸, any 아무 카드, level 레벨을 올릴 수 있는 칸, movable 성이 아닌 칸)
const INFO := {
	# 왕국: 칸을 고치는 효과
	"atk": {"kind": "kingdom", "needs": "fighter", "text": "공격력 {v}", "fmt": "pct"},
	"hp": {"kind": "kingdom", "needs": "troop", "text": "체력 {v}", "fmt": "pct"},
	"haste": {"kind": "kingdom", "needs": "fighter", "text": "공격 속도 {v}", "fmt": "pct"},
	"armor": {"kind": "kingdom", "needs": "troop", "text": "방어력 {v}", "fmt": "num"},
	"count": {"kind": "kingdom", "needs": "troop", "text": "병사 {v}", "fmt": "num"},
	"level": {"kind": "kingdom", "needs": "level", "text": "레벨 {v}", "fmt": "num"},
	"destroy": {"kind": "kingdom", "needs": "movable", "text": "없앱니다", "fmt": "none"},
	"copy": {"kind": "kingdom", "needs": "movable", "text": "카드를 한 장 복사해 손에 넣습니다", "fmt": "none"},
	# 왕국: 칸이 필요 없는 효과
	"gold": {"kind": "both", "text": "골드 {v}", "fmt": "num"},
	"life": {"kind": "kingdom", "text": "목숨 {v}", "fmt": "num"},
	"income": {"kind": "kingdom", "text": "해마다 골드 {v}", "fmt": "num"},
	"luck": {"kind": "kingdom", "text": "높은 등급이 더 잘 나옵니다", "fmt": "none"},
	"draw": {"kind": "kingdom", "text": "내 왕의 카드 {n}장", "fmt": "num"},
	"pick": {"kind": "kingdom", "text": "{kinds} {n}장 중 하나를 고릅니다", "fmt": "num"},
	"unlock": {"kind": "kingdom", "text": "잠긴 땅 {n}칸을 엽니다", "fmt": "num"},
	"troop_count": {"kind": "kingdom", "text": "모든 칸의 병사 수 {v}", "fmt": "pct"},
	"meteor": {"kind": "kingdom", "text": "다음 전투에 운석 {n}개가 떨어집니다", "fmt": "num"},
	"freeze_next": {"kind": "kingdom", "text": "다음 전투에서 적이 {n}초 동안 얼어붙습니다", "fmt": "num"},
	"harvest": {"kind": "kingdom", "text": "건물의 매년 효과가 바로 한 번 더 일어납니다", "fmt": "none"},
	"yearly_bonus": {"kind": "kingdom", "text": "건물의 매년 효과가 두 배가 됩니다", "fmt": "none"},
	"loot_bonus": {"kind": "kingdom", "text": "승리하면 전리품을 한 장 더 받습니다", "fmt": "none"},
	"discount": {"kind": "kingdom", "text": "상점 값 -{n}", "fmt": "pct"},
	"more_options": {"kind": "kingdom", "text": "전리품을 {n}장 더 보여 줌", "fmt": "num"},
	"enemy_power": {"kind": "kingdom", "text": "다음 전투의 적 {v}", "fmt": "pct"},
	"enemy_forever": {"kind": "kingdom", "text": "모든 적 {v}", "fmt": "pct"},
	"castle_forever": {"kind": "kingdom", "text": "성 체력 {v}", "fmt": "pct"},
	"bounty": {"kind": "kingdom", "text": "강해진 적을 이기면 보상을 받습니다", "fmt": "none"},
	"gamble": {"kind": "kingdom", "text": "성공 확률 {n}", "fmt": "pct"},
	"later": {"kind": "kingdom", "text": "몇 년 뒤에 이루어집니다", "fmt": "none"},
	# 전투: 병사와 탑이 갖는 효과
	"poison": {"kind": "unit", "text": "독 (공격력의 {n})", "fmt": "pct"},
	"slow": {"kind": "unit", "text": "{n} 동안 느리게", "fmt": "sec"},
	"freeze": {"kind": "unit", "text": "{n} 확률로 얼림", "fmt": "pct"},
	"leech": {"kind": "unit", "text": "피해의 {n}만큼 회복", "fmt": "pct"},
	"repair": {"kind": "unit", "text": "피해의 {n}만큼 성을 수리", "fmt": "pct"},
	"splash": {"kind": "unit", "text": "주변까지 피해", "fmt": "none"},
	"chain": {"kind": "unit", "text": "다른 적 {n}명에게 번개가 튐", "fmt": "num"},
	"crit": {"kind": "unit", "text": "치명타 확률 +{n} (피해 2배)", "fmt": "pct"},
	"execute": {"kind": "unit", "text": "체력이 {n} 아래인 적을 처형", "fmt": "pct"},
	"sunder": {"kind": "unit", "text": "적 방어력 {n} 깎기", "fmt": "num"},
	"knock": {"kind": "unit", "text": "적을 {n}만큼 밀어냄", "fmt": "num"},
	"pierce": {"kind": "unit", "text": "뒤에 선 적까지 꿰뚫음 (피해의 {n})", "fmt": "pct"},
	"might": {"kind": "unit", "text": "공격력 {v}", "fmt": "pct"},
	"vigor": {"kind": "unit", "text": "체력 {v}", "fmt": "pct"},
	"swift": {"kind": "unit", "text": "공격 속도 {v}", "fmt": "pct"},
	"guard": {"kind": "unit", "text": "방어력 {v}", "fmt": "num"},
	"crit_power": {"kind": "unit", "text": "치명타 피해 {v}", "fmt": "pct"},
	"thorns": {"kind": "unit", "text": "맞은 근접 피해의 {n}를 되돌려 줌", "fmt": "pct"},
	"gold_might": {"kind": "unit", "text": "가진 골드 10마다 공격력 {v} (최대 +75%)", "fmt": "pct"},
	"shield": {"kind": "unit", "text": "체력의 {n}만큼 보호막", "fmt": "pct"},
	"heal_self": {"kind": "unit", "text": "체력 {n} 회복", "fmt": "pct"},
	"heal_all": {"kind": "unit", "text": "모든 아군의 체력 {n} 회복", "fmt": "pct"},
	"spores": {"kind": "unit", "text": "주변에 독 포자", "fmt": "none"},
	"explode": {"kind": "unit", "text": "폭발 (공격력의 {n})", "fmt": "pct"},
	"revive": {"kind": "unit", "text": "{n} 확률로 해골병이 되어 부활", "fmt": "pct"},
	"rebirth": {"kind": "unit", "text": "체력 {n}로 한 번 되살아남", "fmt": "pct"},
	"raise": {"kind": "unit", "text": "{n} 확률로 해골병을 일으킴", "fmt": "pct"},
	"summon": {"kind": "battle", "text": "{card} {n}명을 부름", "fmt": "num"},
	# 전투: 전장 전체
	"castle_hp": {"kind": "battle", "text": "성 체력 {v}", "fmt": "pct"},
	"freeze_all": {"kind": "battle", "text": "모든 적을 {n} 동안 얼림", "fmt": "sec"},
	"slow_all": {"kind": "battle", "text": "모든 적을 {n} 동안 느리게", "fmt": "sec"},
	"knock_all": {"kind": "battle", "text": "파도가 모든 적을 {n}만큼 밀어냄", "fmt": "num"},
	"strike": {"kind": "battle", "text": "무작위 적에게 벼락 (성 공격력의 {n})", "fmt": "pct"},
}

const WHEN := {
	"play": "", "year": "매년 ", "battle_start": "전투 시작: ", "hit": "공격할 때 ", "kill": "처치하면 ",
	"death": "쓰러질 때 ", "any_kill": "적이 쓰러지면 ", "timer": "{every}초마다 ", "castle_timer": "{every}초마다 ",
}
const TO := {
	"target": "이 칸의 ", "neighbors": "옆 칸 ", "all": "모든 칸 ", "random": "무작위 {targets}칸 ", "self": "",
}

## "only"에 적은 대상에게만 듣는다: 병종 이름, troop 병사, tower 탑과 성, 앞에 !를 붙이면 그 병종이 아닌 병사
const ONLY := {"shoot": "사격", "foot": "보병", "rider": "돌격", "mage": "마법", "heavy": "중장"}

static func fits(e: Dictionary, id: String) -> bool:
	if not e.has("only"): return true
	var troop: bool = Data.CARDS[id].type == "troop"
	for o: String in (e.only if e.only is Array else [e.only]):
		if o == "troop" and troop or o == "tower" and not troop: return true
		if troop and (Data.class_of(id) == o or (o.begins_with("!") and Data.class_of(id) != o.substr(1))): return true
	return false

static func _only_text(e: Dictionary) -> String:
	if e.only is Array: return "과 ".join(e.only.map(func(o): return ONLY[o])) + " 병사 "
	if e.only == "troop": return "모든 병사 "
	if e.only == "tower": return "탑과 성 "
	return ONLY[e.only.substr(1)] + "이 아닌 병사 " if e.only.begins_with("!") else ONLY[e.only] + " 병사 "

static func value_of(e: Dictionary, lvl: int) -> float:
	var v = e.get("value", 0)
	return float(v[clampi(lvl - 1, 0, v.size() - 1)]) if v is Array else float(v)

static func describe(e: Dictionary, lvl: int = 1) -> String:
	var info: Dictionary = INFO.get(e.do, {"text": e.do, "fmt": "none"})
	var v := value_of(e, lvl)
	var n := ""
	match info.fmt:
		"pct": n = "%d%%" % roundi(absf(v) * 100)
		"sec": n = "%s초" % str(snappedf(v, 0.1)).trim_suffix(".0")
		_: n = str(snappedf(absf(v), 0.1)).trim_suffix(".0")
	# 처치하면 골드처럼 1보다 작은 값은 확률로 읽는다
	if e.do == "gold" and v > 0 and v < 1: return WHEN[e.get("when", "play")] + "%d%% 확률로 골드 +1" % roundi(v * 100)
	var signed := ("-" if v < 0 else "+") + n
	var to: String = TO.get(e.get("to", "self"), "")
	if info.kind == "battle" or e.do in ["heal_all"]: to = ""
	if e.has("only"): to = _only_text(e)
	if e.do == "destroy" or e.do == "copy": to = "이 칸을 " if e.do == "destroy" else "이 칸의 "
	var out: String = WHEN.get(e.get("when", "play"), "") + to + info.text
	out = out.replace("{v}", signed).replace("{n}", n).replace("{every}", str(e.get("every", 1)).trim_suffix(".0")).replace("{targets}", str(int(e.get("targets", 1))))
	if e.has("card"): out = out.replace("{card}", Data.CARDS[e.card].name)
	if e.do == "pick":
		var kinds: Array = e.get("types", []).map(func(t): return Data.TYPE_NAMES[t])
		out = out.replace("{kinds}", " 또는 ".join(kinds) + " 카드" if not kinds.is_empty() else "카드")
		if int(e.get("luck", 0)) > 0: out = "등급이 훨씬 잘 나오는 " + out
	if e.do == "pick" and e.has("rarity"): out = "%s 이상 " % Data.RARITY_NAMES[e.rarity] + out
	return out

static func crit_of(list: Array, lvl: int) -> float:
	var sum := 0.0
	for e in list:
		if e.do == "crit" and e.get("when", "") == "hit" and e.get("to", "self") == "self": sum += value_of(e, lvl)
	return sum

static func describe_all(list: Array, lvl: int = 1) -> Array:
	return list.map(func(e): return describe(e, lvl))

static var _calls := {}

static func fire(c: Ctx) -> void:
	c.v = value_of(c.e, c.lvl)
	var id: String = c.e.do
	if not _calls.has(id): _calls[id] = Callable(Effects, "do_" + id)
	_calls[id].call(c)

# ---------------------------------------------------------------- 왕국 효과

static func accepts(e: Dictionary, p) -> bool:
	var needs: String = INFO[e.do].get("needs", "")
	if needs == "": return true
	if p == null: return false
	match needs:
		"troop": return Data.CARDS[p.id].type == "troop"
		"fighter": return Data.is_fighter(p.id)
		"level": return p.lvl < Data.MAX_LEVEL if value_of(e, 1) > 0 else p.lvl > 1
		"movable": return Data.CARDS[p.id].type != "base"
	return true

## 효과 목록을 왕국에서 실행한다. 전투용 효과는 to가 all이면 영구 효과로 남는다.
static func run_kingdom(game: Game, list: Array, plot: int, lvl: int = 1, mult: int = 1) -> void:
	for e: Dictionary in list:
		var kind: String = INFO[e.do].kind
		if not (kind in ["kingdom", "both"]) or not (e.get("when", "play") in ["play", "year"]):
			if e.get("to", "") == "all": game.global_fx.append(e)
			continue
		var targets := []
		if INFO[e.do].has("needs"):
			match e.get("to", "target"):
				"target", "self": targets = [plot]
				"neighbors": targets = game.neighbor_indices(plot)
				"all": targets = range(game.plots.size())
				"random":
					targets = range(game.plots.size()).filter(func(i): return accepts(e, game.plots[i]))
					game.shuffle(targets)
					targets = targets.slice(0, int(e.get("targets", 1)))
			targets = targets.filter(func(i): return i >= 0 and accepts(e, game.plots[i]))
		else: targets = [plot]
		for t in targets:
			var c := Ctx.new()
			c.e = e
			c.lvl = lvl
			c.game = game
			c.plot = t
			c.source = plot
			for i in mult: fire(c)
			if INFO[e.do].has("needs") and not game.changed.has(t): game.changed.append(t)

static func do_atk(c: Ctx) -> void: c.game.plots[c.plot].atk += c.v
static func do_hp(c: Ctx) -> void: c.game.plots[c.plot].hp = maxf(0.3, c.game.plots[c.plot].hp + c.v)
static func do_armor(c: Ctx) -> void: c.game.plots[c.plot].armor += c.v
static func do_haste(c: Ctx) -> void: c.game.plots[c.plot].haste += c.v
static func do_level(c: Ctx) -> void: c.game.plots[c.plot].lvl = clampi(c.game.plots[c.plot].lvl + int(c.v), 1, Data.MAX_LEVEL)
static func do_destroy(c: Ctx) -> void: c.game.plots[c.plot] = null
static func do_copy(c: Ctx) -> void: c.game.hand.append(c.game.plots[c.plot].id)
static func do_count(c: Ctx) -> void:
	var p = c.game.plots[c.plot]
	# 거대한 병사는 천천히 늘어난다
	var add := c.v
	var base := Data.stat(p.id, "count", 1)
	if base <= 3 and Data.stat(p.id, "hp", 1) >= 200 and add > 0: add = add * 0.25
	p.count_f = maxf(1.0 - Data.stat(p.id, "count", p.lvl), p.get("count_f", 0.0) + add)
	p.count = floori(p.count_f + 0.001)

static func do_gold(c: Ctx) -> void:
	if c.game != null: c.game.gold = maxi(0, c.game.gold + int(c.v))
	elif c.side == 0 and c.battle.rng.randf() < c.v: c.battle.gold_found += 1
static func do_life(c: Ctx) -> void: c.game.lives += int(c.v)
static func do_income(c: Ctx) -> void: c.game.income += int(c.v)
static func do_luck(c: Ctx) -> void: c.game.luck += c.v * 1.5
static func do_draw(c: Ctx) -> void:
	for i in int(c.v): c.game.hand.append(c.game.roll_card([c.game.king], c.e.get("rarity", "common")))
static func do_pick(c: Ctx) -> void:
	var from := [Data.KINGS.keys() + ["neutral"], c.e.get("rarity", "common"), c.e.get("luck", 0), c.e.get("types", [])]
	var options := c.game.roll_options(int(c.v), from[0], from[1], from[2], from[3])
	c.game.queue.append({"t": "pick", "options": options, "from": from, "count": 1, "title": "카드를 고르세요"})
static func do_unlock(c: Ctx) -> void:
	c.game.queue.append({"t": "unlock", "n": int(c.v)})
static func do_meteor(c: Ctx) -> void: c.game.meteors += int(c.v)
static func do_freeze_next(c: Ctx) -> void: c.game.freeze_next += c.v
static func do_harvest(c: Ctx) -> void: c.game.yearly_growth()
static func do_yearly_bonus(c: Ctx) -> void: c.game.yearly_mult += int(c.v)
static func do_loot_bonus(c: Ctx) -> void: c.game.loot_count += int(c.v)
static func do_discount(c: Ctx) -> void: c.game.discount += c.v
static func do_more_options(c: Ctx) -> void: c.game.extra_options += int(c.v)
static func do_enemy_power(c: Ctx) -> void: c.game.enemy_next += c.v
static func do_enemy_forever(c: Ctx) -> void: c.game.enemy_all += c.v
static func do_castle_forever(c: Ctx) -> void: c.game.castle_bonus += c.v
static func do_bounty(c: Ctx) -> void:
	c.game.enemy_next += c.v
	c.game.bounty.append_array(c.e.effects)
static func do_gamble(c: Ctx) -> void:
	var win := c.game.rng.randf() < c.v
	c.game.message = "성공했습니다!" if win else "실패했습니다..."
	run_kingdom(c.game, c.e.win if win else c.e.lose, -1)
static func do_later(c: Ctx) -> void:
	c.game.later.append({"year": c.game.year + int(c.e.years), "effects": c.e.effects})

# ---------------------------------------------------------------- 전투 효과

static func do_poison(c: Ctx) -> void:
	c.target.dot = maxf(c.target.dot, c.unit.atk * c.v / 3.0)
	c.target.dot_t = 3.0
static func do_slow(c: Ctx) -> void: c.target.slow_t = maxf(c.target.slow_t, c.v)
static func do_freeze(c: Ctx) -> void:
	if c.battle.rng.randf() < c.v * (0.3 if c.target.boss else 1.0): c.battle.freeze(c.target, 1.4)
static func do_leech(c: Ctx) -> void: c.unit.hp = minf(c.unit.maxhp, c.unit.hp + c.dmg * c.v)
static func do_repair(c: Ctx) -> void: c.battle.heal_castle(c.dmg * c.v, c.side)
static func do_splash(c: Ctx) -> void:
	c.battle.events.append({"t": "explode" if c.v >= 20 else "burn", "pos": c.pos, "r": c.v, "kind": c.unit.shot})
	c.battle.blast(c.unit, c.pos, c.v, c.dmg * 0.6, c.target)
static func do_chain(c: Ctx) -> void:
	var from := c.pos
	var seen := [c.target]
	for i in int(c.v):
		var next := c.battle.nearest_from(from, c.side, 70.0, seen)
		if next == null: return
		c.battle.events.append({"t": "chain", "pos": from, "to": next.pos})
		seen.append(next)
		from = next.pos
		c.battle.damage(c.unit, next, c.dmg * 0.6)
## 치명타는 병사를 만들 때 확률로 더해 둔다 (Battle.strike가 굴린다)
static func do_crit(c: Ctx) -> void: c.unit.crit += c.v
static func do_execute(c: Ctx) -> void:
	if c.target.dead or c.target.boss or c.target.hp > c.target.maxhp * c.v: return
	c.battle.events.append({"t": "crit", "pos": c.target.pos})
	c.battle.damage(c.unit, c.target, 99999.0)
static func do_sunder(c: Ctx) -> void: c.target.armor = maxf(-50, c.target.armor - c.v)
static func do_knock(c: Ctx) -> void: c.battle.knock(c.target, c.v)
static func do_knock_all(c: Ctx) -> void:
	for o in c.battle.sides[1 - c.side]: c.battle.knock(o, c.v)
	c.battle.events.append({"t": "wave", "pos": c.battle.castle_pos})
## 쏜 쪽에서 맞은 쪽으로 이어지는 긴 줄 위의 적을 모두 맞힌다
static func do_pierce(c: Ctx) -> void:
	var from := c.unit.pos
	var dir := (c.pos - from).normalized()
	var end := from.distance_to(c.pos) + 110.0
	c.battle.events.append({"t": "pierce", "pos": c.pos, "to": from + dir * end})
	for o: Battle.U in c.battle.sides[1 - c.side].duplicate():
		if o.dead or o == c.target: continue
		var along := (o.pos - from).dot(dir)
		if along > 0 and along < end and absf((o.pos - from).cross(dir)) < o.radius + 4.0: c.battle.damage(c.unit, o, c.dmg * c.v)
static func do_might(c: Ctx) -> void: c.unit.atk *= 1.0 + c.v
static func do_vigor(c: Ctx) -> void:
	c.unit.maxhp *= 1.0 + c.v
	c.unit.hp = c.unit.maxhp
## 처치할 때마다 쌓이는 속도는 처음의 세 배까지
static func do_swift(c: Ctx) -> void: c.unit.cd = maxf(c.unit.cd / (1.0 + c.v), c.unit.cd0 / 3.0)
static func do_crit_power(c: Ctx) -> void: c.unit.crit_mult += c.v
static func do_thorns(c: Ctx) -> void: c.unit.thorns += c.v
static func do_gold_might(c: Ctx) -> void: c.unit.atk *= 1.0 + minf(0.75, c.battle.gold_held / 10 * c.v)
static func do_troop_count(c: Ctx) -> void: c.game.count_mult += c.v
static func do_guard(c: Ctx) -> void: c.unit.armor += c.v
static func do_shield(c: Ctx) -> void: c.unit.shield += c.unit.maxhp * c.v
static func do_heal_self(c: Ctx) -> void: c.battle.heal(c.unit, c.v)
static func do_heal_all(c: Ctx) -> void:
	for u in c.battle.sides[c.side]: c.battle.heal(u, c.v)
static func do_spores(c: Ctx) -> void:
	c.battle.events.append({"t": "spore", "pos": c.pos})
	for o: Battle.U in c.battle.sides[1 - c.side]:
		if not o.dead and o.pos.distance_to(c.pos) < c.e.get("radius", 26):
			o.dot = maxf(o.dot, c.unit.atk * c.v)
			o.dot_t = 3.0
static func do_explode(c: Ctx) -> void:
	var r: float = c.e.get("radius", 24)
	c.battle.events.append({"t": "explode", "pos": c.pos, "r": r, "kind": "fire"})
	c.battle.blast(c.unit, c.pos, r, c.unit.atk * c.v)
static func do_revive(c: Ctx) -> void:
	if c.unit.id != "skeleton" or not c.unit.reborn:
		if c.battle.rng.randf() < c.v: c.battle.spawn("skeleton", c.side, c.pos, c.unit)
static func do_rebirth(c: Ctx) -> void:
	if c.unit.reborn: return
	c.battle.rebirth(c.unit, c.v)
static func do_raise(c: Ctx) -> void:
	if c.battle.rng.randf() < c.v: c.battle.spawn("skeleton", c.side, c.target.pos, c.target)
static func do_summon(c: Ctx) -> void:
	for i in int(c.v):
		var off := Vector2(c.battle.rng.randf_range(-14, 14), c.battle.rng.randf_range(-8, 8))
		c.battle.spawn(c.e.card, c.side, c.pos + off, c.unit)
static func do_castle_hp(c: Ctx) -> void: c.battle.castle_scale += c.v
static func do_freeze_all(c: Ctx) -> void:
	for o in c.battle.sides[1 - c.side]: c.battle.freeze(o, c.v)
static func do_slow_all(c: Ctx) -> void:
	for o in c.battle.sides[1 - c.side]: o.slow_t = maxf(o.slow_t, c.v)
static func do_strike(c: Ctx) -> void:
	var foes: Array = c.battle.sides[1 - c.side].filter(func(x): return not x.dead)
	if foes.is_empty() or c.battle.castle == null: return
	var o: Battle.U = foes[c.battle.rng.randi() % foes.size()]
	c.battle.events.append({"t": "strike", "pos": o.pos})
	c.battle.blast(c.battle.castle, o.pos, 16.0, c.battle.castle.atk * c.v)
