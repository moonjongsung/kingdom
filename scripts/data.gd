class_name Data
## 카드, 왕, 칙령 수치 모음. 밸런스를 바꾸고 싶으면 이 파일만 고치면 됩니다.

const FINAL_YEAR := 15
const BOSS_YEARS := [8, 15]
const COUNCIL_YEARS := [3, 7, 11]
const SHOP_YEARS := [2, 6, 10, 13]
const LAND_YEARS := [5, 9]
const MAX_LEVEL := 3
const HAND_LIMIT := 2  # 전투를 시작하려면 손패가 이 수 이하여야 함

const TYPE_NAMES := {
	"base": "성", "troop": "병력", "tower": "탑", "building": "건물",
	"enchant": "강화", "tome": "비법",
}

const KINGS := {
	"steel": {"name": "강철의 왕", "color": Color("5b8def"), "perk": "균형 잡힌 군대. 병사와 성벽이 튼튼합니다.",
		"base": "castle_steel", "start": ["swordsman", "archer", "farm"],
		"deck": ["swordsman", "archer", "ballista", "forge", "farm", "armor", "promotion"], "army": ["swordsman", "archer"]},
	"bone": {"name": "망자의 여왕", "color": Color("b06be0"), "perk": "쓰러진 적을 해골로 일으켜 수로 밀어붙입니다.",
		"base": "castle_bone", "start": ["skeleton", "necromancer", "graveyard"],
		"deck": ["skeleton", "necromancer", "soultower", "graveyard", "skeleton", "bloodpact", "sacrifice"], "army": ["skeleton", "necromancer"]},
	"forest": {"name": "숲의 왕", "color": Color("5fc05a"), "perk": "독과 회복으로 오래 버팁니다.",
		"base": "castle_forest", "start": ["mushroom", "wolf", "spring"],
		"deck": ["mushroom", "wolf", "thorntower", "spring", "wolf", "venom", "harvest"], "army": ["mushroom", "wolf"]},
	"fire": {"name": "불꽃의 왕", "color": Color("f0703c"), "perk": "폭발로 한꺼번에 쓸어버립니다.",
		"base": "castle_fire", "start": ["imp", "bomber", "altar"],
		"deck": ["imp", "bomber", "firetower", "altar", "imp", "ember", "meteor"], "army": ["imp", "bomber"]},
}

