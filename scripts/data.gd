class_name Data
## cards/ 와 events/ 폴더의 JSON을 읽어 온다. 카드를 추가하려면 코드가 아니라 JSON만 고치면 된다.
## 형식은 docs/CARDS.md 에 고정되어 있다.

const FINAL_YEAR := 20
const BOSS_YEARS := [7, 14, 20]
## 전투가 끝난 뒤 열리는 행사. 나머지 해에는 무작위 이벤트가 열린다.
const CALENDAR := {
	3: "shop", 4: "council", 5: "frontier", 6: "diplomat", 9: "shop", 10: "council",
	13: "frontier", 15: "shop", 16: "council", 18: "shop",
}
## 이벤트의 기본 선택지는 이득만 있다. 가끔 작은 위험, 드물게 큰 위험이 하나 더 붙는다.
const SMALL_RISK := 0.30
const BIG_RISK := 0.08
const MAX_LEVEL := 3
const HAND_LIMIT := 2

const RARITIES := ["common", "uncommon", "rare", "legendary"]
const RARITY_NAMES := {"common": "일반", "uncommon": "고급", "rare": "희귀", "legendary": "전설"}
const RARITY_COLORS := {"common": Color("b9b4c4"), "uncommon": Color("6fd08a"), "rare": Color("6aa8ff"), "legendary": Color("ffb43c")}
const RARITY_WEIGHTS := [62.0, 27.0, 10.0, 1.0]
const REROLL := 30         # 새로고침 값이 매번 이만큼 오른다
const PRICES := {"common": 12, "uncommon": 20, "rare": 34, "legendary": 60}
const TYPES := ["base", "troop", "tower", "building", "enchant", "tome"]
const TYPE_NAMES := {"base": "성", "troop": "병력", "tower": "탑", "building": "건물", "enchant": "강화", "tome": "비법"}

## 병종 상성: 왼쪽이 오른쪽에 강하다. 사격 > 보병 > 돌격 > 마법 > 중장 > 사격
const CLASSES := {"shoot": "사격", "foot": "보병", "rider": "돌격", "mage": "마법", "heavy": "중장"}
const BEATS := {"shoot": "foot", "foot": "rider", "rider": "mage", "mage": "heavy", "heavy": "shoot"}
const STRONG := 1.4      # 강한 병종을 때릴 때
const WEAK := 0.75       # 약한 병종을 때릴 때
const KING_EDGE := 0.15  # 왕 상성이 유리한 쪽의 추가 피해
## 병종마다 그 병종을 잡으러 오는 대비 부대
const COUNTERS := {"shoot": "crossbow", "foot": "archer", "rider": "fishman", "mage": "wolf", "heavy": "icemage"}
## 고난 단계: 앞 단계의 내용이 모두 쌓인다
const TRIALS := ["보통 난이도", "모든 적 +12%", "모든 적 +12%, 상점이 25% 비싸짐", "모든 적 +12%, 대비 부대가 3년부터 매년 옴", "모든 적 +12%, 적이 첫해부터 왕의 힘을 씀",
	"모든 적 +12%, 목숨 2개로 시작", "모든 적 +15%, 승리 골드 -1", "모든 적 +15%, 침공하는 왕이 두 배로 튼튼함", "모든 적 +20%, 적 병사가 3년 일찍 진화"]

static var KINGS := {}   # 고를 수 있는 왕, 파일 이름 순서
static var CARDS := {}   # id -> 카드
static var POOLS := {}   # 왕 id -> 카드 id 목록 (성 제외)
static var EVENTS := {}
static var RISKS := []    # 어느 이벤트에나 섞여 들어갈 수 있는 위험한 선택지
static var DECREES := {}
static var SKILLS := {}  # 스킬트리
static var errors: Array[String] = []

static func _static_init() -> void:
	load_all()

