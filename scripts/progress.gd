class_name Progress
## 판이 끝나도 남는 것: 번 점수, 찍은 스킬, 열린 고난 단계.
## 테스트는 path를 비워 두고 돌려서 진짜 저장 파일을 건드리지 않는다.

## 테스트 버전: 고난 단계를 모두 열어 둔다. false로 바꾸면 깬 만큼만 열린다 (깬 기록은 그대로 저장된다).
const UNLOCK_ALL_TRIALS := true
## 테스트 버전: 점수와 특수 점수를 이만큼 더 준다. 0으로 바꾸면 실제로 번 점수만 남고, 모자라면 찍은 스킬을 되돌린다.
const TEST_POINTS := 10000

const BUILD_CAP := 60    # 한 번에 찍을 수 있는 점수. 모든 방향을 다 가질 수는 없다
const KEY_CAP := 2       # 한 번에 고를 수 있는 핵심 스킬 수

## 고난 단계별 완주 보상. 완주하지 못하면 왕 하나에 10%, 둘에 35%를 받고 특수 점수는 없다
const REWARD := [2, 3, 4, 6, 8, 10, 13, 16, 20]
const SPECIAL := [0, 0, 0, 0, 0, 1, 1, 2, 3]

## 예전 스킬트리의 값. 옛 저장 파일의 점수를 돌려줄 때만 쓴다
const OLD_COSTS := {"root": 1, "might1": 1, "crit1": 1, "swift1": 2, "execute1": 3, "crit2": 2, "vigor1": 1, "guard1": 1, "leech1": 2, "shield1": 3, "vigor2": 2,
	"castle1": 1, "trade1": 1, "luck1": 2, "loot1": 3, "gift1": 2, "gold1": 1, "income1": 1, "draw1": 2, "land1": 3, "life1": 3, "crown1": 4}

static var path := "user://progress.json"
static var gift := TEST_POINTS   # 테스트에서 0으로 바꿀 수 있다
static var earned := 0
static var earned_special := 0
static var owned: Array = []
static var top_trial := 0   # 고를 수 있는 가장 높은 고난 단계
static var trial := 0       # 지금 고른 단계

static func restore() -> void:
	earned = 0
	earned_special = 0
	owned = []
	top_trial = 0
	trial = 0
	if path == "" or not FileAccess.file_exists(path): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		# 읽지 못한 저장 파일은 덮어쓰지 않도록 옆으로 옮겨 둔다
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".broken"))
		return
	if d.has("earned"):
		earned = maxi(0, int(d.earned))
		earned_special = maxi(0, int(d.get("special", 0)))
		owned = Array(d.get("owned", [])).filter(func(id): return Data.SKILLS.has(id))
		if points() < 0 or special() < 0 or spent() > BUILD_CAP or keys() > KEY_CAP or not _joined(owned): owned = []
	else:  # 옛 스킬트리: 찍은 점수를 모두 돌려준다
		earned = maxi(0, int(d.get("points", 0)))
		for id in d.get("owned", []): earned += int(OLD_COSTS.get(id, 0))
	top_trial = clampi(int(d.get("top_trial", 0)), 0, Data.TRIALS.size() - 1)
	trial = clampi(int(d.get("trial", 0)), 0, max_trial())

static func save() -> void:
	if path == "": return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("진행 상황을 저장하지 못했습니다")
		return
	f.store_string(JSON.stringify({"earned": earned, "special": earned_special, "owned": owned, "top_trial": top_trial, "trial": trial}))

## 지금 고를 수 있는 가장 높은 단계
static func max_trial() -> int:
	return Data.TRIALS.size() - 1 if UNLOCK_ALL_TRIALS else top_trial

# ---------------------------------------------------------------- 점수

static func spent() -> int:
	return owned.reduce(func(sum, id): return sum + int(Data.SKILLS[id].cost), 0)

static func points() -> int:
	return earned + gift - spent()

static func special() -> int:
	return earned_special + gift - owned.reduce(func(sum, id): return sum + int(Data.SKILLS[id].get("special", 0)), 0)

static func keys() -> int:
	return owned.filter(func(id): return Data.SKILLS[id].size == "key").size()

## 한 판에서 받는 [점수, 특수 점수]
static func reward(g: Game) -> Array:
	var full: int = REWARD[g.trial]
	if g.victory: return [full, SPECIAL[g.trial]]
	return [[0, floori(full * 0.1), maxi(1, floori(full * 0.35))][mini(g.kings_beaten, 2)], 0]

# ---------------------------------------------------------------- 스킬

static func near(id: String) -> Array:
	var out: Array = Data.SKILLS[id].get("links", []).duplicate()
	for o in Data.SKILLS:
		if Data.SKILLS[o].get("links", []).has(id): out.append(o)
	return out

static func reachable(id: String) -> bool:
	return id == "root" or near(id).any(func(o): return owned.has(o))

## 뿌리에서 모두 이어져 있는지
static func _joined(list: Array) -> bool:
	if list.is_empty(): return true
	if not list.has("root"): return false
	var seen := ["root"]
	var i := 0
	while i < seen.size():
		for o in near(seen[i]):
			if list.has(o) and not seen.has(o): seen.append(o)
		i += 1
	return seen.size() == list.size()

## 배울 수 없는 까닭. 배울 수 있으면 ""
static func why_not(id: String) -> String:
	var s: Dictionary = Data.SKILLS[id]
	if not reachable(id): return "이어진 스킬을 먼저 배우세요"
	if s.size == "key" and keys() >= KEY_CAP: return "핵심 스킬은 %d개까지만 고를 수 있어요" % KEY_CAP
	if spent() + int(s.cost) > BUILD_CAP: return "한 번에 %d점까지만 찍을 수 있어요" % BUILD_CAP
	if points() < int(s.cost): return "점수가 모자라요"
	if special() < int(s.get("special", 0)): return "특수 점수가 모자라요"
	return ""

static func can_buy(id: String) -> bool:
	return not owned.has(id) and why_not(id) == ""

static func buy(id: String) -> bool:
	if not can_buy(id): return false
	owned.append(id)
	save()
	return true

## 하나만 되돌린다. 뒤에 이어진 스킬이 끊기면 되돌릴 수 없다
static func can_refund(id: String) -> bool:
	return owned.has(id) and _joined(owned.filter(func(o): return o != id))

static func refund(id: String) -> bool:
	if not can_refund(id): return false
	owned.erase(id)
	save()
	return true

static func reset() -> void:
	owned.clear()
	save()

static func set_trial(n: int) -> void:
	trial = clampi(n, 0, max_trial())
	save()

## 한 판이 끝났을 때. 새 단계가 열렸으면 true
static func finish(g: Game) -> bool:
	var got := reward(g)
	earned += got[0]
	earned_special += got[1]
	var opened := g.victory and g.trial >= top_trial and top_trial < Data.TRIALS.size() - 1
	if opened:
		top_trial = mini(g.trial + 1, Data.TRIALS.size() - 1)
		if not UNLOCK_ALL_TRIALS: trial = top_trial
	save()
	return opened and not UNLOCK_ALL_TRIALS
