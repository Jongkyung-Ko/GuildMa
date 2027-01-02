# 룩 키트 매칭표

비슷한 외형의 멤버는 같은 `look_id`를 공유한다. 초상은 그대로 두고, 전투·길드홀 시트만 키트 단위로 늘린다.

## 해석 순서

1. 멤버에 이미 있는 `sprite_dir` 시트가 있으면 그 시트를 쓴다. 시작 17명의 고유 모션은 유지된다.
2. 없으면 `look_id` 키트의 `combat_dir`에 `combat_00.png`가 있을 때만 그 시트를 쓴다.
3. 키트 시트가 없으면 직군 기본 시트로 돌아간다. 궁수 키트 `elf_dps_bow` / `orc_dps_bow`는 시트가 없어 직군 시트를 유지한다.
4. 인간 점령 길드원은 가까운 기존 인간 키트로 분류만 하고, 직군 기본 시트를 유지한다. 벤치 고유 시트를 점령 길드에 바로 입히면 공성 화면이 바뀌기 때문이다. 공유 엘프·오크 키트는 `owner_ids`가 비어 있어 매칭된 초상 전원이 같은 시트를 쓴다.

## 전투 시트 잘림 보정

원본 스트립을 고정 폭으로 자르면서 지팡이 불꽃·머리카락·망토가 이웃 프레임에 섞였고, 그 조각까지 포함해 가운데 정렬되어 공격 때 몸이 밀렸다. `tools/repair_combat_frames.py`가 조각을 원래 프레임으로 돌려놓고 발 위치를 0번 프레임에 맞춘다.

- 엘프·오크 키트는 사람 시트와 같은 자리에서 잘려 있어 같은 설정을 쓴다.
- 소렌·퀼·이솔데·브람·힐다·오린·보스는 1번 프레임 원화의 머리나 장비가 0번과 달라, 0번에서 상체를 1px 내린 그림을 1번으로 쓴다. 종족 키트도 같다.
- 보스는 공격·스킬 그림에 모두 있는 붉은 스카프를 대기에도 쓴다(원화 1번 기준). 브람·힐다·오린은 걷기·피격·공격 마무리 프레임에 빠진 방패·칼·망치를 대기 그림에서 옮겨 넣는다(`GEAR`).
- 전투 시트를 바꾸면 `scripts/tools/build_member_skill_frames.py`(사람 길드원), `tools/build_race_skill_frames.py`(엘프·오크), `tools/build_skill_cast_sheets.py` 순서로 다시 만든다. 사람 길드원 시전은 `capture_member_casts.gd`로 확인한다.
- 시전 그림의 몸은 `sprite_pivots.json`의 발 기준점에 맞춘다. 그림 폭 가운데에 맞추면 지팡이나 방패 때문에 몸이 밀린다.
- `validate_sprite_align.gd`가 잘린 단면과 발 밀림을 검사한다. 무기나 방패가 땅에 닿는 시트는 발 밀림 자동 검사에서 빠지므로 `capture_attack_frames.gd` 캡처로 확인한다.

## 키트 목록

| look_id | 이름 | 종족 | 직군 | 상태 | 시트 |
|---|---|---|---|---|---|
| `human_lord_aren` | 아렌 | human | lord | 준비됨 | `res://assets/sprites/characters/lord` |
| `human_tank_garen` | 가렌 | human | tank | 준비됨 | `res://assets/sprites/characters/tank` |
| `human_dps_risa` | 리사 | human | dps | 준비됨 | `res://assets/sprites/characters/dps` |
| `human_healer_seira` | 세이라 | human | healer | 준비됨 | `res://assets/sprites/characters/healer` |
| `human_mage_kai` | 카이 | human | mage | 준비됨 | `res://assets/sprites/characters/mage` |
| `human_tank_bram` | 브람 | human | tank | 준비됨 | `res://assets/sprites/characters/motion_drafts/tank_bram` |
| `human_tank_hilda` | 힐다 | human | tank | 준비됨 | `res://assets/sprites/characters/motion_drafts/tank_hilda` |
| `human_tank_orin` | 오린 | human | tank | 준비됨 | `res://assets/sprites/characters/motion_drafts/tank_orin` |
| `human_dps_nera` | 네라 | human | dps | 준비됨 | `res://assets/sprites/characters/motion_drafts/dps_nera` |
| `human_dps_voss` | 보스 | human | dps | 준비됨 | `res://assets/sprites/characters/motion_drafts/dps_voss` |
| `human_dps_soren` | 소렌 | human | dps | 준비됨 | `res://assets/sprites/characters/motion_drafts/dps_soren` |
| `human_healer_mira` | 미라 | human | healer | 준비됨 | `res://assets/sprites/characters/motion_drafts/healer_mira` |
| `human_healer_lune` | 루네 | human | healer | 준비됨 | `res://assets/sprites/characters/motion_drafts/healer_lune` |
| `human_healer_theo` | 테오 | human | healer | 준비됨 | `res://assets/sprites/characters/motion_drafts/healer_theo` |
| `human_mage_ysolde` | 이솔데 | human | mage | 준비됨 | `res://assets/sprites/characters/motion_drafts/mage_ysolde` |
| `human_mage_quill` | 퀼 | human | mage | 준비됨 | `res://assets/sprites/characters/motion_drafts/mage_quill` |
| `human_mage_nia` | 니아 | human | mage | 준비됨 | `res://assets/sprites/characters/motion_drafts/mage_nia` |
| `elf_lord_crown` | 엘프 왕관 군주 | elf | lord | 준비됨 | `res://assets/sprites/characters/look_kits/elf_lord_crown` |
| `elf_lord_fur` | 엘프 모피 군주 | elf | lord | 준비됨 | `res://assets/sprites/characters/look_kits/elf_lord_fur` |
| `elf_tank_heavy` | 엘프 중갑 | elf | tank | 준비됨 | `res://assets/sprites/characters/look_kits/elf_tank_heavy` |
| `elf_tank_guard` | 엘프 수호 | elf | tank | 준비됨 | `res://assets/sprites/characters/look_kits/elf_tank_guard` |
| `elf_dps_blade` | 엘프 쌍검 | elf | dps | 준비됨 | `res://assets/sprites/characters/look_kits/elf_dps_blade` |
| `elf_dps_bow` | 엘프 궁수 | elf | dps | 시트 대기 | `res://assets/sprites/characters/look_kits/elf_dps_bow` |
| `elf_healer_light` | 엘프 월광 사제 | elf | healer | 준비됨 | `res://assets/sprites/characters/look_kits/elf_healer_light` |
| `elf_healer_elder` | 엘프 숲 사제 | elf | healer | 준비됨 | `res://assets/sprites/characters/look_kits/elf_healer_elder` |
| `elf_mage_adept` | 엘프 비전 마도 | elf | mage | 준비됨 | `res://assets/sprites/characters/look_kits/elf_mage_adept` |
| `elf_mage_elder` | 엘프 바람 현자 | elf | mage | 준비됨 | `res://assets/sprites/characters/look_kits/elf_mage_elder` |
| `orc_lord_crown` | 오크 왕관 족장 | orc | lord | 준비됨 | `res://assets/sprites/characters/look_kits/orc_lord_crown` |
| `orc_lord_fur` | 오크 모피 족장 | orc | lord | 준비됨 | `res://assets/sprites/characters/look_kits/orc_lord_fur` |
| `orc_tank_heavy` | 오크 중갑 | orc | tank | 준비됨 | `res://assets/sprites/characters/look_kits/orc_tank_heavy` |
| `orc_tank_guard` | 오크 돌격 | orc | tank | 준비됨 | `res://assets/sprites/characters/look_kits/orc_tank_guard` |
| `orc_dps_blade` | 오크 쌍도끼 | orc | dps | 준비됨 | `res://assets/sprites/characters/look_kits/orc_dps_blade` |
| `orc_dps_bow` | 오크 궁수 | orc | dps | 시트 대기 | `res://assets/sprites/characters/look_kits/orc_dps_bow` |
| `orc_healer_light` | 오크 토템 주술 | orc | healer | 준비됨 | `res://assets/sprites/characters/look_kits/orc_healer_light` |
| `orc_healer_elder` | 오크 혈술사 | orc | healer | 준비됨 | `res://assets/sprites/characters/look_kits/orc_healer_elder` |
| `orc_mage_adept` | 오크 흑마 | orc | mage | 준비됨 | `res://assets/sprites/characters/look_kits/orc_mage_adept` |
| `orc_mage_elder` | 오크 화염술 | orc | mage | 준비됨 | `res://assets/sprites/characters/look_kits/orc_mage_elder` |

