# Party UI Asset Duplicate Check

신규 패키지(`Design_Documents/party_formation_ui_v1.0/package/`)와 기존 GitHub 이미지를 **파일명뿐 아니라 실물 디자인·역할** 기준으로 대조한 결과.  
코드/런타임 이미지 이동·덮어쓰기·삭제 없음.  
폴더·SHA 상세: `party_ui_folder_structure_review.md`.

### SHA-256 완전 중복 (런타임 · 유지)

| 쌍 | 비고 |
|---|---|
| `nav_party.png` ≡ `nav_party_selected.png` | 바이트 동일. normal은 SHA 다름·phash 0 |
| `assets/items/enhance_stone.png` ≡ `magic_crystal.png` | 아이템 ID만 다름 |
| `assets/items/rusty_sword.png` ≡ `wooden_sword.png` | 아이템 ID만 다름 |

설계 패키지 ↔ 런타임 exact SHA 교차 중복: **없음**.

분류 코드:

| 코드 | 의미 |
|---|---|
| **A** | 기존 프로젝트 파일을 그대로 사용 |
| **B** | 신규 패키지 파일을 추가 사용 (기존과 basename 충돌 없음) |
| **C** | 기존 vs 신규 중 하나를 선택해야 함 (역할 중복) |
| **D** | 현재 파티 편성 UI 사양에 필요하지 않음 |

패키지 경로 약어: `PKG:` = `Design_Documents/party_formation_ui_v1.0/package/`  
저장소 경로 약어: `REPO:` = 프로젝트 루트 기준

---

## 1. 이미지별 1:1 비교 (신규 패키지 중심)

### 1.1 직업 아이콘 5

| 신규 (PKG) | 비교 후보 (REPO) | 디자인 | 역할 | 판정 |
|---|---|---|---|---|
| `assets/icons/job/job_leader.png` (금 왕관) | `assets/sprites/characters/portrait_lord.png` (아렌 전신 픽셀) | **다름** — 심볼 배지 vs 캐릭터 초상 | **다름** — 직업 배지 vs 얼굴 | **B** (배지) + **A**(초상 유지) |
| `job_tank.png` (청·은 방패) | `portrait_tank.png` | 다름 | 다름 | **B** + **A** |
| `job_dealer.png` (교차 장검) | `portrait_dps.png` | 다름 | 다름 | **B** + **A** |
| `job_healer.png` (녹색 십자) | `portrait_healer.png` | 다름 | 다름 | **B** + **A** |
| `job_mage.png` (보라 별) | `portrait_mage.png` | 다름 | 다름 | **B** + **A** |
| (집계) | `assets/ui/party/summary_icons/icon_jobs.png` (검·활·지팡이 3분할 방패) | 다름 — 집계 문장 | 요약 “직업 구성” 타일 | **A** 유지. 개별 `job_*`와 대체 관계 아님 |

결론: 직업 **필터/슬롯 배지/직업 수 행 아이콘**용으로 패키지 5종을 **추가(B)**. 초상화 5종과 `PORTRAIT_CROP`은 **변경 금지(A)**.

Job 키 매핑:

| 게임 job | PKG 파일 |
|---|---|
| lord | `job_leader.png` |
| tank | `job_tank.png` |
| dps | `job_dealer.png` |
| healer | `job_healer.png` |
| mage | `job_mage.png` |

---

### 1.2 능력치 아이콘 3

| 신규 (PKG) | 현재 코드 폴백 (REPO, 실존) | 디자인 | 역할 | 판정 |
|---|---|---|---|---|
| `stat_hp.png` (금프레임 하트) | `assets/sprites/icons/med.png` (32px 원형 칩) / `assets/items/health_potion.png` (물약) | **다름** | HP 표기라는 점만 유사 | **B** 권장 (전용 UI 아이콘) |
| `stat_atk.png` (금프레임 검) | `assets/sprites/icons/train.png` (원형 칩) — `blade_zwei.png`는 **미존재** | **다름** | ATK 표기만 유사 | **B** |
| `stat_def.png` (금프레임 청 방패) | `assets/items/crest_shield.png` (플랫 방패 아이템) / `storage.png` | 방패 모티프만 유사, 스타일 불일치 | DEF 표기 | **B** (UI 전용) / crest는 아이템용 **A** |

