# Kingdom

Godot 4.8로 만든 도트풍 오토배틀러 덱빌딩 로그라이크입니다. 카드로 왕국을 짓고, 자동으로 벌어지는 전투에서 15년을 버티면 승리합니다.

## 실행 방법

- 가장 쉬운 방법: 이 폴더의 `play.bat`를 더블클릭합니다. (`%USERPROFILE%\bin\godot.cmd`가 있어야 합니다)
- 편집기에서: Godot 4.8로 `project.godot`를 열고 `F5`를 누릅니다.

## 하는 법

1. 왕을 고르고, 카드를 끌어서 칸에 놓습니다. 성은 꼭 지어야 합니다.
2. 같은 카드를 겹치면 레벨이 오릅니다. (최대 3)
3. 건물은 매년 상하좌우 옆 칸을 키웁니다. 병력 옆에 두세요.
4. 손패가 2장 이하면 전투를 시작할 수 있습니다. 전투는 자동입니다.
5. 이기면 상대 왕의 카드를 한 장 가져옵니다. 지면 목숨을 잃고, 목숨은 3개입니다.
6. 8년과 15년에는 왕이 직접 쳐들어옵니다.

`M` 소리, `F11` 전체 화면, 오른쪽 클릭 선택 취소

## 파일

| 파일 | 내용 |
|---|---|
| `scripts/data.gd` | 카드, 왕, 칙령 수치 |
| `scripts/game.gd` | 한 판의 규칙 |
| `scripts/battle.gd` | 자동 전투 계산, 적의 세기 |
| `scripts/art.gd`, `scripts/buildings.gd` | 도트 그림 |
| `scripts/fx.gd`, `scripts/sfx.gd` | 이펙트, 효과음 |
| `scripts/main.gd` | 화면과 조작 |
| `tests/balance.gd` | 자동 플레이로 난이도 확인 |
| `tests/tour.gd` | 한 판을 돌며 화면 저장 |

이펙트의 표현 원칙은 [pixelcore](https://github.com/xikhar/pixelcore)(MIT)를 참고했습니다. 코드나 그림을 가져오지는 않았습니다.