키트 37개. 준비된 인간 시트 17개, 준비된 엘프 시트 9개, 준비된 오크 시트 9개. 궁수 키트 `elf_dps_bow` / `orc_dps_bow`는 현재 점령 초상에 활 사용자가 없어 예약만 해 둔다. 엘프·오크 전투 시트 18종은 약 3.0MB이며, 초상마다 시트를 두지 않는다.

## 시작 길드원

| member_id | 이름 | look_id | 현재 시트 |
|---|---|---|---|
| m_lord | 아렌 | human_lord_aren | 직군 lord |
| m_tank | 가렌 | human_tank_garen | 직군 tank |
| m_dps | 리사 | human_dps_risa | 직군 dps |
| m_healer | 세이라 | human_healer_seira | 직군 healer |
| m_mage | 카이 | human_mage_kai | 직군 mage |
| m_bram | 브람 | human_tank_bram | motion_drafts/tank_bram |
| m_nera | 네라 | human_dps_nera | motion_drafts/dps_nera |
| m_mira | 미라 | human_healer_mira | motion_drafts/healer_mira |
| m_ysolde | 이솔데 | human_mage_ysolde | motion_drafts/mage_ysolde |
| m_hilda | 힐다 | human_tank_hilda | motion_drafts/tank_hilda |
| m_voss | 보스 | human_dps_voss | motion_drafts/dps_voss |
| m_lune | 루네 | human_healer_lune | motion_drafts/healer_lune |
| m_quill | 퀼 | human_mage_quill | motion_drafts/mage_quill |
| m_orin | 오린 | human_tank_orin | motion_drafts/tank_orin |
| m_soren | 소렌 | human_dps_soren | motion_drafts/dps_soren |
| m_theo | 테오 | human_healer_theo | motion_drafts/healer_theo |
| m_nia | 니아 | human_mage_nia | motion_drafts/mage_nia |

## 외형 계열

점령 길드 초상은 파일은 달라도 슬롯 구도가 세 계열로 같다. 같은 슬롯 번호는 종족만 바뀐 같은 실루엣이다.

| 계열 | 인간 | 엘프 | 오크 | 군주 |
|---|---|---|---|---|
| A 철갑 | 엘드리아 / 아이언월 | 루나실 / 달빛맹약 | 카르가쉬 / 철엄니 | 왕관 남성 |
| B 모피 | 아이스크라운 / 프로스트월 | 아르카디아 / 은빛성약 | 모르둠 / 잿불군단 | 모피 여성 |
| C 흑갑 | 어비스컬 / 어비스가드 | 실피드 / 고대수호 | 그롬가르 / 붉은깃발 | 왕관 남성 |

인간 모험가 128명은 초상이 없어 직군 기본 키트를 쓴다. 엘프·오크 모험가 256명은 점령 길드 초상을 재사용하므로 아래 초상 표가 그대로 적용된다. 점령 길드 초상 459장 중 모험가 풀에 없는 장도 같은 표로 분류한다.

### 탱커

| 계열 | 슬롯 | 외형 | 엘프 look_id | 오크 look_id | 인간 최근접 look_id |
|---|---|---|---|---|---|
| A | 01 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| A | 02 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| A | 03 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| A | 04 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_hilda` |
| A | 05 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| A | 06 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| A | 07 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| A | 08 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| A | 09 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| A | 10 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| A | 11 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| A | 12 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| B | 01 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| B | 02 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| B | 03 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| B | 04 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| B | 05 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| B | 06 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| B | 07 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| B | 08 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| B | 09 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_hilda` |
| B | 10 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| B | 11 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| B | 12 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| C | 01 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| C | 02 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| C | 03 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| C | 04 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| C | 05 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| C | 06 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| C | 07 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| C | 08 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| C | 09 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |
| C | 10 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| C | 11 | 중갑·수염·장년 | `elf_tank_heavy` | `orc_tank_heavy` | `human_tank_garen` |
| C | 12 | 경장·청년·여성 | `elf_tank_guard` | `orc_tank_guard` | `human_tank_bram` |

### 딜러

| 계열 | 슬롯 | 외형 | 엘프 look_id | 오크 look_id | 인간 최근접 look_id |
|---|---|---|---|---|---|
| A | 01 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| A | 02 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| A | 03 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| A | 04 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| A | 05 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| A | 06 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| A | 07 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| A | 08 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| A | 09 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| A | 10 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| A | 11 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| A | 12 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| A | 13 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| A | 14 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| B | 01 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| B | 02 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| B | 03 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| B | 04 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| B | 05 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| B | 06 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| B | 07 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| B | 08 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| B | 09 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| B | 10 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| B | 11 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| B | 12 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| B | 13 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| B | 14 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| C | 01 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| C | 02 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| C | 03 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| C | 04 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| C | 05 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| C | 06 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| C | 07 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| C | 08 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| C | 09 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| C | 10 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| C | 11 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| C | 12 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_nera` |
| C | 13 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |
| C | 14 | 근접 쌍검·도검 | `elf_dps_blade` | `orc_dps_blade` | `human_dps_voss` |

### 힐러

| 계열 | 슬롯 | 외형 | 엘프 look_id | 오크 look_id | 인간 최근접 look_id |
|---|---|---|---|---|---|
| A | 01 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_seira` |
| A | 02 | 남성·연장 사제 | `elf_healer_elder` | `orc_healer_elder` | `human_healer_theo` |
| A | 03 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_lune` |
| A | 04 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_mira` |
| A | 05 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_seira` |
| A | 06 | 남성·연장 사제 | `elf_healer_elder` | `orc_healer_elder` | `human_healer_theo` |
| A | 07 | 남성·연장 사제 | `elf_healer_elder` | `orc_healer_elder` | `human_healer_theo` |
| A | 08 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_seira` |
| A | 09 | 남성·연장 사제 | `elf_healer_elder` | `orc_healer_elder` | `human_healer_theo` |
| A | 10 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_lune` |
| A | 11 | 남성·연장 사제 | `elf_healer_elder` | `orc_healer_elder` | `human_healer_theo` |
| A | 12 | 남성·연장 사제 | `elf_healer_elder` | `orc_healer_elder` | `human_healer_theo` |
| B | 01 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_mira` |
| B | 02 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_seira` |
| B | 03 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_lune` |
| B | 04 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_seira` |
| B | 05 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_mira` |
| B | 06 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_seira` |
| B | 07 | 남성·연장 사제 | `elf_healer_elder` | `orc_healer_elder` | `human_healer_theo` |
| B | 08 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_lune` |
| B | 09 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_mira` |
| B | 10 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_seira` |
| B | 11 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_lune` |
| B | 12 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_lune` |
| C | 01 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_mira` |
| C | 02 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_lune` |
| C | 03 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_lune` |
| C | 04 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_seira` |
| C | 05 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_seira` |
| C | 06 | 남성·연장 사제 | `elf_healer_elder` | `orc_healer_elder` | `human_healer_theo` |
| C | 07 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_seira` |
| C | 08 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_mira` |
| C | 09 | 남성·연장 사제 | `elf_healer_elder` | `orc_healer_elder` | `human_healer_theo` |
| C | 10 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_seira` |
| C | 11 | 남성·연장 사제 | `elf_healer_elder` | `orc_healer_elder` | `human_healer_theo` |
| C | 12 | 밝은 사제복 | `elf_healer_light` | `orc_healer_light` | `human_healer_lune` |

