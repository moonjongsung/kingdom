# 카드 추가하는 법

카드 형식은 고정되어 있어요. 카드를 새로 만들 때는 코드를 건드리지 않고 `cards/99_mine.json`에 한 덩어리만 넣으면 됩니다.
설명 글, 등급 색, 전리품과 상점에 나오는 확률은 게임이 알아서 처리해요.

## 1. 카드 한 장 넣기

`cards/99_mine.json`을 메모장으로 열고 이렇게 적습니다.

```json
{
"cards": [
 {"id": "ice_archer", "king": "frost", "name": "얼음 궁수", "rarity": "rare", "type": "troop",
  "stats": {"count": [3, 5, 7], "hp": [40, 50, 65], "atk": [12, 16, 22], "cd": 1.0, "range": 110, "speed": 28, "shot": "ice"},
  "effects": [{"when": "hit", "do": "slow", "value": 1.0}, {"when": "kill", "do": "freeze_all", "value": 0.5}]}
]
}
```

카드가 여러 장이면 `}` 뒤에 쉼표를 찍고 이어서 적어요. 저장한 뒤 `check_cards.bat`을 더블클릭하면 틀린 곳을 알려 줍니다.

| 칸 | 뜻 |
|---|---|
| id | 겹치지 않는 영어 이름 |
| king | 누구의 카드인지: steel bone forest fire frost gold sand storm clock blood tide dragon, 모두의 카드는 neutral |
| rarity | common 일반, uncommon 고급, rare 희귀, legendary 전설. 높을수록 드물게 나와요 |
| type | troop 병력, tower 탑, building 건물, enchant 강화, tome 비법 |
| class | 병력의 병종: shoot 사격, foot 보병, rider 돌격, mage 마법, heavy 중장. 비우면 쏘는 병력은 사격, 나머지는 보병 |
| stats | 병력과 탑만 적어요. `[1, 2, 3]`처럼 세 개를 적으면 레벨별 값이에요 |
| effects | 효과 목록. 몇 개든 넣을 수 있어요 |

stats: count 병사 수, hp 체력, atk 공격력, cd 공격 간격(초), range 사거리, speed 이동 속도, armor 방어력(100이면 피해가 절반), pen 방어 관통(0.3 = 적 방어력 30% 무시), hunt 먼저 노리는 상대("back" 원거리, "big" 거대한 적, "crowd" 몰린 곳), guard 뒤를 노리는 적 붙잡기(true), giant 거대한 적에게 주는 최대 체력 비율 피해(0.05 = 5%), crit 치명타 확률(0.1 = 10%, 피해 2배), size 몸 크기, shot 쏘는 것(bolt arrow soul leaf fire ember ice coin bullet ball beam bolt_l water blood quarrel, 없으면 근접)

## 2. 효과 적는 법

`{"when": 언제, "do": 무엇을, "to": 누구에게, "value": 얼마나}`

- **when**: play 낼 때, year 매년, battle_start 전투 시작, hit 공격할 때, kill 처치하면, death 쓰러질 때, timer 몇 초마다(`"every": 5`), any_kill 적이 쓰러지면(성), castle_timer 몇 초마다(성)
- **to**: 비우면 자기 자신, target 카드를 놓은 칸, neighbors 옆 칸, all 모든 칸, random 무작위(`"targets": 2`)
- **value**: 0.25는 25%라는 뜻이에요. 건물과 병력은 `[0.1, 0.2, 0.3]`처럼 레벨별로 적을 수 있어요

### 쓸 수 있는 효과

