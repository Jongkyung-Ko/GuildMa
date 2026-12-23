# Party UI Final Asset Mapping

파티 편성 UI(PDF GM-UI-GUILD-001 v1.0)에 **최종 사용할 이미지 목록**을 확정한 문서.  
근거: `party_ui_asset_inventory.md`, `party_ui_asset_duplicate_check.md`.  
**이번 단계에서 게임 코드·기존 이미지는 변경하지 않음.** 경로는 전부 디스크 실측.

약어:

- `REPO:` 프로젝트 루트 상대 경로 (라이브 `assets/…`)
- `PKG:` `Design_Documents/party_formation_ui_v1.0/package/` 상대 경로 (아직 `assets/ui/party`에 미설치)

---

## 0. 확정 원칙

1. 초상화 5종 + `PORTRAIT_CROP` **고정(A)**.
2. 라이브 카드/슬롯/상세/요약/좌측 메뉴 키트는 **단기 A 유지**.
3. 패키지 job/stat/skill/action은 **추가 사용(B)** — 향후 설치 시 새 경로로 복사, 기존 덮어쓰기 금지.
4. 카드 프레임만 **C**: 단기 REPO `card_frame_default`, PKG ornate는 알파 재작업 후 재검토.
5. 존재하지 않는 파일은 최종 목록에 넣지 않음.

---

## 1. PDF 영역 → 최종 경로

### 1.1 상단 HUD / 파티 종류 탭

| UI 요소 | 최종 경로 | 분류 | 비고 |
|---|---|---|---|
| 사냥/훈련/수비 탭 크롬 | *(이미지 없음 — 텍스트 버튼)* | — | 패키지·REPO 모두 탭 전용 아트 없음 |
| 확정/저장 | `PKG:assets/icons/action/action_confirm.png` | B | |
| 취소/닫기 | `PKG:assets/icons/action/action_cancel.png` | B | |
| 마을 복귀(선택) | `PKG:assets/icons/action/action_home.png` | B | 좌측 시설 메뉴와 별개 |

### 1.2 좌측 메뉴

| UI 요소 | 최종 경로 | 분류 |
|---|---|---|
| 길드원 | `REPO:assets/ui/party/menu/nav_members.png` | A |
| 파티(일반) | `REPO:assets/ui/party/menu/nav_party_normal.png` | A |
| 파티(선택) | `REPO:assets/ui/party/menu/nav_party_selected.png` | A |
| 능력치 | `REPO:assets/ui/party/menu/nav_stats.png` | A |
| 시설 | `REPO:assets/ui/party/menu/nav_facility.png` | A |

참고: `nav_party.png`도 디스크에 존재(A/중복 후보). 런타임 선택 상태는 normal/selected 쌍을 사용.

### 1.3 현재 파티 구성 영역

| UI 요소 | 최종 경로 | 분류 |
|---|---|---|
| 슬롯 바 크롬 | `REPO:assets/ui/party/frames/party_slot_bar.png` | A |
| 요약: 인원 | `REPO:assets/ui/party/summary_icons/icon_party.png` | A |
| 요약: 평균 레벨 | `REPO:assets/ui/party/summary_icons/icon_avg_level.png` | A |
| 요약: 직업 집계 | `REPO:assets/ui/party/summary_icons/icon_jobs.png` | A |
| 요약: 전투력 | `REPO:assets/ui/party/summary_icons/icon_combat.png` | A |
| 요약: 시너지 | `REPO:assets/ui/party/summary_icons/icon_synergy.png` | A |
| 전체 비우기 | `PKG:assets/icons/action/action_trash.png` | B |
| 직업별 배지(집계 행) | 아래 §2 job 표 | B |

### 1.4 파티원 슬롯 5

| UI 요소 | 최종 경로 | 분류 |
|---|---|---|
| 슬롯 초상 | `REPO:assets/sprites/characters/portrait_{job}.png` + `PORTRAIT_CROP` | A **고정** |
| 슬롯 직업 배지 | `PKG:assets/icons/job/job_*.png` (§2) | B |
| 빈 슬롯 글리프 | *(없음)* | — | 패키지·조사 폴더에 파일 없음 |