### 마법사

| 계열 | 슬롯 | 외형 | 엘프 look_id | 오크 look_id | 인간 최근접 look_id |
|---|---|---|---|---|---|
| A | 01 | 연장·수염 마도사 | `elf_mage_elder` | `orc_mage_elder` | `human_mage_quill` |
| A | 02 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_ysolde` |
| A | 03 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_kai` |
| A | 04 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_kai` |
| A | 05 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_nia` |
| A | 06 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_ysolde` |
| A | 07 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_kai` |
| A | 08 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_ysolde` |
| A | 09 | 연장·수염 마도사 | `elf_mage_elder` | `orc_mage_elder` | `human_mage_quill` |
| A | 10 | 연장·수염 마도사 | `elf_mage_elder` | `orc_mage_elder` | `human_mage_quill` |
| A | 11 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_ysolde` |
| A | 12 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_kai` |
| B | 01 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_kai` |
| B | 02 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_nia` |
| B | 03 | 연장·수염 마도사 | `elf_mage_elder` | `orc_mage_elder` | `human_mage_quill` |
| B | 04 | 연장·수염 마도사 | `elf_mage_elder` | `orc_mage_elder` | `human_mage_quill` |
| B | 05 | 연장·수염 마도사 | `elf_mage_elder` | `orc_mage_elder` | `human_mage_quill` |
| B | 06 | 연장·수염 마도사 | `elf_mage_elder` | `orc_mage_elder` | `human_mage_quill` |
| B | 07 | 연장·수염 마도사 | `elf_mage_elder` | `orc_mage_elder` | `human_mage_quill` |
| B | 08 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_kai` |
| B | 09 | 연장·수염 마도사 | `elf_mage_elder` | `orc_mage_elder` | `human_mage_quill` |
| B | 10 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_ysolde` |
| B | 11 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_nia` |
| B | 12 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_kai` |
| C | 01 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_kai` |
| C | 02 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_kai` |
| C | 03 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_kai` |
| C | 04 | 연장·수염 마도사 | `elf_mage_elder` | `orc_mage_elder` | `human_mage_quill` |
| C | 05 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_kai` |
| C | 06 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_ysolde` |
| C | 07 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_ysolde` |
| C | 08 | 연장·수염 마도사 | `elf_mage_elder` | `orc_mage_elder` | `human_mage_quill` |
| C | 09 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_kai` |
| C | 10 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_ysolde` |
| C | 11 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_kai` |
| C | 12 | 젊은 마도사 | `elf_mage_adept` | `orc_mage_adept` | `human_mage_nia` |

### 군주

| 계열 | 외형 | 엘프 look_id | 오크 look_id | 인간 최근접 look_id |
|---|---|---|---|---|
| A | 왕관 남성 군주 | `elf_lord_crown` | `orc_lord_crown` | `human_lord_aren` |
| B | 모피 여성 군주 | `elf_lord_fur` | `orc_lord_fur` | `human_lord_aren` |
| C | 왕관 남성 군주 | `elf_lord_crown` | `orc_lord_crown` | `human_lord_aren` |

## 초상 파일별 look_id