| do | 설명 |
|---|---|
| atk | 공격력 {v} |
| hp | 체력 {v} |
| haste | 공격 속도 {v} |
| armor | 방어력 {v} |
| count | 병사 {v} |
| level | 레벨 {v} |
| destroy | 없앱니다 |
| copy | 카드를 한 장 복사해 손에 넣습니다 |
| gold | 골드 {v} |
| life | 목숨 {v} |
| income | 해마다 골드 {v} |
| luck | 높은 등급이 더 잘 나옵니다 |
| draw | 내 왕의 카드 {n}장 |
| pick | 카드 {n}장 중 하나를 고릅니다 |
| unlock | 잠긴 땅 {n}칸을 엽니다 |
| meteor | 다음 전투에 운석 {n}개가 떨어집니다 |
| freeze_next | 다음 전투에서 적이 {n}초 동안 얼어붙습니다 |
| harvest | 건물의 매년 효과가 바로 한 번 더 일어납니다 |
| yearly_bonus | 건물의 매년 효과가 두 배가 됩니다 |
| loot_bonus | 승리하면 전리품을 한 장 더 받습니다 |
| discount | 상점 값 -{n} |
| more_options | 전리품을 {n}장 더 보여 줌 |
| enemy_power | 다음 전투의 적 {v} |
| enemy_forever | 모든 적 {v} |
| castle_forever | 성 체력 {v} |
| bounty | 강해진 적을 이기면 보상을 받습니다 |
| gamble | 성공 확률 {n} |
| later | 몇 년 뒤에 이루어집니다 |
| poison | 독 (공격력의 {n}) |
| slow | {n} 동안 느리게 |
| freeze | {n} 확률로 얼림 |
| leech | 피해의 {n}만큼 회복 |
| repair | 피해의 {n}만큼 성을 수리 |
| splash | 주변까지 피해 |
| chain | 다른 적 {n}명에게 번개가 튐 |
| crit | 치명타 확률 +{n} (피해 2배) |
| execute | 체력이 {n} 아래인 적을 처형 (적 왕은 제외) |
| sunder | 적 방어력 {n} 깎기 |
| knock | 적을 {n}만큼 밀어냄 |
| pierce | 뒤에 선 적까지 꿰뚫음 (피해의 {n}) |
| might | 전투에서 공격력 {v} (스킬트리용) |
| vigor | 전투에서 체력 {v} (스킬트리용) |
| swift | 전투에서 공격 속도 {v} (스킬트리용) |
| guard | 전투에서 방어력 {v} (스킬트리용) |
| shield | 체력의 {n}만큼 보호막 |
| heal_self | 체력 {n} 회복 |
| heal_all | 모든 아군의 체력 {n} 회복 |
| spores | 주변에 독 포자 |
| explode | 폭발 (공격력의 {n}) |
| revive | {n} 확률로 해골병이 되어 부활 |
| rebirth | 체력 {n}로 한 번 되살아남 |
| raise | {n} 확률로 해골병을 일으킴 |
| summon | {card} {n}명을 부름 |
| castle_hp | 성 체력 {v} |
| freeze_all | 모든 적을 {n} 동안 얼림 |
| slow_all | 모든 적을 {n} 동안 느리게 |
| crit_power | 치명타 피해 {v} |
| thorns | 맞은 근접 피해의 {n}를 되돌려 줌 |
| gold_might | 가진 골드 10마다 공격력 {v} |
| troop_count | 모든 칸의 병사 수 {v} |
| strike | 무작위 적에게 벼락 (성 공격력의 {n}) |
| knock_all | 파도가 모든 적을 {n}만큼 밀어냄 |

## 3. 완전히 새로운 효과 만들기

`scripts/effects.gd` 한 파일만 고치면 돼요. 카드 형식은 그대로입니다.

1. `INFO`에 한 줄: `"thunder": {"kind": "unit", "text": "{n} 확률로 벼락", "fmt": "pct"},`
2. 아래쪽에 함수 하나: `static func do_thunder(c: Ctx) -> void:` 로 시작해 할 일을 적습니다. `c.v`가 value, `c.unit`이 효과를 가진 병사, `c.target`이 맞은 적이에요.

그 뒤로는 어떤 카드에서든 `"do": "thunder"`로 쓸 수 있고 설명도 자동으로 붙어요.

이벤트 선택지는 이득만 있는 것 2개가 기본이에요. 위험한 선택지에는 `"risk": "small"`이나 `"big"`과 함께 `"bad": "손해 설명", "good": "이득 설명"`을 적어요. 이벤트가 열릴 때 30% 확률로 작은 위험, 8% 확률로 큰 위험이 하나 더 붙고, 그 이벤트에 맞는 것이 없으면 `events/risks.json`에서 골라요. 확률은 `scripts/data.gd`의 `SMALL_RISK`, `BIG_RISK`예요. 빠뜨린 것이 있으면 `check_cards.bat`이 알려 줘요.

왕 파일의 `"beats": {"fire": "물은 불을 끕니다", "dragon": "..."}`는 그 왕이 강한 상대 두 명과 그 이유예요. 스킬트리는 `events/skills.json`에 같은 효과 형식으로 적어요. `links`가 이어진 스킬, `at`이 화면 위치, `size`가 크기(small, big, high 고급, key 핵심), `cost`와 `special`이 드는 점수예요. 효과에 `"only": "shoot"`을 붙이면 그 병종에게만 들어요. `"!shoot"`은 사격이 아닌 병사, `"troop"`은 병사, `"tower"`는 탑과 성이에요.

## 4. 그림

- 병력과 강화 카드: `scripts/art.gd`의 `UNITS`(병사)나 `ICONS`(아이콘)에 카드 id로 글자 그림을 넣거나, `SWAPS`에 한 줄 적어 있는 그림의 색만 바꿔요.
- 건물: `scripts/buildings.gd`에 `b_<id>(l)` 함수를 만들어요. `l`이 레벨이라 레벨마다 다른 모습이 됩니다.
- 그림이 없으면 천막 그림이 대신 나와서 게임은 그대로 돌아가요.

## 5. 이벤트와 칙령

`events/events.json`, `events/decrees.json`도 같은 효과를 써요. 이벤트에서 등급을 보장하려면 `{"do": "pick", "value": 3, "rarity": "legendary"}`, 확률만 올리려면 `"luck": 6`을 적습니다.