### 1.5 길드원 카드

| UI 요소 | 최종 경로 | 분류 |
|---|---|---|
| 카드 프레임 (단기) | `REPO:assets/ui/party/frames/card_frame_default.png` | A |
| 카드 프레임 (후보) | `PKG:assets/frames/ornate_character_card_frame_source.png` | **C** — 알파 재컷 전 미채택 |
| 선택 강조 | 단기: 스타일박스 rim / `card_frame_selected.png` 상수 | A |
| 초상 | portrait_* + crop | A |
| HP/ATK/DEF | `PKG:…/stat_hp|atk|def.png` | B |
| 스킬 슬롯(스타일) | `PKG:…/skill_*.png` (§3) | B |

### 1.6 직업 필터

| 필터 | 최종 아이콘 | 분류 |
|---|---|---|
| 전체 | *(텍스트 “전체” — 전용 아이콘 없음)* | — |
| lord | `PKG:assets/icons/job/job_leader.png` | B |
| tank | `PKG:assets/icons/job/job_tank.png` | B |
| dps | `PKG:assets/icons/job/job_dealer.png` | B |
| healer | `PKG:assets/icons/job/job_healer.png` | B |
| mage | `PKG:assets/icons/job/job_mage.png` | B |

### 1.7 우측 캐릭터 상세 패널

| UI 요소 | 최종 경로 | 분류 |
|---|---|---|
| 패널 크롬 | `REPO:assets/ui/party/frames/detail_panel.png` | A |
| 초상 | portrait_* + crop | A |
| 스탯 아이콘 | PKG `stat_*` | B |
| 스킬 아이콘 | PKG `skill_*` 샘플 → §3 | B |
| 스킬 데모 재생 UI | 코드 애니; `action_play`는 선택 B, 필수는 아님 | D/B 선택 |

---

## 2. 직업 · 초상 최종 표 (변경 금지 포함)

| 캐릭터 | job | 초상 (A, 고정) | PORTRAIT_CROP | 직업 배지 (B) |
|---|---|---|---|---|
| 아렌 | lord | `assets/sprites/characters/portrait_lord.png` | (0,0,65,93) | `PKG:assets/icons/job/job_leader.png` |
| 가렌 | tank | `assets/sprites/characters/portrait_tank.png` | (0,7,96,87) | `PKG:assets/icons/job/job_tank.png` |
| 리사 | dps | `assets/sprites/characters/portrait_dps.png` | (0,2,96,88) | `PKG:assets/icons/job/job_dealer.png` |
| 세이라 | healer | `assets/sprites/characters/portrait_healer.png` | (0,4,96,91) | `PKG:assets/icons/job/job_healer.png` |
| 카이 | mage | `assets/sprites/characters/portrait_mage.png` | (0,0,96,93) | `PKG:assets/icons/job/job_mage.png` |

---

## 3. 스탯 · 스킬 최종 표

### 스탯

| UI | 최종 (B) | 단기 런타임 폴백 (참고, 코드 미변경) |
|---|---|---|
| HP | `PKG:assets/icons/stat/stat_hp.png` | `assets/sprites/icons/med.png` → `assets/items/health_potion.png` |
| ATK | `PKG:assets/icons/stat/stat_atk.png` | `assets/sprites/icons/train.png` (`blade_zwei` 미존재) |
| DEF | `PKG:assets/icons/stat/stat_def.png` | `assets/items/crest_shield.png` → `storage.png` |

### 스킬 스타일 샘플 (최종 UI 룩용 · ID 확정 아님)

| 스킬 문자열 | 최종 샘플 (B) |
|---|---|
| 지휘 | `PKG:assets/icons/skill/skill_command.png` |
| 방패 막기 | `PKG:assets/icons/skill/skill_guard.png` |
| 연속 베기 | `PKG:assets/icons/skill/skill_slash.png` |
| 급습 | `PKG:assets/icons/skill/skill_slash.png` |
| 치유 | `PKG:assets/icons/skill/skill_heal.png` |
| 마력탄 | `PKG:assets/icons/skill/skill_arcane.png` |
| 화염구 | `PKG:assets/icons/skill/skill_burst.png` |
| 도발 | `PKG:assets/icons/skill/skill_guard.png` (임시 샘플) |
| 견고함 | `PKG:assets/icons/skill/skill_guard.png` (임시 샘플) |

