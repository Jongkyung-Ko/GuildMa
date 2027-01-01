# GuildMaster — Mission Quest Design v1.0

구현 기준 문서. 관련: `GuildMaster_Member_Monster_Stats_v1.2.md`, `IMPLEMENTATION_NOTES_v1.2.md`, `data/quests.json`.

## 1. 개요

- 의뢰 게시판에서 **수락**하면 해당 마을 전용 **일직선 7칸** 미션 맵이 생성된다.
- 사냥(미로 N/E/S/W)·던전(층 ↑/↓)과 **분리**된 콘텐츠다.
- 진행 중 의뢰는 **미션 수행**으로 전투에 입장한다.
- 칸 클리어 후 **전진만** 가능(뒤로/옆 이동 없음). **7칸(최종)은 마을 보스**. 보스 처치 시 미션 클리어·보상.
- 클리어 시 전투 결과 서머리를 띄우고, 맵은 초기화된다.
- 동일 미션 재도전 시 몹 레벨 +1. 한 마을에서 동일 미션은 최대 **5회**.

## 2. 마을 독립성

- 미션은 **현재 마을**(`current_village_town_id`) 기준으로 생성·밸런싱한다.
- `mission_run`에 `village_id`, `design_village`, `enemy_level`을 고정 저장한다.
- 중부 / 북부 / 남부 지역 내에서도 **마을마다 퇴치 몬스터가 다르다**.
- **진행 상태도 마을별로 독립**이다. 같은 카탈로그 id(`q_exterminate` 등)라도
  `(quest_id, village_id)` 쌍으로 수락·진행·완료가 갈린다.
  - 저장 구조: `village_quests[village_id] = [instances…]` (flat `active_quests`는 동기화 뷰).
  - 인스턴스 키: `instance_key = "{village_id}::{quest_id}"`.
  - A마을에서 수락해도 B마을 게시판에는 미수락으로 보인다.
  - B마을에서 동일 타입을 따로 수락·진행할 수 있다.
  - 세션 키: `active_mission_quest_id` + `active_mission_village_id`.
  - 게시판 헤더에 「이 마을 진행 / 다른 마을 진행」을 구분해 표시한다.

### 2.1 지역 ↔ 마을 ↔ design_village

| 지역 | 마을 | design_village | 사냥 권장 레벨 |
|---|---|---|---|
| 중부 (Central) | 엘더우드 | 1 | 1–12 |
| 중부 | 문섀도우 | 2 | 13–24 |
| 중부 | 미스트폴 | 3 | 25–36 |
| 북부 (North) | 프로스트하임 | 4 | 37–48 |
| 북부 | 스톤가드 | 5 | 49–60 |
| 북부 | 그레이브홀 | 6 | 61–72 |
| 남부 (South) | 데몬폴 | 7 | 73–84 |
| 남부 | 데드크라운 | 8 | 85–96 |
| 남부 | 어비스게이트 | 9 | 97–100 |
| 엘프 · 달빛숲 | 실바렌 | 10 | 100–111 |
| 엘프 · 달빛숲 | 이슬가 | 11 | 112–123 |
| 엘프 · 달빛숲 | 반딧불골 | 12 | 124–135 |
| 엘프 · 은빛고원 | 서리잎 | 13 | 136–147 |
| 엘프 · 은빛고원 | 별무리 | 14 | 148–159 |
| 엘프 · 은빛고원 | 안개샘 | 15 | 160–171 |
| 엘프 · 고대수림 | 이끼문 | 16 | 172–183 |
| 엘프 · 고대수림 | 덩굴다리 | 17 | 184–195 |
| 엘프 · 고대수림 | 황혼잎 | 18 | 196–200 |
| 오크 · 붉은초원 | 피의깃발 | 19 | 200–211 |
| 오크 · 붉은초원 | 뼈문 | 20 | 212–223 |
| 오크 · 붉은초원 | 북소리골 | 21 | 224–235 |
| 오크 · 철엄니 고원 | 잿가루 | 22 | 236–247 |
| 오크 · 철엄니 고원 | 쇠사슬 | 23 | 248–259 |
| 오크 · 철엄니 고원 | 늑대이빨 | 24 | 260–271 |
| 오크 · 잿불협곡 | 용암목 | 25 | 272–283 |
| 오크 · 잿불협곡 | 해골능 | 26 | 284–295 |
| 오크 · 잿불협곡 | 검은굴 | 27 | 296–300 |

## 3. 퇴치 미션 — 마을별 몬스터

카탈로그 id: `q_exterminate` (`uses_village_exterminate: true`).  
게시판 표시명·설명·풀은 `quests.json` → `village_exterminate`로 마을마다 덮어쓴다.