기존 폴백은 파티 UI 최종 룩이 아니라 **임시 대체**다. 동일 금프레임 세트의 PKG 스탯을 최종으로 추가하는 편이 사양과 맞다 → **B**.  
“둘 중 하나만”이 아니라 **역할 계층이 다름**(아이템 아트 vs UI 글리프)이므로 **C가 아님**.

---

### 1.3 스킬 아이콘 6

| 신규 (PKG) | 현재 폴백 예 (REPO) | 디자인 | 역할 | 판정 |
|---|---|---|---|---|
| `skill_slash.png` | `train.png` 등 (연속 베기 폴백; `blade_zwei` 없음) | 다름 — 금프레임 슬래시 vs 시설/아이템 | 스킬 슬롯 글리프(샘플) | **B** (스타일 샘플) |
| `skill_guard.png` | `crest_shield.png` / `storage.png` | 다름 | 방어 스킬 샘플 | **B** |
| `skill_command.png` | `guild.png` / `rep.png` | 다름 — 왕관 vs 시설 칩 | 지휘 샘플 | **B** |
| `skill_burst.png` | `fire_crystal.png` 등 | 다름 | 마법/버스트 샘플 | **B** |
| `skill_heal.png` | `health_potion.png` / `med.png` | 다름 | 치유 샘플 | **B** |
| `skill_arcane.png` | `quest.png` 등 | 다름 | 비전 샘플 | **B** |

주의: PDF도 패키지 스킬을 **최종 스킬 ID가 아닌 스타일 샘플**로 규정.  
권장 샘플 바인딩(문서용, 코드 미적용):

| 스킬 문자열 | PKG 샘플 |
|---|---|
| 지휘 | `skill_command.png` |
| 방패 막기 | `skill_guard.png` |
| 연속 베기 / 급습 | `skill_slash.png` |
| 치유 | `skill_heal.png` |
| 마력탄 / 화염구 | `skill_burst.png` 또는 `skill_arcane.png` |
| (비전 계열) | `skill_arcane.png` |

아이템 PNG는 인벤/상점용으로 **D(파티 최종 스킬 UI 기준)** — 삭제하지 않음.

---

### 1.4 액션 아이콘 9

| 신규 (PKG) | 비교 후보 | 디자인·역할 | 판정 |
|---|---|---|---|
| `action_cancel.png` | 좌측 `nav_*` / 시설 칩 — 대응 없음 | 취소 X | **B** (닫기/취소) |
| `action_trash.png` | 대응 없음 | 전체 비우기/제거 | **B** (PDF “전체 비우기”) |
| `action_confirm.png` | 대응 없음 | 저장/확정 | **B** |
| `action_home.png` | `nav_facility.png`(시설 메뉴, 한글 라벨 버튼) | 집 심볼 vs 시설 네비 — 역할 근접하나 화면 위치·아트 다름 | **B** (상단 HUD 마을 복귀용으로 추가 가능). 좌측 메뉴는 **A** `nav_facility` 유지 |
| `action_map.png` | `quest.png` 등 | 지도 두루마리 — 편성 화면 필수 아님 | **D** (본 화면) |
| `action_location.png` | 대응 약함 | 핀 — 편성 화면 필수 아님 | **D** (본 화면) |
| `action_pause.png` | `time.png` | 일시정지 — 전투/시간 UI | **D** (파티 편성) |
| `action_play.png` | — | 재생 | **D** (파티 편성) |
| `action_fast_forward.png` | — | 빨리감기 | **D** (파티 편성) |

---

### 1.5 캐릭터 카드 프레임

| 신규 | 기존 | 실물 비교 | 판정 |
|---|---|---|---|
| `PKG:assets/frames/ornate_character_card_frame_source.png` (1263×1536, RGB, 체커보드 베이크) | `REPO:assets/ui/party/frames/card_frame_default.png` (340×548, RGBA 컷아웃) | **같은 역할**: 상단 초상 창 + 중단 이름판 + 하단 스킬 슬롯 3. 금·갈색 오네이트 톤도 유사 계열. | **C** |
| (동일 PKG) | `card_frame_selected.png` / `card_frame_compact.png` | 선택/컴팩트 변형. PKG에는 상태 변형 없음 | 선택·컴팩트는 **A**(기존 유지) 또는 미사용 정리 후보 |
| (동일 PKG) | `detail_panel.png`, `party_slot_bar.png` | PKG에 대응 없음 | **A** |

**C 결정 권고 (문서 단계):**

