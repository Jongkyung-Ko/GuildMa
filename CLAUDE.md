# GuildMaster (GuildMa)

Godot 4.3으로 만드는 판타지 길드 운영 RPG. 웹(HTML5) 빌드를 GitHub Pages에 배포한다.
https://jongkyung-ko.github.io/GuildMa/

작업 규칙 원본:
@AGENTS.md

## 대화
- 사용자에게는 한국어로 답한다.

## 작업 흐름
- 시작할 때 최신 `main`을 받는다. Cursor도 이 저장소를 함께 쓴다.
- `claude/<작업명>` 브랜치에서 작업하고 PR을 연다. (`AGENTS.md`의 `cursor/…`는 Cursor용)
- `main` 병합은 사용자가 요청할 때만 한다. `main`에 push되면 Pages에 바로 배포된다.
- 화면(UI·그래픽)을 바꾸면 캡처하고, 별도 에이전트나 대화의 검수를 받는다. 스스로 "시각 통과"라고 하지 않는다.
- 화면은 가로 전용이다. 화면 확인은 1920×1080 한 장만 한다. 배치가 크게 바뀔 때만 1280×800(스팀덱)을 추가한다.
- 844×390 등 휴대폰 해상도는 검증하지 않는다.
- 문서에 없는 수치는 지어내지 말고 묻는다. 기존 기능을 임의로 빼거나 바꾸지 않는다.
- 결정 사항이 바뀌면 해당 설계 문서도 같이 고친다.

## 구조
- `scenes/`, `scripts/{core,ui,combat,dungeon,exploration,mission}/`
- `data/` 게임 수치 (JSON). `data/design/`에 레벨·능력치·특수석 정의
- `assets/` 런타임 에셋. `02_Assets/`는 원본이므로 수정하지 않는다.

## 검증
- 기능: `godot4 --headless --path . -s res://scripts/core/validate_<영역>.gd`
- 웹 빌드와 배포: `.github/workflows/web-preview.yml`
- Godot이 없는 환경이면 설치를 시도하고, 실행하지 못한 검증은 "미검증"으로 알린다.

## 문서 지도 (작업에 해당하는 것만 읽는다)
`Design_Documents/`
| 작업 | 문서 |
|---|---|
| 아이템·상점·강화·특수석·공성 병기 | `GuildMaster_Item_Design_v1.2.md` (큼: 필요한 절만) |
| 능력치·몬스터·보스 | `GuildMaster_Member_Monster_Stats_v1.2.md` |
| 경험치·레벨 | `GuildMaster_Leveling_Balance_v1.0.md` |
| 스킬 | `GuildMaster_Skill_Design.md` |
| 파티 작전(전투 위치·대상) | `GuildMaster_Party_Tactics_v1.0.md` |
| 군주 스킬 트리 | `GuildMaster_Lord_Skill_Design.md` |
| 미션 의뢰 | `GuildMaster_Mission_Quest_v1.0.md` |
| 여관·영입 | `GuildMaster_Inn_Scouts_v1.0.md` |
| 공성 | `GuildMaster_Castle_Siege_v1.0.md`, `GuildMaster_Castle_Occupying_Guilds_v1.0.md` |
| 구현 현황·미확정 | `IMPLEMENTATION_NOTES_v1.2.md` |

그 밖
- 전체 기획: `01_Documents/GuildMaster_GDD_v0.1.md`
- 아트: `docs/art/STYLE_GUIDE.md`, `docs/look-kit-matching.md`
- 과거 검수 기록: `docs/reviews/` (필요할 때만)

문서와 코드가 다를 수 있다. 코드와 `data/`를 확인하고, 차이가 있으면 알린다.

## 홈페이지 (게임과 분리)
- 홈페이지는 루트 `index.html` 하나와 `webpage/` 폴더에만 둔다. 나머지 파일은 전부 `webpage/` 아래.
- 게임 작업에서는 이 두 곳을 건드리지 않고, 홈페이지 작업에서는 게임 파일을 건드리지 않는다.

## 홈페이지 작업 무시
- `homepage` 브랜치, 제목이 [홈페이지]로 시작하는 PR(예: #283~#286), 루트 `index.html`과 `webpage/` 폴더는 홈페이지 담당(제나)의 작업이다.
- 게임 작업에서는 이것들을 읽거나 수정하거나 참고하지 말고, PR 번호가 겹쳐 보여도 무시한다.