| 지역 | 마을 | 표시명 | primary 몬스터 |
|---|---|---|---|
| 중부 | elderwood | 숲 고블린 퇴치 | forest_goblin, field_rat_pack |
| 중부 | moonshadow | 늪늑대 퇴치 | swamp_wolf, shell_warrior |
| 중부 | mistfall | 폐허 망령 퇴치 | ruin_wraith, black_iron_orc |
| 북부 | frostheim | 사막 약탈자 퇴치 | desert_raider, sand_tracker |
| 북부 | stoneguard | 화염 도마뱀 퇴치 | flame_lizard, ember_shaman |
| 북부 | gravehall | 심연 잠복자 퇴치 | abyss_lurker, abyss_priest |
| 남부 | demonfall | 전쟁 골렘 퇴치 | ancient_war_golem, cursed_knight |
| 남부 | deadcrown | 폭풍 비룡 퇴치 | storm_wyvern, chaos_sorcerer |
| 남부 | abyssgate | 공허 파수 퇴치 | end_sentinel, void_hunter |
| 엘프 | silvaren | 숲 정령 퇴치 | elf_forest_goblin, elf_field_rat_pack |
| 엘프 | dewmere | 나무껍질 수호자 퇴치 | elf_shell_warrior, elf_swamp_wolf |
| 엘프 | fireflyhollow | 은빛 창병 퇴치 | elf_black_iron_orc, elf_ruin_wraith |
| 엘프 | frostleaf | 수정 궁수 퇴치 | elf_sand_tracker, elf_desert_raider |
| 엘프 | starmoss | 달빛 주술사 퇴치 | elf_ember_shaman, elf_flame_lizard |
| 엘프 | mistwell | 세계수 사제 퇴치 | elf_abyss_priest, elf_abyss_lurker |
| 엘프 | mossgate | 덩굴 기사 퇴치 | elf_cursed_knight, elf_ancient_war_golem |
| 엘프 | vinebridge | 황혼 술사 퇴치 | elf_chaos_sorcerer, elf_storm_wyvern |
| 엘프 | duskleaf | 달그림자 사냥꾼 퇴치 | elf_void_hunter, elf_end_sentinel |
| 오크 | bloodbanner | 오크 정찰병 퇴치 | orc_forest_goblin, orc_field_rat_pack |
| 오크 | bonegate | 뼈갑 전사 퇴치 | orc_shell_warrior, orc_swamp_wolf |
| 오크 | drumhollow | 철퇴 오크 퇴치 | orc_black_iron_orc, orc_ruin_wraith |
| 오크 | ashdust | 뼈 투창병 퇴치 | orc_sand_tracker, orc_desert_raider |
| 오크 | chaincamp | 잿불 주술사 퇴치 | orc_ember_shaman, orc_flame_lizard |
| 오크 | wolffang | 해골 사제 퇴치 | orc_abyss_priest, orc_abyss_lurker |
| 오크 | lavawood | 피의 기사 퇴치 | orc_cursed_knight, orc_ancient_war_golem |
| 오크 | skullridge | 혼돈 주술사 퇴치 | orc_chaos_sorcerer, orc_storm_wyvern |
| 오크 | blackmaw | 잿불 사냥꾼 퇴치 | orc_void_hunter, orc_end_sentinel |

퇴치 미션은 **primary 풀만** 사용한다(사냥 풀 혼합 없음).

## 4. 네 미션 (뒤로 갈수록 난이도↑)

| 순서 | ID | 타입 | difficulty | 기본 금 | 기본 명성 | 완료 |
|---|---|---|---|---|---|---|
| 1 | `q_exterminate` | combat_score | 1 | 750 | 12 | 7칸 + 처치 스코어 |
| 2 | `q_herb` | traverse | 2 | 520 | 9 | 7칸 완주 |
| 3 | `q_escort` | escort | 3 | 1400 | 22 | 7칸 완주 |
| 4 | `q_ruins` | scout | 4 | 2400 | 36 | 7칸 완주 (최고 난이도) |

실제 지급 = `round(base × village_band_mult[design_village])`.

이 미션 명성은 여관 영입에도 쓰인다. 마을 4종을 1회씩 클리어한 명성 합 + 시작 명성 10이 그 마을 여관 상한이다. 실제 영입 명성은 후보 CP에 따라 그 상한보다 낮아질 수 있다. 규칙은 `GuildMaster_Inn_Scouts_v1.0.md`를 따른다.

### 4.1 퀘스트 난이도 → 적 레벨

마을 사냥 `rec_level`~`rec_level_max` 구간에서 `quest_level_t_by_difficulty`로 보간한다.

| difficulty | t | 의미 |
|---|---|---|
| 1 | 0.15 | 밴드 초반 |
| 2 | 0.40 | |
| 3 | 0.70 | |
| 4 | 0.95 | 밴드 상단 (가장 강함) |

`enemy_level = round(rec_min + (rec_max − rec_min) × t)` (1–레벨 상한 clamp. 상한은 1000).

같은 마을에서: 퇴치 < 약초 < 호위 < 폐허 정찰 레벨.

### 4.2 칸당 몬스터 수

일반 전투는 **1칸 3마리**에서 시작해, 칸이 진행될수록 수가 늘고 **6칸에서 최대 10마리**다. 마을 밴드·퀘스트 난이도는 수에 넣지 않고 레벨·점수·보상에만 반영한다.

`count(tile) = round(3 + (tile − 1) / 5 × 7)` (1–6칸, 3–10 clamp).