1. **단기(현재 런타임):** `card_frame_default.png` **A** 유지 — 이미 UV(`KIT_PORTRAIT_UV` 등)와 RGBA가 맞춰짐.
2. **PKG 프레임:** 알파 재추출·UV 재측정 전까지 **채택 보류(C-대기)**. `assets/ui/party`로 복사/덮어쓰기 금지.
3. 장기적으로 PKG를 쓰려면 새 파일명으로 **추가**하고 UV를 재정의 (기존 덮어쓰기 금지).

---

## 2. 기존 폴더별 A/B/C/D 요약

### 2.1 `assets/ui/party/frames/`

| 파일 | 판정 | 이유 |
|---|---|---|
| `card_frame_default.png` | **A** (단기) / **C** vs PKG ornate | 라이브 카드 크롬 |
| `card_frame_selected.png` | **A** | 선택 변형; 코드 상수 존재 |
| `card_frame_compact.png` | **A** 또는 미연결 | 디스크 존재; 현재 panel 상수 미참조 |
| `detail_panel.png` | **A** | 우측 상세 |
| `party_slot_bar.png` | **A** | 파티 슬롯 바 |
| `icon_frame.png` | **D**(파티 편성) 또는 보류 | 파티 panel에서 경로 미참조(실측). 삭제 금지 |

### 2.2 `assets/ui/party/menu/`

| 파일 | 판정 |
|---|---|
| `nav_members.png`, `nav_stats.png`, `nav_facility.png` | **A** — PDF 좌측 메뉴 |
| `nav_party_normal.png`, `nav_party_selected.png` | **A** — 길드홀 메뉴 선택 상태 (`guild_hall_screen.gd`) |
| `nav_party.png` | **A**/중복 후보 — normal과 유사; 삭제 금지 |
| `manifest.json` | **A** 메타 |

### 2.3 `assets/ui/party/summary_icons/`

전부 **A** (PDF 현재 파티 구성 요약 영역).

### 2.4 `assets/sprites/icons/`

| 용도 | 판정 |
|---|---|
| 타운/시설 HUD | **A** (해당 화면) |
| 파티 스탯/스킬 최종 아이콘 | **D** — 임시 폴백만; 최종은 PKG **B** |

### 2.5 `assets/sprites/items/` · `assets/items/`

| 용도 | 판정 |
|---|---|
| 인벤/상점/대장간 | **A** |
| 파티 편성 최종 스킬·스탯 UI | **D** (폴백에서 졸업 예정; 파일 유지) |

테마 중복(예: `shield_wood` ↔ `wooden_shield`, `sword_basic` ↔ `iron_sword`)은 **아이템 세트 이중 해상도**이며 이번 파티 UI 패키지와는 무관 → 본 조사에서 **C로 강제 선택하지 않음**.

### 2.6 초상화 5

전부 **A** — 경로·`PORTRAIT_CROP` 고정. 신규 패키지에 초상화 없음.

---

## 3. Basename 충돌

패키지 파일명(`job_*`, `stat_*`, `skill_*`, `action_*`, `ornate_character_card_frame_source`)은 `assets/**` 아래와 **동명 충돌 없음** (등록 위치: `Design_Documents/.../package/`만).

---

## 4. 품질 경고 (적용 전 확인)

| 항목 | 이슈 |
|---|---|
| PKG job/stat/skill/action | 다수 파일이 “투명 배경”이 아니라 **반투명 헤이즈**. 하드 엣지 UI면 재컷 필요 |
| PKG ornate frame | **RGB + 체커보드 베이크** — Godot TextureRect에 바로 쓰면 체크 무늬가 보임 |
| 코드 스킬 후보 | `blade_zwei`, `crystal_shadow`, `amulet_flame`, `armor_knight`, `cloak_shadow` **미존재** (폴백 체인에 의존) |

---

## 5. 집계

| 판정 | 신규 패키지 항목 수 (대략) |
|---|---|
| **B** 추가 사용 | job 5 + stat 3 + skill 6 + action cancel/trash/confirm (+ home 선택) ≈ 15~16 |
| **C** 선택 필요 | card frame 1 (vs `card_frame_default`) |
| **D** 본 화면 불요 | pause / play / fast_forward / map / location ≈ 5 |
| **A** 기존 유지 | 초상 5, frames(라이브), menu, summary_icons, 아이템/시설 아트 |
