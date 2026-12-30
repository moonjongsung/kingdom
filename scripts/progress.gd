class_name Progress
## 판이 끝나도 남는 것: 스킬 점수, 찍은 스킬, 열린 고난 단계.
## 테스트는 path를 비워 두고 돌려서 진짜 저장 파일을 건드리지 않는다.

## 테스트 버전: 고난 단계를 모두 열어 둔다. false로 바꾸면 깬 만큼만 열린다 (깬 기록은 그대로 저장된다).
const UNLOCK_ALL_TRIALS := true

static var path := "user://progress.json"
static var points := 0
static var owned: Array = []
static var top_trial := 0   # 고를 수 있는 가장 높은 고난 단계
static var trial := 0       # 지금 고른 단계

static func restore() -> void:
	points = 0
	owned = []
	top_trial = 0
	trial = 0
	if path == "" or not FileAccess.file_exists(path): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		# 읽지 못한 저장 파일은 덮어쓰지 않도록 옆으로 옮겨 둔다
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".broken"))
		return
	points = maxi(0, int(d.get("points", 0)))
	owned = Array(d.get("owned", [])).filter(func(id): return Data.SKILLS.has(id))
	top_trial = clampi(int(d.get("top_trial", 0)), 0, Data.TRIALS.size() - 1)
	trial = clampi(int(d.get("trial", 0)), 0, max_trial())

static func save() -> void:
	if path == "": return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("진행 상황을 저장하지 못했습니다")
		return
	f.store_string(JSON.stringify({"points": points, "owned": owned, "top_trial": top_trial, "trial": trial}))

## 지금 고를 수 있는 가장 높은 단계
static func max_trial() -> int:
	return Data.TRIALS.size() - 1 if UNLOCK_ALL_TRIALS else top_trial

static func parents(id: String) -> Array:
	var p = Data.SKILLS[id].get("parent", [])
	return p if p is Array else [p]

static func reachable(id: String) -> bool:
	var up := parents(id)
	return up.is_empty() or up.any(func(p): return owned.has(p))

static func can_buy(id: String) -> bool:
	return not owned.has(id) and reachable(id) and points >= int(Data.SKILLS[id].cost)

static func buy(id: String) -> bool:
	if not can_buy(id): return false
	points -= int(Data.SKILLS[id].cost)
	owned.append(id)
	save()
	return true

static func reset() -> void:
	for id in owned: points += int(Data.SKILLS[id].cost)
	owned.clear()
	save()

static func set_trial(n: int) -> void:
	trial = clampi(n, 0, max_trial())
	save()

## 한 판이 끝났을 때. 새 단계가 열렸으면 true
static func finish(g: Game) -> bool:
	points += g.skill_points()
	var opened := g.victory and g.trial >= top_trial and top_trial < Data.TRIALS.size() - 1
	if opened:
		top_trial = mini(g.trial + 1, Data.TRIALS.size() - 1)
		if not UNLOCK_ALL_TRIALS: trial = top_trial
	save()
	return opened and not UNLOCK_ALL_TRIALS