| 칸 | 몬스터 수 |
|---|---|
| 1 | 3 |
| 2 | 4 |
| 3 | 6 |
| 4 | 7 |
| 5 | 9 |
| 6 | 10 |
| 7 (보스) | 마을 보스 + 부하 3 |

| design_village | Score/kill | 보상 배율 |
|---|---|---|
| 1 | 12 | ×1.0 |
| 2 | 16 | ×1.25 |
| 3 | 22 | ×1.5 |
| 4 | 28 | ×1.75 |
| 5 | 36 | ×2.0 |
| 6 | 44 | ×2.3 |
| 7 | 54 | ×2.7 |
| 8 | 66 | ×3.1 |
| 9 | 80 | ×3.6 |

`enemies_per_tile_by_band`와 `quest_enemy_bonus_by_difficulty`는 이전 칸당 고정 수 표이며, 현재 스폰 수에는 쓰지 않는다.

### 4.3 스탯 스케일

전투 스폰 시 `MonsterStatCalculator.build_enemy_def`에 `enemy_level`을 넣어 HP/ATK/DEF 등을 재산출한다 (Stats v1.2).

재수행(`level_bonus` = 이전 클리어 수):
- 일반 몹 레벨은 기존처럼 +1/회.
- 마을 보스는 고정 테이블에 같은 레벨 곡선(HP +22%/회, ATK +12%/회, DEF +0.8/회)을 적용한다.
- 엘더우드 미션 보스는 ATK·MATK가 1.7배다(`data/quests.json`의 `mission_boss_damage_mult`, 마을 번호별). HP와 사냥·던전 보스는 그대로다. 시뮬레이션(시드 1·2)에서 1.5배는 한 번도 지지 않았고, 2배는 전멸이 반복됐다. 1.7배는 두 번 쟀다. 첫 측정은 보스전 17번 중 4번 전멸, 사냥 전투 타이밍 변경(#365)을 합친 뒤에는 시드 2가 6번 중 0번, 시드 1이 24번 중 14번 전멸이다. 전멸은 대부분 보스가 강해지는 재도전에서 났다. 문섀도우는 1배에서도 파티가 전멸해 올리지 않았다.
- 첫 수행은 전부 일반. 재수행부터 뒤쪽 칸에 강화가 섞이고, 3회차 이후 6·7칸 일부는 엘리트가 된다.

## 5. 약초 / 호위 / 정찰 풀

퇴치 외 미션은 **해당 마을 사냥 `monster_pool`만** 사용한다. 다른 마을 몬스터는 넣지 않는다. 마을이 바뀌면 풀도 바뀐다. 처치 경험치는 `GuildMaster_Leveling_Balance_v1.0.md`를 따른다.

## 6. 플레이 흐름

1. 마을 의뢰 게시판 → 수락 → `mission_run`(7 tiles, 최종 칸=`village_boss_links.boss_id`) 저장  
2. **미션 수행** → `SceneRouter.go_mission` → combat + 미션 BG  
3. 승리 → 전진 패드 → 다음 칸  
4. 최종 보스 처치 → 미션 클리어 → 전투 결과 서머리(금/EXP/명성) → 맵 초기화(`clear_count++`, 다음 몹 Lv = base+clear_count)  
5. 게시판 **재도전**(최대 5회) 또는 마을 복귀  

### 6.1 의뢰 게시판 화면

- 의뢰 4종을 **2열 2행 카드**로 한 화면에 모두 보여준다. 스크롤은 없다.
- 카드 배경은 의뢰별 흐린 그림이다(`quests.json`의 `card_art`). 퇴치 배경은 모든 마을이 고블린 그림을 함께 쓴다. 마을별 그림은 보류.
- 카드 아래 보상 줄에 **골드 · 명성 · 경험치(1인당)**를 크게 표시한다. 마을 배율은 금액에 반영하고 따로 적지 않는다.
- 경험치는 미션 완료 경험치만 표시한다. 재도전은 50%를 적용한 값이다. 처치·보스 경험치와 밴드 최고 레벨 길드원의 20% 규칙은 표시값에 넣지 않는다.
- 버튼은 상태에 따라 수락 / 미션 수행 / 재도전 / 최대 완료로 바뀐다.
- 마우스를 올린 카드는 0.25초 동안 배경 그림이 1.1배로 커지고 밝아지며 윤곽선이 밝은 금색이 된다. 글자와 버튼은 움직이지 않는다.

## 7. 소스

| 파일 | 역할 |
|---|---|
| `data/quests.json` | 카탈로그·밴드 표·village_exterminate |
| `data/world/village_boss_links.json` | 마을 → design_village / hunt |
| `data/design/monster_stats.json` | 레벨 스탯 공식 |
| `scripts/core/game_state.gd` | mission API · localize · level |
| `scripts/combat/combat_manager.gd` | mission spawn + level scale |
| `scripts/ui/facility_screen.gd` | 게시판 UI |
| `scripts/core/validate_mission.gd` | headless 검증 |

## 8. 검증

```bash
godot4 --headless --path . -s res://scripts/core/validate_mission.gd
```