## count/hp/atk 는 레벨 1, 2, 3 값. cd = 공격 간격(초), range = 사거리(픽셀)
const CARDS := {
	# 성: 칸에서 직접 공격한다
	"castle_steel": {"name": "강철 성", "king": "steel", "type": "base", "atk": [16, 28, 46], "cd": 0.9, "range": 260, "shot": "bolt",
		"desc": "적에게 화살을 쏩니다. 성벽 체력 +25%."},
	"castle_bone": {"name": "뼈 성채", "king": "bone", "type": "base", "atk": [14, 24, 40], "cd": 0.9, "range": 260, "shot": "soul",
		"desc": "적이 6명 쓰러질 때마다 해골병을 하나 일으킵니다."},
	"castle_forest": {"name": "세계수", "king": "forest", "type": "base", "atk": [12, 21, 34], "cd": 0.9, "range": 260, "shot": "leaf",
		"desc": "3초마다 모든 아군의 체력을 4% 회복합니다."},
	"castle_fire": {"name": "용암 성", "king": "fire", "type": "base", "atk": [13, 23, 38], "cd": 1.3, "range": 260, "shot": "fire", "splash": 20,
		"desc": "터지는 불덩이를 던집니다."},
	# 강철
	"swordsman": {"name": "검병", "king": "steel", "type": "troop", "count": [4, 6, 8], "hp": [60, 78, 100], "atk": [9, 12, 16], "cd": 0.8, "range": 12, "speed": 34,
		"desc": "앞에서 버티는 든든한 보병."},
	"archer": {"name": "궁수", "king": "steel", "type": "troop", "count": [3, 5, 7], "hp": [30, 38, 48], "atk": [10, 13, 17], "cd": 1.0, "range": 110, "speed": 28, "shot": "arrow",
		"desc": "멀리서 화살을 쏩니다."},
	"ballista": {"name": "발리스타", "king": "steel", "type": "tower", "atk": [38, 68, 115], "cd": 1.8, "range": 300, "shot": "bolt",
		"desc": "느리지만 강력한 한 발을 쏩니다."},
	"forge": {"name": "대장간", "king": "steel", "type": "building", "yearly": "atk", "value": [0.06, 0.10, 0.15],
		"desc": "매년 옆 칸의 공격력을 올립니다."},
	"farm": {"name": "농장", "king": "steel", "type": "building", "yearly": "count", "value": [1, 2, 3],
		"desc": "매년 옆 칸의 병사를 늘립니다."},
	"armor": {"name": "강철 갑옷", "king": "steel", "type": "enchant", "effect": "hp", "value": 0.4,
		"desc": "병력 칸의 체력 +40%."},
	"promotion": {"name": "진급", "king": "steel", "type": "tome", "effect": "level",
		"desc": "칸 하나의 레벨을 1 올립니다."},
	# 망자
	"skeleton": {"name": "해골병", "king": "bone", "type": "troop", "count": [6, 9, 13], "hp": [32, 42, 54], "atk": [6, 9, 12], "cd": 0.8, "range": 12, "speed": 36,
		"desc": "약하지만 수가 많습니다."},
	"necromancer": {"name": "사령술사", "king": "bone", "type": "troop", "count": [1, 2, 4], "hp": [45, 60, 80], "atk": [13, 18, 25], "cd": 1.3, "range": 100, "speed": 24, "shot": "soul", "summon": 5.0,
		"desc": "5초마다 해골병을 불러냅니다."},
	"soultower": {"name": "영혼탑", "king": "bone", "type": "tower", "atk": [18, 32, 54], "cd": 1.1, "range": 300, "shot": "soul", "drain": 0.5,
		"desc": "준 피해의 절반만큼 성벽을 고칩니다."},
	"graveyard": {"name": "묘지", "king": "bone", "type": "building", "aura": "revive", "value": [0.25, 0.4, 0.6],
		"desc": "옆 칸 병사가 쓰러지면 해골병으로 되살아날 수 있습니다."},
	"bloodpact": {"name": "피의 계약", "king": "bone", "type": "enchant", "effect": "leech", "value": 0.2,
		"desc": "병력 칸이 준 피해의 20%만큼 회복합니다."},
	"sacrifice": {"name": "제물", "king": "bone", "type": "tome", "effect": "sacrifice", "value": 0.4,
		"desc": "칸 하나를 없애고, 옆 칸의 공격력과 체력을 40% 올립니다."},
	# 숲
	"mushroom": {"name": "버섯병", "king": "forest", "type": "troop", "count": [3, 4, 6], "hp": [85, 115, 145], "atk": [7, 10, 13], "cd": 1.0, "range": 12, "speed": 26, "burst": "poison",
		"desc": "튼튼하고, 쓰러지면 독 포자를 퍼뜨립니다."},
	"wolf": {"name": "늑대", "king": "forest", "type": "troop", "count": [3, 5, 7], "hp": [42, 54, 68], "atk": [11, 15, 20], "cd": 0.6, "range": 13, "speed": 58,
		"desc": "아주 빠르게 달려들어 물어뜯습니다."},
	"thorntower": {"name": "가시탑", "king": "forest", "type": "tower", "atk": [14, 25, 42], "cd": 1.0, "range": 300, "shot": "leaf", "poison": 0.8, "slow": 1.5,
		"desc": "독을 묻히고 느리게 만듭니다."},
	"spring": {"name": "생명의 샘", "king": "forest", "type": "building", "yearly": "hp", "value": [0.08, 0.13, 0.20],
		"desc": "매년 옆 칸의 체력을 올립니다."},
	"venom": {"name": "독니", "king": "forest", "type": "enchant", "effect": "poison", "value": 0.6,
		"desc": "칸의 공격에 독을 더합니다. (공격력의 60%)"},
	"harvest": {"name": "풍요", "king": "forest", "type": "tome", "effect": "count", "value": 3,
		"desc": "병력 칸의 병사를 3명 늘립니다."},
	# 불꽃
	"imp": {"name": "임프", "king": "fire", "type": "troop", "count": [4, 6, 9], "hp": [28, 36, 46], "atk": [8, 11, 14], "cd": 0.9, "range": 70, "speed": 40, "shot": "ember",
		"desc": "작은 불씨를 던지는 날쌘 악마."},
	"bomber": {"name": "폭탄병", "king": "fire", "type": "troop", "count": [2, 4, 6], "hp": [40, 52, 68], "atk": [34, 46, 62], "cd": 0.2, "range": 12, "speed": 44, "suicide": 28,
		"desc": "적에게 달려가 스스로 터집니다."},
	"firetower": {"name": "화염탑", "king": "fire", "type": "tower", "atk": [17, 30, 50], "cd": 1.6, "range": 300, "shot": "fire", "splash": 26,
		"desc": "넓게 터지는 불덩이를 쏩니다."},
	"altar": {"name": "불의 제단", "king": "fire", "type": "building", "yearly": "haste", "value": [0.05, 0.08, 0.12],
		"desc": "매년 옆 칸의 공격 속도를 올립니다."},
	"ember": {"name": "불꽃 인장", "king": "fire", "type": "enchant", "effect": "splash", "value": 16,
		"desc": "칸의 공격이 주변까지 번집니다."},
	"meteor": {"name": "운석", "king": "fire", "type": "tome", "effect": "meteor", "value": 5,
		"desc": "다음 전투에 운석 5개가 떨어집니다. 아무 칸에나 쓰세요."},
}