---

## 4. 프레임 결정 (C)

| 우선순위 | 경로 | 상태 |
|---|---|---|
| **채택(단기)** | `REPO:assets/ui/party/frames/card_frame_default.png` | RGBA, UV 기정의 (`KIT_*_UV`) |
| **보류** | `PKG:assets/frames/ornate_character_card_frame_source.png` | RGB+체커보드. 알파 재추출 후 재평가 |
| 유지 | `detail_panel.png`, `party_slot_bar.png` | PKG 대체 없음 |
| 유지/미연결 | `card_frame_selected.png`, `card_frame_compact.png`, `icon_frame.png` | 삭제 금지; compact/icon_frame은 panel 미참조 |

---

## 5. 설치 전 체크리스트 (구현 단계용 · 이번 작업 범위 밖)

- [ ] PKG 아이콘 알파 재컷(완전 투명 배경)
- [ ] ornate 프레임 알파 재내보내기 + UV 재측정
- [ ] `assets/ui/party/`로 **복사(신규 파일명)** — 기존 덮어쓰기 금지
- [ ] `party_formation_panel.gd`의 `STAT_ICON_*` / `SKILL_ICON_CANDIDATES` / job 배지를 PKG 경로로 전환
- [ ] 초상 경로·`PORTRAIT_CROP` 손대지 않기
- [ ] 탭/빈슬롯 아트는 별도 에셋 요청

---

## 6. 최종 사용 목록 (한눈에)

### Must keep (A)

```
assets/sprites/characters/portrait_{lord,tank,dps,healer,mage}.png
assets/ui/party/frames/card_frame_default.png
assets/ui/party/frames/detail_panel.png
assets/ui/party/frames/party_slot_bar.png
assets/ui/party/frames/card_frame_selected.png
assets/ui/party/menu/nav_{members,party_normal,party_selected,stats,facility}.png
assets/ui/party/summary_icons/icon_{party,avg_level,jobs,combat,synergy}.png
```

### Add from package (B) — 경로 기준 PKG 루트

```
assets/icons/job/job_{leader,tank,dealer,healer,mage}.png
assets/icons/stat/stat_{hp,atk,def}.png
assets/icons/skill/skill_{slash,guard,command,burst,heal,arcane}.png
assets/icons/action/action_{cancel,trash,confirm}.png
assets/icons/action/action_home.png   # optional HUD
```

### Choose later (C)

```
PKG assets/frames/ornate_character_card_frame_source.png
  vs REPO assets/ui/party/frames/card_frame_default.png
```

### Not for this screen (D)

```
PKG action_{pause,play,fast_forward,map,location}.png
REPO assets/sprites/items/* , assets/items/*  (as final party skill/stat art)
REPO assets/sprites/icons/* (as final party skill/stat art; keep for town HUD)
```

### Spec gaps (파일 없음)

- 파티 종류 탭 그래픽
- 빈 슬롯 + 글리프
- 정렬 드롭다운 전용 아트
- 직업 필터 “전체” 아이콘

---

## 7. 사양서 연결

| 문서 | 역할 |
|---|---|
| `Design_Documents/party_formation_ui_v1.0/GuildMaster_Guild_Party_Formation_UI_Spec_v1.0.pdf` | 영역·행동 기준 (**유일 PDF**) |
| `docs/ui/guild_party_formation_ui_spec_reference.md` | PDF 요약 |
| `docs/ui/guild_party_formation_asset_mapping.md` | 1차 영역↔파일 표 |
| `docs/ui/guild_party_formation_missing_assets.md` | 1차 갭 |
| `docs/ui/party_ui_folder_structure_review.md` | 폴더·SHA·중복 정리 |
| **본 문서** | 최종 A/B/C/D 확정 매핑 |
| `PKG:references/party_formation_reference.webp` | 레이아웃 참조만 |