static func load_all() -> void:
	KINGS.clear()
	CARDS.clear()
	POOLS.clear()
	EVENTS.clear()
	DECREES.clear()
	SKILLS.clear()
	errors.clear()
	var files := Array(DirAccess.get_files_at("res://cards"))
	files.sort()
	for f: String in files:
		if not f.ends_with(".json"): continue
		var d = _read("res://cards/" + f)
		if not d is Dictionary: continue
		var k: Dictionary = d.get("king", {})
		if not k.is_empty():
			k.color = Color(k.color)
			if k.has("world"): k.world = k.world.map(func(h): return Color(h))
			POOLS[k.id] = []
			if k.get("playable", true): KINGS[k.id] = k
		for c: Dictionary in d.cards:
			# 왕 없이 카드만 있는 파일은 카드마다 "king"을 적는다
			if not k.is_empty(): c.king = k.id
			elif not c.has("king"): c.king = "neutral"
			if not POOLS.has(c.king):
				errors.append("%s: %s 의 왕 %s 이 없습니다" % [f, c.get("id", "?"), c.king])
				continue
			if not c.has("effects"): c.effects = []
			var missing := ["id", "name", "rarity", "type"].filter(func(x): return not c.has(x))
			if not missing.is_empty():
				errors.append("%s: 카드에 %s 이 빠졌습니다" % [f, ", ".join(missing)])
				continue
			if CARDS.has(c.id): errors.append("%s: 카드 id가 겹칩니다: %s" % [f, c.id])
			CARDS[c.id] = c
			if c.type == "base": k.base = c.id
			else: POOLS[c.king].append(c.id)
	for e: Dictionary in _read("res://events/events.json"): EVENTS[e.id] = e
	RISKS = _read("res://events/risks.json")
	for e: Dictionary in _read("res://events/decrees.json"): DECREES[e.id] = e
	for e: Dictionary in _read("res://events/skills.json"): SKILLS[e.id] = e

static func _read(path: String) -> Variant:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("%s %d번째 줄: %s" % [path, json.get_error_line(), json.get_error_message()])
		push_error(errors[-1])
		return []
	return json.data

static func risks_of(event: String, size: String) -> Array:
	var own: Array = EVENTS[event].choices.filter(func(c): return c.get("risk", "") == size)
	return own if not own.is_empty() else RISKS.filter(func(c): return c.risk == size)

static func color_of(id: String) -> Color:
	var king: String = CARDS[id].king
	return KINGS[king].color if KINGS.has(king) else Color("a8a2b8")

static func king_name(king: String) -> String:
	return KINGS[king].name if KINGS.has(king) else "중립"

static func stat(id: String, key: String, lvl: int) -> float:
	var s: Dictionary = CARDS[id].get("stats", {})
	var v = s.get(key, 0)
	return float(v[clampi(lvl - 1, 0, v.size() - 1)]) if v is Array else float(v)

static func weight(id: String) -> float:
	return float(CARDS[id].get("weight", 1.0))

static func class_of(id: String) -> String:
	return CARDS[id].get("class", "shoot" if CARDS[id].stats.has("shot") else "foot") if CARDS.has(id) and CARDS[id].type == "troop" else ""

static func versus(a: String, b: String) -> float:
	if BEATS.get(a, "?") == b: return STRONG
	return WEAK if BEATS.get(b, "?") == a else 1.0

## 1 유리, -1 불리, 0 보통
static func king_edge(a: String, b: String) -> int:
	if KINGS[a].get("beats", []).has(b): return 1
	return -1 if KINGS[b].get("beats", []).has(a) else 0

static func beaten_by(k: String) -> Array:
	return KINGS.keys().filter(func(o): return KINGS[o].get("beats", []).has(k))

static func is_fighter(id: String) -> bool:
	return CARDS[id].type in ["base", "troop", "tower"]

## 능력치 창에 보여 줄 값. 효과로 얻은 치명타도 합친다.
static func sheet(id: String, lvl: int, plot = null, extra: Array = []) -> Dictionary:
	var a: float = plot.atk if plot != null else 1.0
	var h: float = plot.hp if plot != null else 1.0
	var haste: float = plot.haste if plot != null else 1.0
	var crit := stat(id, "crit", lvl) + Effects.crit_of(CARDS[id].effects, lvl) + Effects.crit_of(extra, 1)
	if plot != null: crit += Effects.crit_of(plot.fx, 1)
	var troop: bool = CARDS[id].type == "troop"
	var armor := stat(id, "armor", lvl) + (float(plot.get("armor", 0)) if plot != null else 0.0)
	if troop:
		for e in extra:
			match e.do:
				"might": a *= 1.0 + e.value
				"vigor": h *= 1.0 + e.value
				"swift": haste *= 1.0 + e.value
				"guard": armor += e.value
	return {
		"count": int(stat(id, "count", lvl)) + (int(plot.count) if plot != null else 0) if troop else 0,
		"hp": str(roundi(stat(id, "hp", lvl) * h)) if troop else "-",
		"armor": str(roundi(armor)) if troop else "-",
		"atk": str(roundi(stat(id, "atk", lvl) * a)),
		"rate": "자폭" if CARDS[id].stats.get("suicide", false) else "%.2f/초" % (haste / stat(id, "cd", lvl)),
		"speed": str(roundi(stat(id, "speed", lvl))) if troop else "고정",
		"crit": "%d%%" % roundi(minf(1.0, crit) * 100),
	}