const DECREES := {
	"draft": {"name": "징병령", "desc": "지금 있는 모든 병력 칸의 병사 +2"},
	"arms": {"name": "군비 증강", "desc": "모든 아군의 공격력 +20%"},
	"wall": {"name": "성벽 보강", "desc": "성벽 체력 +60%"},
	"tempo": {"name": "속전속결", "desc": "모든 아군의 공격 속도 +15%"},
	"rebuild": {"name": "재건", "desc": "목숨 +1"},
	"gentry": {"name": "도시 정비", "desc": "무작위 칸 3개의 레벨 +1"},
	"feast": {"name": "수확제", "desc": "건물의 매년 효과가 두 배"},
	"plunder": {"name": "약탈 허가", "desc": "승리하면 전리품을 한 장 더 고릅니다"},
	"treasury": {"name": "왕실 금고", "desc": "바로 40골드, 매년 8골드"},
}

static func icon_kind(id: String) -> String:
	return CARDS[id].type

## 레벨에 따른 실제 수치를 짧은 문장으로 돌려준다.
static func stat_text(id: String, lvl: int) -> String:
	var c: Dictionary = CARDS[id]
	var i := lvl - 1
	match c.type:
		"troop":
			return "병사 %d  체력 %d  공격 %d" % [c.count[i], c.hp[i], c.atk[i]]
		"tower", "base":
			return "공격 %d  간격 %.1f초" % [c.atk[i], c.cd]
		"building":
			if c.get("yearly", "") == "count":
				return "매년 병사 +%d" % c.value[i]
			var names := {"atk": "매년 공격 +%d%%", "hp": "매년 체력 +%d%%", "haste": "매년 속도 +%d%%"}
			if c.has("aura"):
				return "부활 확률 %d%%" % roundi(c.value[i] * 100)
			return names[c.yearly] % roundi(c.value[i] * 100)
	return ""