| 초상 | 길드 | look_id | 외형 |
|---|---|---|---|
| `abysscal_dps_01` | 어비스가드 | `human_dps_nera` | 근접 쌍검·도검 |
| `abysscal_dps_02` | 어비스가드 | `human_dps_nera` | 근접 쌍검·도검 |
| `abysscal_dps_03` | 어비스가드 | `human_dps_voss` | 근접 쌍검·도검 |
| `abysscal_dps_04` | 어비스가드 | `human_dps_voss` | 근접 쌍검·도검 |
| `abysscal_dps_05` | 어비스가드 | `human_dps_nera` | 근접 쌍검·도검 |
| `abysscal_dps_06` | 어비스가드 | `human_dps_nera` | 근접 쌍검·도검 |
| `abysscal_dps_07` | 어비스가드 | `human_dps_nera` | 근접 쌍검·도검 |
| `abysscal_dps_08` | 어비스가드 | `human_dps_nera` | 근접 쌍검·도검 |
| `abysscal_dps_09` | 어비스가드 | `human_dps_voss` | 근접 쌍검·도검 |
| `abysscal_dps_10` | 어비스가드 | `human_dps_nera` | 근접 쌍검·도검 |
| `abysscal_dps_11` | 어비스가드 | `human_dps_voss` | 근접 쌍검·도검 |
| `abysscal_dps_12` | 어비스가드 | `human_dps_nera` | 근접 쌍검·도검 |
| `abysscal_dps_13` | 어비스가드 | `human_dps_voss` | 근접 쌍검·도검 |
| `abysscal_dps_14` | 어비스가드 | `human_dps_voss` | 근접 쌍검·도검 |
| `abysscal_healer_01` | 어비스가드 | `human_healer_mira` | 밝은 사제복 |
| `abysscal_healer_02` | 어비스가드 | `human_healer_lune` | 밝은 사제복 |
| `abysscal_healer_03` | 어비스가드 | `human_healer_lune` | 밝은 사제복 |
| `abysscal_healer_04` | 어비스가드 | `human_healer_seira` | 밝은 사제복 |
| `abysscal_healer_05` | 어비스가드 | `human_healer_seira` | 밝은 사제복 |
| `abysscal_healer_06` | 어비스가드 | `human_healer_theo` | 남성·연장 사제 |
| `abysscal_healer_07` | 어비스가드 | `human_healer_seira` | 밝은 사제복 |
| `abysscal_healer_08` | 어비스가드 | `human_healer_mira` | 밝은 사제복 |
| `abysscal_healer_09` | 어비스가드 | `human_healer_theo` | 남성·연장 사제 |
| `abysscal_healer_10` | 어비스가드 | `human_healer_seira` | 밝은 사제복 |
| `abysscal_healer_11` | 어비스가드 | `human_healer_theo` | 남성·연장 사제 |
| `abysscal_healer_12` | 어비스가드 | `human_healer_lune` | 밝은 사제복 |
| `abysscal_lord` | 어비스가드 | `human_lord_aren` | 왕관 남성 군주 |
| `abysscal_mage_01` | 어비스가드 | `human_mage_kai` | 젊은 마도사 |
| `abysscal_mage_02` | 어비스가드 | `human_mage_kai` | 젊은 마도사 |
| `abysscal_mage_03` | 어비스가드 | `human_mage_kai` | 젊은 마도사 |
| `abysscal_mage_04` | 어비스가드 | `human_mage_quill` | 연장·수염 마도사 |
| `abysscal_mage_05` | 어비스가드 | `human_mage_kai` | 젊은 마도사 |
| `abysscal_mage_06` | 어비스가드 | `human_mage_ysolde` | 젊은 마도사 |
| `abysscal_mage_07` | 어비스가드 | `human_mage_ysolde` | 젊은 마도사 |
| `abysscal_mage_08` | 어비스가드 | `human_mage_quill` | 연장·수염 마도사 |
| `abysscal_mage_09` | 어비스가드 | `human_mage_kai` | 젊은 마도사 |
| `abysscal_mage_10` | 어비스가드 | `human_mage_ysolde` | 젊은 마도사 |
| `abysscal_mage_11` | 어비스가드 | `human_mage_kai` | 젊은 마도사 |
| `abysscal_mage_12` | 어비스가드 | `human_mage_nia` | 젊은 마도사 |
| `abysscal_tank_01` | 어비스가드 | `human_tank_bram` | 경장·청년·여성 |
| `abysscal_tank_02` | 어비스가드 | `human_tank_bram` | 경장·청년·여성 |
| `abysscal_tank_03` | 어비스가드 | `human_tank_garen` | 중갑·수염·장년 |
| `abysscal_tank_04` | 어비스가드 | `human_tank_bram` | 경장·청년·여성 |
| `abysscal_tank_05` | 어비스가드 | `human_tank_bram` | 경장·청년·여성 |
| `abysscal_tank_06` | 어비스가드 | `human_tank_garen` | 중갑·수염·장년 |
| `abysscal_tank_07` | 어비스가드 | `human_tank_garen` | 중갑·수염·장년 |
| `abysscal_tank_08` | 어비스가드 | `human_tank_bram` | 경장·청년·여성 |
| `abysscal_tank_09` | 어비스가드 | `human_tank_bram` | 경장·청년·여성 |
| `abysscal_tank_10` | 어비스가드 | `human_tank_garen` | 중갑·수염·장년 |
| `abysscal_tank_11` | 어비스가드 | `human_tank_garen` | 중갑·수염·장년 |
| `abysscal_tank_12` | 어비스가드 | `human_tank_bram` | 경장·청년·여성 |
| `arcadia_dps_01` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_dps_02` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_dps_03` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_dps_04` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_dps_05` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_dps_06` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_dps_07` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_dps_08` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_dps_09` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_dps_10` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_dps_11` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_dps_12` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_dps_13` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_dps_14` | 은빛성약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `arcadia_healer_01` | 은빛성약 | `elf_healer_light` | 밝은 사제복 |
| `arcadia_healer_02` | 은빛성약 | `elf_healer_light` | 밝은 사제복 |
| `arcadia_healer_03` | 은빛성약 | `elf_healer_light` | 밝은 사제복 |
| `arcadia_healer_04` | 은빛성약 | `elf_healer_light` | 밝은 사제복 |
| `arcadia_healer_05` | 은빛성약 | `elf_healer_light` | 밝은 사제복 |
| `arcadia_healer_06` | 은빛성약 | `elf_healer_light` | 밝은 사제복 |
| `arcadia_healer_07` | 은빛성약 | `elf_healer_elder` | 남성·연장 사제 |
| `arcadia_healer_08` | 은빛성약 | `elf_healer_light` | 밝은 사제복 |
| `arcadia_healer_09` | 은빛성약 | `elf_healer_light` | 밝은 사제복 |
| `arcadia_healer_10` | 은빛성약 | `elf_healer_light` | 밝은 사제복 |
| `arcadia_healer_11` | 은빛성약 | `elf_healer_light` | 밝은 사제복 |
| `arcadia_healer_12` | 은빛성약 | `elf_healer_light` | 밝은 사제복 |
| `arcadia_lord` | 은빛성약 | `elf_lord_fur` | 모피 여성 군주 |
| `arcadia_mage_01` | 은빛성약 | `elf_mage_adept` | 젊은 마도사 |
| `arcadia_mage_02` | 은빛성약 | `elf_mage_adept` | 젊은 마도사 |
| `arcadia_mage_03` | 은빛성약 | `elf_mage_elder` | 연장·수염 마도사 |
| `arcadia_mage_04` | 은빛성약 | `elf_mage_elder` | 연장·수염 마도사 |
| `arcadia_mage_05` | 은빛성약 | `elf_mage_elder` | 연장·수염 마도사 |
| `arcadia_mage_06` | 은빛성약 | `elf_mage_elder` | 연장·수염 마도사 |
| `arcadia_mage_07` | 은빛성약 | `elf_mage_elder` | 연장·수염 마도사 |
| `arcadia_mage_08` | 은빛성약 | `elf_mage_adept` | 젊은 마도사 |
| `arcadia_mage_09` | 은빛성약 | `elf_mage_elder` | 연장·수염 마도사 |
| `arcadia_mage_10` | 은빛성약 | `elf_mage_adept` | 젊은 마도사 |
| `arcadia_mage_11` | 은빛성약 | `elf_mage_adept` | 젊은 마도사 |
| `arcadia_mage_12` | 은빛성약 | `elf_mage_adept` | 젊은 마도사 |
| `arcadia_tank_01` | 은빛성약 | `elf_tank_guard` | 경장·청년·여성 |
| `arcadia_tank_02` | 은빛성약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `arcadia_tank_03` | 은빛성약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `arcadia_tank_04` | 은빛성약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `arcadia_tank_05` | 은빛성약 | `elf_tank_guard` | 경장·청년·여성 |
| `arcadia_tank_06` | 은빛성약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `arcadia_tank_07` | 은빛성약 | `elf_tank_guard` | 경장·청년·여성 |
| `arcadia_tank_08` | 은빛성약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `arcadia_tank_09` | 은빛성약 | `elf_tank_guard` | 경장·청년·여성 |
| `arcadia_tank_10` | 은빛성약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `arcadia_tank_11` | 은빛성약 | `elf_tank_guard` | 경장·청년·여성 |
| `arcadia_tank_12` | 은빛성약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `eldria_dps_01` | 아이언월 | `human_dps_nera` | 근접 쌍검·도검 |
| `eldria_dps_02` | 아이언월 | `human_dps_nera` | 근접 쌍검·도검 |
| `eldria_dps_03` | 아이언월 | `human_dps_voss` | 근접 쌍검·도검 |
| `eldria_dps_04` | 아이언월 | `human_dps_voss` | 근접 쌍검·도검 |
| `eldria_dps_05` | 아이언월 | `human_dps_nera` | 근접 쌍검·도검 |
| `eldria_dps_06` | 아이언월 | `human_dps_voss` | 근접 쌍검·도검 |
| `eldria_dps_07` | 아이언월 | `human_dps_voss` | 근접 쌍검·도검 |
| `eldria_dps_08` | 아이언월 | `human_dps_nera` | 근접 쌍검·도검 |
| `eldria_dps_09` | 아이언월 | `human_dps_nera` | 근접 쌍검·도검 |
| `eldria_dps_10` | 아이언월 | `human_dps_voss` | 근접 쌍검·도검 |
| `eldria_dps_11` | 아이언월 | `human_dps_voss` | 근접 쌍검·도검 |
| `eldria_dps_12` | 아이언월 | `human_dps_voss` | 근접 쌍검·도검 |
| `eldria_dps_13` | 아이언월 | `human_dps_nera` | 근접 쌍검·도검 |
| `eldria_dps_14` | 아이언월 | `human_dps_voss` | 근접 쌍검·도검 |
| `eldria_healer_01` | 아이언월 | `human_healer_seira` | 밝은 사제복 |
| `eldria_healer_02` | 아이언월 | `human_healer_theo` | 남성·연장 사제 |
| `eldria_healer_03` | 아이언월 | `human_healer_lune` | 밝은 사제복 |
| `eldria_healer_04` | 아이언월 | `human_healer_mira` | 밝은 사제복 |
| `eldria_healer_05` | 아이언월 | `human_healer_seira` | 밝은 사제복 |
| `eldria_healer_06` | 아이언월 | `human_healer_theo` | 남성·연장 사제 |
| `eldria_healer_07` | 아이언월 | `human_healer_theo` | 남성·연장 사제 |
| `eldria_healer_08` | 아이언월 | `human_healer_seira` | 밝은 사제복 |
| `eldria_healer_09` | 아이언월 | `human_healer_theo` | 남성·연장 사제 |
| `eldria_healer_10` | 아이언월 | `human_healer_lune` | 밝은 사제복 |
| `eldria_healer_11` | 아이언월 | `human_healer_theo` | 남성·연장 사제 |
| `eldria_healer_12` | 아이언월 | `human_healer_theo` | 남성·연장 사제 |
| `eldria_lord` | 아이언월 | `human_lord_aren` | 왕관 남성 군주 |
| `eldria_mage_01` | 아이언월 | `human_mage_quill` | 연장·수염 마도사 |
| `eldria_mage_02` | 아이언월 | `human_mage_ysolde` | 젊은 마도사 |
| `eldria_mage_03` | 아이언월 | `human_mage_kai` | 젊은 마도사 |
| `eldria_mage_04` | 아이언월 | `human_mage_kai` | 젊은 마도사 |
| `eldria_mage_05` | 아이언월 | `human_mage_nia` | 젊은 마도사 |
| `eldria_mage_06` | 아이언월 | `human_mage_ysolde` | 젊은 마도사 |
| `eldria_mage_07` | 아이언월 | `human_mage_kai` | 젊은 마도사 |
| `eldria_mage_08` | 아이언월 | `human_mage_ysolde` | 젊은 마도사 |
| `eldria_mage_09` | 아이언월 | `human_mage_quill` | 연장·수염 마도사 |
| `eldria_mage_10` | 아이언월 | `human_mage_quill` | 연장·수염 마도사 |
| `eldria_mage_11` | 아이언월 | `human_mage_ysolde` | 젊은 마도사 |
| `eldria_mage_12` | 아이언월 | `human_mage_kai` | 젊은 마도사 |
| `eldria_tank_01` | 아이언월 | `human_tank_garen` | 중갑·수염·장년 |
| `eldria_tank_02` | 아이언월 | `human_tank_garen` | 중갑·수염·장년 |
| `eldria_tank_03` | 아이언월 | `human_tank_bram` | 경장·청년·여성 |
| `eldria_tank_04` | 아이언월 | `human_tank_hilda` | 경장·청년·여성 |
| `eldria_tank_05` | 아이언월 | `human_tank_garen` | 중갑·수염·장년 |
| `eldria_tank_06` | 아이언월 | `human_tank_garen` | 중갑·수염·장년 |
| `eldria_tank_07` | 아이언월 | `human_tank_garen` | 중갑·수염·장년 |
| `eldria_tank_08` | 아이언월 | `human_tank_bram` | 경장·청년·여성 |
| `eldria_tank_09` | 아이언월 | `human_tank_bram` | 경장·청년·여성 |
| `eldria_tank_10` | 아이언월 | `human_tank_garen` | 중갑·수염·장년 |
| `eldria_tank_11` | 아이언월 | `human_tank_bram` | 경장·청년·여성 |
| `eldria_tank_12` | 아이언월 | `human_tank_garen` | 중갑·수염·장년 |
| `gromgar_dps_01` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_dps_02` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_dps_03` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_dps_04` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_dps_05` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_dps_06` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_dps_07` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_dps_08` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_dps_09` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_dps_10` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_dps_11` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_dps_12` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_dps_13` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_dps_14` | 붉은깃발 | `orc_dps_blade` | 근접 쌍검·도검 |
| `gromgar_healer_01` | 붉은깃발 | `orc_healer_light` | 밝은 사제복 |
| `gromgar_healer_02` | 붉은깃발 | `orc_healer_light` | 밝은 사제복 |
| `gromgar_healer_03` | 붉은깃발 | `orc_healer_light` | 밝은 사제복 |
| `gromgar_healer_04` | 붉은깃발 | `orc_healer_light` | 밝은 사제복 |
| `gromgar_healer_05` | 붉은깃발 | `orc_healer_light` | 밝은 사제복 |
| `gromgar_healer_06` | 붉은깃발 | `orc_healer_elder` | 남성·연장 사제 |
| `gromgar_healer_07` | 붉은깃발 | `orc_healer_light` | 밝은 사제복 |
| `gromgar_healer_08` | 붉은깃발 | `orc_healer_light` | 밝은 사제복 |
| `gromgar_healer_09` | 붉은깃발 | `orc_healer_elder` | 남성·연장 사제 |
| `gromgar_healer_10` | 붉은깃발 | `orc_healer_light` | 밝은 사제복 |
| `gromgar_healer_11` | 붉은깃발 | `orc_healer_elder` | 남성·연장 사제 |
| `gromgar_healer_12` | 붉은깃발 | `orc_healer_light` | 밝은 사제복 |
| `gromgar_lord` | 붉은깃발 | `orc_lord_crown` | 왕관 남성 군주 |
| `gromgar_mage_01` | 붉은깃발 | `orc_mage_adept` | 젊은 마도사 |
| `gromgar_mage_02` | 붉은깃발 | `orc_mage_adept` | 젊은 마도사 |
| `gromgar_mage_03` | 붉은깃발 | `orc_mage_adept` | 젊은 마도사 |
| `gromgar_mage_04` | 붉은깃발 | `orc_mage_elder` | 연장·수염 마도사 |
| `gromgar_mage_05` | 붉은깃발 | `orc_mage_adept` | 젊은 마도사 |
| `gromgar_mage_06` | 붉은깃발 | `orc_mage_adept` | 젊은 마도사 |
| `gromgar_mage_07` | 붉은깃발 | `orc_mage_adept` | 젊은 마도사 |
| `gromgar_mage_08` | 붉은깃발 | `orc_mage_elder` | 연장·수염 마도사 |
| `gromgar_mage_09` | 붉은깃발 | `orc_mage_adept` | 젊은 마도사 |
| `gromgar_mage_10` | 붉은깃발 | `orc_mage_adept` | 젊은 마도사 |
| `gromgar_mage_11` | 붉은깃발 | `orc_mage_adept` | 젊은 마도사 |
| `gromgar_mage_12` | 붉은깃발 | `orc_mage_adept` | 젊은 마도사 |
| `gromgar_tank_01` | 붉은깃발 | `orc_tank_guard` | 경장·청년·여성 |
| `gromgar_tank_02` | 붉은깃발 | `orc_tank_guard` | 경장·청년·여성 |
| `gromgar_tank_03` | 붉은깃발 | `orc_tank_heavy` | 중갑·수염·장년 |
| `gromgar_tank_04` | 붉은깃발 | `orc_tank_guard` | 경장·청년·여성 |
| `gromgar_tank_05` | 붉은깃발 | `orc_tank_guard` | 경장·청년·여성 |
| `gromgar_tank_06` | 붉은깃발 | `orc_tank_heavy` | 중갑·수염·장년 |
| `gromgar_tank_07` | 붉은깃발 | `orc_tank_heavy` | 중갑·수염·장년 |
| `gromgar_tank_08` | 붉은깃발 | `orc_tank_guard` | 경장·청년·여성 |
| `gromgar_tank_09` | 붉은깃발 | `orc_tank_guard` | 경장·청년·여성 |
| `gromgar_tank_10` | 붉은깃발 | `orc_tank_heavy` | 중갑·수염·장년 |
| `gromgar_tank_11` | 붉은깃발 | `orc_tank_heavy` | 중갑·수염·장년 |
| `gromgar_tank_12` | 붉은깃발 | `orc_tank_guard` | 경장·청년·여성 |
| `icecrown_dps_01` | 프로스트월 | `human_dps_voss` | 근접 쌍검·도검 |
| `icecrown_dps_02` | 프로스트월 | `human_dps_voss` | 근접 쌍검·도검 |
| `icecrown_dps_03` | 프로스트월 | `human_dps_nera` | 근접 쌍검·도검 |
| `icecrown_dps_04` | 프로스트월 | `human_dps_voss` | 근접 쌍검·도검 |
| `icecrown_dps_05` | 프로스트월 | `human_dps_nera` | 근접 쌍검·도검 |
| `icecrown_dps_06` | 프로스트월 | `human_dps_voss` | 근접 쌍검·도검 |
| `icecrown_dps_07` | 프로스트월 | `human_dps_nera` | 근접 쌍검·도검 |
| `icecrown_dps_08` | 프로스트월 | `human_dps_nera` | 근접 쌍검·도검 |
| `icecrown_dps_09` | 프로스트월 | `human_dps_nera` | 근접 쌍검·도검 |
| `icecrown_dps_10` | 프로스트월 | `human_dps_voss` | 근접 쌍검·도검 |
| `icecrown_dps_11` | 프로스트월 | `human_dps_voss` | 근접 쌍검·도검 |
| `icecrown_dps_12` | 프로스트월 | `human_dps_nera` | 근접 쌍검·도검 |
| `icecrown_dps_13` | 프로스트월 | `human_dps_nera` | 근접 쌍검·도검 |
| `icecrown_dps_14` | 프로스트월 | `human_dps_voss` | 근접 쌍검·도검 |
| `icecrown_healer_01` | 프로스트월 | `human_healer_mira` | 밝은 사제복 |
| `icecrown_healer_02` | 프로스트월 | `human_healer_seira` | 밝은 사제복 |
| `icecrown_healer_03` | 프로스트월 | `human_healer_lune` | 밝은 사제복 |
| `icecrown_healer_04` | 프로스트월 | `human_healer_seira` | 밝은 사제복 |
| `icecrown_healer_05` | 프로스트월 | `human_healer_mira` | 밝은 사제복 |
| `icecrown_healer_06` | 프로스트월 | `human_healer_seira` | 밝은 사제복 |
| `icecrown_healer_07` | 프로스트월 | `human_healer_theo` | 남성·연장 사제 |
| `icecrown_healer_08` | 프로스트월 | `human_healer_lune` | 밝은 사제복 |
| `icecrown_healer_09` | 프로스트월 | `human_healer_mira` | 밝은 사제복 |
| `icecrown_healer_10` | 프로스트월 | `human_healer_seira` | 밝은 사제복 |
| `icecrown_healer_11` | 프로스트월 | `human_healer_lune` | 밝은 사제복 |
| `icecrown_healer_12` | 프로스트월 | `human_healer_lune` | 밝은 사제복 |
| `icecrown_lord` | 프로스트월 | `human_lord_aren` | 모피 여성 군주 |
| `icecrown_mage_01` | 프로스트월 | `human_mage_kai` | 젊은 마도사 |
| `icecrown_mage_02` | 프로스트월 | `human_mage_nia` | 젊은 마도사 |
| `icecrown_mage_03` | 프로스트월 | `human_mage_quill` | 연장·수염 마도사 |
| `icecrown_mage_04` | 프로스트월 | `human_mage_quill` | 연장·수염 마도사 |
| `icecrown_mage_05` | 프로스트월 | `human_mage_quill` | 연장·수염 마도사 |
| `icecrown_mage_06` | 프로스트월 | `human_mage_quill` | 연장·수염 마도사 |
| `icecrown_mage_07` | 프로스트월 | `human_mage_quill` | 연장·수염 마도사 |
| `icecrown_mage_08` | 프로스트월 | `human_mage_kai` | 젊은 마도사 |
| `icecrown_mage_09` | 프로스트월 | `human_mage_quill` | 연장·수염 마도사 |
| `icecrown_mage_10` | 프로스트월 | `human_mage_ysolde` | 젊은 마도사 |
| `icecrown_mage_11` | 프로스트월 | `human_mage_nia` | 젊은 마도사 |
| `icecrown_mage_12` | 프로스트월 | `human_mage_kai` | 젊은 마도사 |
| `icecrown_tank_01` | 프로스트월 | `human_tank_bram` | 경장·청년·여성 |
| `icecrown_tank_02` | 프로스트월 | `human_tank_garen` | 중갑·수염·장년 |
| `icecrown_tank_03` | 프로스트월 | `human_tank_garen` | 중갑·수염·장년 |
| `icecrown_tank_04` | 프로스트월 | `human_tank_garen` | 중갑·수염·장년 |
| `icecrown_tank_05` | 프로스트월 | `human_tank_bram` | 경장·청년·여성 |
| `icecrown_tank_06` | 프로스트월 | `human_tank_garen` | 중갑·수염·장년 |
| `icecrown_tank_07` | 프로스트월 | `human_tank_bram` | 경장·청년·여성 |
| `icecrown_tank_08` | 프로스트월 | `human_tank_garen` | 중갑·수염·장년 |
| `icecrown_tank_09` | 프로스트월 | `human_tank_hilda` | 경장·청년·여성 |
| `icecrown_tank_10` | 프로스트월 | `human_tank_garen` | 중갑·수염·장년 |
| `icecrown_tank_11` | 프로스트월 | `human_tank_bram` | 경장·청년·여성 |
| `icecrown_tank_12` | 프로스트월 | `human_tank_garen` | 중갑·수염·장년 |
| `kargash_dps_01` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_dps_02` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_dps_03` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_dps_04` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_dps_05` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_dps_06` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_dps_07` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_dps_08` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_dps_09` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_dps_10` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_dps_11` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_dps_12` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_dps_13` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_dps_14` | 철엄니 | `orc_dps_blade` | 근접 쌍검·도검 |
| `kargash_healer_01` | 철엄니 | `orc_healer_light` | 밝은 사제복 |
| `kargash_healer_02` | 철엄니 | `orc_healer_elder` | 남성·연장 사제 |
| `kargash_healer_03` | 철엄니 | `orc_healer_light` | 밝은 사제복 |
| `kargash_healer_04` | 철엄니 | `orc_healer_light` | 밝은 사제복 |
| `kargash_healer_05` | 철엄니 | `orc_healer_light` | 밝은 사제복 |
| `kargash_healer_06` | 철엄니 | `orc_healer_elder` | 남성·연장 사제 |
| `kargash_healer_07` | 철엄니 | `orc_healer_elder` | 남성·연장 사제 |
| `kargash_healer_08` | 철엄니 | `orc_healer_light` | 밝은 사제복 |
| `kargash_healer_09` | 철엄니 | `orc_healer_elder` | 남성·연장 사제 |
| `kargash_healer_10` | 철엄니 | `orc_healer_light` | 밝은 사제복 |
| `kargash_healer_11` | 철엄니 | `orc_healer_elder` | 남성·연장 사제 |
| `kargash_healer_12` | 철엄니 | `orc_healer_elder` | 남성·연장 사제 |
| `kargash_lord` | 철엄니 | `orc_lord_crown` | 왕관 남성 군주 |
| `kargash_mage_01` | 철엄니 | `orc_mage_elder` | 연장·수염 마도사 |
| `kargash_mage_02` | 철엄니 | `orc_mage_adept` | 젊은 마도사 |
| `kargash_mage_03` | 철엄니 | `orc_mage_adept` | 젊은 마도사 |
| `kargash_mage_04` | 철엄니 | `orc_mage_adept` | 젊은 마도사 |
| `kargash_mage_05` | 철엄니 | `orc_mage_adept` | 젊은 마도사 |
| `kargash_mage_06` | 철엄니 | `orc_mage_adept` | 젊은 마도사 |
| `kargash_mage_07` | 철엄니 | `orc_mage_adept` | 젊은 마도사 |
| `kargash_mage_08` | 철엄니 | `orc_mage_adept` | 젊은 마도사 |
| `kargash_mage_09` | 철엄니 | `orc_mage_elder` | 연장·수염 마도사 |
| `kargash_mage_10` | 철엄니 | `orc_mage_elder` | 연장·수염 마도사 |
| `kargash_mage_11` | 철엄니 | `orc_mage_adept` | 젊은 마도사 |
| `kargash_mage_12` | 철엄니 | `orc_mage_adept` | 젊은 마도사 |
| `kargash_tank_01` | 철엄니 | `orc_tank_heavy` | 중갑·수염·장년 |
| `kargash_tank_02` | 철엄니 | `orc_tank_heavy` | 중갑·수염·장년 |
| `kargash_tank_03` | 철엄니 | `orc_tank_guard` | 경장·청년·여성 |
| `kargash_tank_04` | 철엄니 | `orc_tank_guard` | 경장·청년·여성 |
| `kargash_tank_05` | 철엄니 | `orc_tank_heavy` | 중갑·수염·장년 |
| `kargash_tank_06` | 철엄니 | `orc_tank_heavy` | 중갑·수염·장년 |
| `kargash_tank_07` | 철엄니 | `orc_tank_heavy` | 중갑·수염·장년 |
| `kargash_tank_08` | 철엄니 | `orc_tank_guard` | 경장·청년·여성 |
| `kargash_tank_09` | 철엄니 | `orc_tank_guard` | 경장·청년·여성 |
| `kargash_tank_10` | 철엄니 | `orc_tank_heavy` | 중갑·수염·장년 |
| `kargash_tank_11` | 철엄니 | `orc_tank_guard` | 경장·청년·여성 |
| `kargash_tank_12` | 철엄니 | `orc_tank_heavy` | 중갑·수염·장년 |
| `lunasil_dps_01` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_dps_02` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_dps_03` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_dps_04` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_dps_05` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_dps_06` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_dps_07` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_dps_08` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_dps_09` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_dps_10` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_dps_11` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_dps_12` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_dps_13` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_dps_14` | 달빛맹약 | `elf_dps_blade` | 근접 쌍검·도검 |
| `lunasil_healer_01` | 달빛맹약 | `elf_healer_light` | 밝은 사제복 |
| `lunasil_healer_02` | 달빛맹약 | `elf_healer_elder` | 남성·연장 사제 |
| `lunasil_healer_03` | 달빛맹약 | `elf_healer_light` | 밝은 사제복 |
| `lunasil_healer_04` | 달빛맹약 | `elf_healer_light` | 밝은 사제복 |
| `lunasil_healer_05` | 달빛맹약 | `elf_healer_light` | 밝은 사제복 |
| `lunasil_healer_06` | 달빛맹약 | `elf_healer_elder` | 남성·연장 사제 |
| `lunasil_healer_07` | 달빛맹약 | `elf_healer_elder` | 남성·연장 사제 |
| `lunasil_healer_08` | 달빛맹약 | `elf_healer_light` | 밝은 사제복 |
| `lunasil_healer_09` | 달빛맹약 | `elf_healer_elder` | 남성·연장 사제 |
| `lunasil_healer_10` | 달빛맹약 | `elf_healer_light` | 밝은 사제복 |
| `lunasil_healer_11` | 달빛맹약 | `elf_healer_elder` | 남성·연장 사제 |
| `lunasil_healer_12` | 달빛맹약 | `elf_healer_elder` | 남성·연장 사제 |
| `lunasil_lord` | 달빛맹약 | `elf_lord_crown` | 왕관 남성 군주 |
| `lunasil_mage_01` | 달빛맹약 | `elf_mage_elder` | 연장·수염 마도사 |
| `lunasil_mage_02` | 달빛맹약 | `elf_mage_adept` | 젊은 마도사 |
| `lunasil_mage_03` | 달빛맹약 | `elf_mage_adept` | 젊은 마도사 |
| `lunasil_mage_04` | 달빛맹약 | `elf_mage_adept` | 젊은 마도사 |
| `lunasil_mage_05` | 달빛맹약 | `elf_mage_adept` | 젊은 마도사 |
| `lunasil_mage_06` | 달빛맹약 | `elf_mage_adept` | 젊은 마도사 |
| `lunasil_mage_07` | 달빛맹약 | `elf_mage_adept` | 젊은 마도사 |
| `lunasil_mage_08` | 달빛맹약 | `elf_mage_adept` | 젊은 마도사 |
| `lunasil_mage_09` | 달빛맹약 | `elf_mage_elder` | 연장·수염 마도사 |
| `lunasil_mage_10` | 달빛맹약 | `elf_mage_elder` | 연장·수염 마도사 |
| `lunasil_mage_11` | 달빛맹약 | `elf_mage_adept` | 젊은 마도사 |
| `lunasil_mage_12` | 달빛맹약 | `elf_mage_adept` | 젊은 마도사 |
| `lunasil_tank_01` | 달빛맹약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `lunasil_tank_02` | 달빛맹약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `lunasil_tank_03` | 달빛맹약 | `elf_tank_guard` | 경장·청년·여성 |
| `lunasil_tank_04` | 달빛맹약 | `elf_tank_guard` | 경장·청년·여성 |
| `lunasil_tank_05` | 달빛맹약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `lunasil_tank_06` | 달빛맹약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `lunasil_tank_07` | 달빛맹약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `lunasil_tank_08` | 달빛맹약 | `elf_tank_guard` | 경장·청년·여성 |
| `lunasil_tank_09` | 달빛맹약 | `elf_tank_guard` | 경장·청년·여성 |
| `lunasil_tank_10` | 달빛맹약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `lunasil_tank_11` | 달빛맹약 | `elf_tank_guard` | 경장·청년·여성 |
| `lunasil_tank_12` | 달빛맹약 | `elf_tank_heavy` | 중갑·수염·장년 |
| `mordum_dps_01` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_dps_02` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_dps_03` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_dps_04` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_dps_05` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_dps_06` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_dps_07` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_dps_08` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_dps_09` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_dps_10` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_dps_11` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_dps_12` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_dps_13` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_dps_14` | 잿불군단 | `orc_dps_blade` | 근접 쌍검·도검 |
| `mordum_healer_01` | 잿불군단 | `orc_healer_light` | 밝은 사제복 |
| `mordum_healer_02` | 잿불군단 | `orc_healer_light` | 밝은 사제복 |
| `mordum_healer_03` | 잿불군단 | `orc_healer_light` | 밝은 사제복 |
| `mordum_healer_04` | 잿불군단 | `orc_healer_light` | 밝은 사제복 |
| `mordum_healer_05` | 잿불군단 | `orc_healer_light` | 밝은 사제복 |
| `mordum_healer_06` | 잿불군단 | `orc_healer_light` | 밝은 사제복 |
| `mordum_healer_07` | 잿불군단 | `orc_healer_elder` | 남성·연장 사제 |
| `mordum_healer_08` | 잿불군단 | `orc_healer_light` | 밝은 사제복 |
| `mordum_healer_09` | 잿불군단 | `orc_healer_light` | 밝은 사제복 |
| `mordum_healer_10` | 잿불군단 | `orc_healer_light` | 밝은 사제복 |
| `mordum_healer_11` | 잿불군단 | `orc_healer_light` | 밝은 사제복 |
| `mordum_healer_12` | 잿불군단 | `orc_healer_light` | 밝은 사제복 |
| `mordum_lord` | 잿불군단 | `orc_lord_fur` | 모피 여성 군주 |
| `mordum_mage_01` | 잿불군단 | `orc_mage_adept` | 젊은 마도사 |
| `mordum_mage_02` | 잿불군단 | `orc_mage_adept` | 젊은 마도사 |
| `mordum_mage_03` | 잿불군단 | `orc_mage_elder` | 연장·수염 마도사 |
| `mordum_mage_04` | 잿불군단 | `orc_mage_elder` | 연장·수염 마도사 |
| `mordum_mage_05` | 잿불군단 | `orc_mage_elder` | 연장·수염 마도사 |
| `mordum_mage_06` | 잿불군단 | `orc_mage_elder` | 연장·수염 마도사 |
| `mordum_mage_07` | 잿불군단 | `orc_mage_elder` | 연장·수염 마도사 |
| `mordum_mage_08` | 잿불군단 | `orc_mage_adept` | 젊은 마도사 |
| `mordum_mage_09` | 잿불군단 | `orc_mage_elder` | 연장·수염 마도사 |
| `mordum_mage_10` | 잿불군단 | `orc_mage_adept` | 젊은 마도사 |
| `mordum_mage_11` | 잿불군단 | `orc_mage_adept` | 젊은 마도사 |
| `mordum_mage_12` | 잿불군단 | `orc_mage_adept` | 젊은 마도사 |
| `mordum_tank_01` | 잿불군단 | `orc_tank_guard` | 경장·청년·여성 |
| `mordum_tank_02` | 잿불군단 | `orc_tank_heavy` | 중갑·수염·장년 |
| `mordum_tank_03` | 잿불군단 | `orc_tank_heavy` | 중갑·수염·장년 |
| `mordum_tank_04` | 잿불군단 | `orc_tank_heavy` | 중갑·수염·장년 |
| `mordum_tank_05` | 잿불군단 | `orc_tank_guard` | 경장·청년·여성 |
| `mordum_tank_06` | 잿불군단 | `orc_tank_heavy` | 중갑·수염·장년 |
| `mordum_tank_07` | 잿불군단 | `orc_tank_guard` | 경장·청년·여성 |
| `mordum_tank_08` | 잿불군단 | `orc_tank_heavy` | 중갑·수염·장년 |
| `mordum_tank_09` | 잿불군단 | `orc_tank_guard` | 경장·청년·여성 |
| `mordum_tank_10` | 잿불군단 | `orc_tank_heavy` | 중갑·수염·장년 |
| `mordum_tank_11` | 잿불군단 | `orc_tank_guard` | 경장·청년·여성 |
| `mordum_tank_12` | 잿불군단 | `orc_tank_heavy` | 중갑·수염·장년 |
| `sylphid_dps_01` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_dps_02` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_dps_03` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_dps_04` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_dps_05` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_dps_06` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_dps_07` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_dps_08` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_dps_09` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_dps_10` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_dps_11` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_dps_12` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_dps_13` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_dps_14` | 고대수호 | `elf_dps_blade` | 근접 쌍검·도검 |
| `sylphid_healer_01` | 고대수호 | `elf_healer_light` | 밝은 사제복 |
| `sylphid_healer_02` | 고대수호 | `elf_healer_light` | 밝은 사제복 |
| `sylphid_healer_03` | 고대수호 | `elf_healer_light` | 밝은 사제복 |
| `sylphid_healer_04` | 고대수호 | `elf_healer_light` | 밝은 사제복 |
| `sylphid_healer_05` | 고대수호 | `elf_healer_light` | 밝은 사제복 |
| `sylphid_healer_06` | 고대수호 | `elf_healer_elder` | 남성·연장 사제 |
| `sylphid_healer_07` | 고대수호 | `elf_healer_light` | 밝은 사제복 |
| `sylphid_healer_08` | 고대수호 | `elf_healer_light` | 밝은 사제복 |
| `sylphid_healer_09` | 고대수호 | `elf_healer_elder` | 남성·연장 사제 |
| `sylphid_healer_10` | 고대수호 | `elf_healer_light` | 밝은 사제복 |
| `sylphid_healer_11` | 고대수호 | `elf_healer_elder` | 남성·연장 사제 |
| `sylphid_healer_12` | 고대수호 | `elf_healer_light` | 밝은 사제복 |
| `sylphid_lord` | 고대수호 | `elf_lord_crown` | 왕관 남성 군주 |
| `sylphid_mage_01` | 고대수호 | `elf_mage_adept` | 젊은 마도사 |
| `sylphid_mage_02` | 고대수호 | `elf_mage_adept` | 젊은 마도사 |
| `sylphid_mage_03` | 고대수호 | `elf_mage_adept` | 젊은 마도사 |
| `sylphid_mage_04` | 고대수호 | `elf_mage_elder` | 연장·수염 마도사 |
| `sylphid_mage_05` | 고대수호 | `elf_mage_adept` | 젊은 마도사 |
| `sylphid_mage_06` | 고대수호 | `elf_mage_adept` | 젊은 마도사 |
| `sylphid_mage_07` | 고대수호 | `elf_mage_adept` | 젊은 마도사 |
| `sylphid_mage_08` | 고대수호 | `elf_mage_elder` | 연장·수염 마도사 |
| `sylphid_mage_09` | 고대수호 | `elf_mage_adept` | 젊은 마도사 |
| `sylphid_mage_10` | 고대수호 | `elf_mage_adept` | 젊은 마도사 |
| `sylphid_mage_11` | 고대수호 | `elf_mage_adept` | 젊은 마도사 |
| `sylphid_mage_12` | 고대수호 | `elf_mage_adept` | 젊은 마도사 |
| `sylphid_tank_01` | 고대수호 | `elf_tank_guard` | 경장·청년·여성 |
| `sylphid_tank_02` | 고대수호 | `elf_tank_guard` | 경장·청년·여성 |
| `sylphid_tank_03` | 고대수호 | `elf_tank_heavy` | 중갑·수염·장년 |
| `sylphid_tank_04` | 고대수호 | `elf_tank_guard` | 경장·청년·여성 |
| `sylphid_tank_05` | 고대수호 | `elf_tank_guard` | 경장·청년·여성 |
| `sylphid_tank_06` | 고대수호 | `elf_tank_heavy` | 중갑·수염·장년 |
| `sylphid_tank_07` | 고대수호 | `elf_tank_heavy` | 중갑·수염·장년 |
| `sylphid_tank_08` | 고대수호 | `elf_tank_guard` | 경장·청년·여성 |
| `sylphid_tank_09` | 고대수호 | `elf_tank_guard` | 경장·청년·여성 |
| `sylphid_tank_10` | 고대수호 | `elf_tank_heavy` | 중갑·수염·장년 |
| `sylphid_tank_11` | 고대수호 | `elf_tank_heavy` | 중갑·수염·장년 |
| `sylphid_tank_12` | 고대수호 | `elf_tank_guard` | 경장·청년·여성 |

## 시트 추가 방법

1. `assets/sprites/characters/look_kits/<look_id>/combat_00.png` … `combat_07.png`를 넣는다.
2. `data/combat/sprite_pivots.json`의 `members`에 폴더 이름과 같은 키로 pivot, scale, muzzle을 적는다.
3. 전용 시전 모션이 있으면 `data/skills/skill_frames.json`의 `members`에 같은 키를 추가한다. 없으면 키트 전투 시트의 공격 모션을 쓴다. 직군 공용 시전은 인간 선발 외형이라 엘프·오크 키트에 쓰지 않는다.
4. 초상 매칭은 `data/combat/look_kits.json`의 `portraits`만 고치면 된다.


## 엘프·오크 스킬 애니메이션

준비된 엘프·오크 키트 18종은 각 직군의 핵심 스킬 3개에 대해 전용 12프레임 애니메이션을 사용한다. 길드원 메뉴의 스킬 미리보기와 전투에서 같은 프레임을 재생한다. 원본 키트의 전투 스프라이트를 변경한 뒤에는 `python3 tools/build_race_skill_frames.py`로 다시 생성한다 (`numpy`, `ffmpeg` 필요).
