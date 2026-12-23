# Party UI Asset Inventory

실측 조사일: 2026-12-01 (Asia/Seoul).  
범위: 기존 저장소 지정 폴더 + `GuildMaster_Party_UI_Assets_v1.0` 패키지.  
**코드·이미지 변경 없음.** 디스크에 실제로 존재하는 파일만 기록.

관련 문서:

- `docs/ui/party_ui_asset_duplicate_check.md`
- `docs/ui/party_ui_final_asset_mapping.md`
- PDF: `Design_Documents/party_formation_ui_v1.0/GuildMaster_Guild_Party_Formation_UI_Spec_v1.0.pdf`
- 패키지 루트: `Design_Documents/party_formation_ui_v1.0/package/`

투명 배경 판정:

- **Y (투명)** — α=0 영역이 충분하거나 코너가 완전 투명
- **부분** — α 채널은 있으나 완전 투명 픽셀이 적고 헤일/반투명 위주
- **N** — 실질적으로 불투명하거나 알파 채널 없음

---

## 1. `assets/ui/party/frames/` (6)

| 파일명 | 해상도 | 크기 | 모드 | 투명 배경 |
|---|---|---|---|---|
| `card_frame_compact.png` | 437×434 | 308.3 KB | RGBA | Y (투명) |
| `card_frame_default.png` | 340×548 | 297.3 KB | RGBA | Y (투명) |
| `card_frame_selected.png` | 387×569 | 380.0 KB | RGBA | Y (투명) |
| `detail_panel.png` | 515×299 | 296.3 KB | RGBA | Y (투명) |
| `icon_frame.png` | 318×315 | 137.9 KB | RGBA | Y (투명) |
| `party_slot_bar.png` | 457×174 | 153.6 KB | RGBA | Y (투명) |

런타임 참조 (`party_formation_panel.gd`): `card_frame_default`, `card_frame_selected`(상수만; 선택 rim은 스타일박스), `detail_panel`, `party_slot_bar`.

---

## 2. `assets/ui/party/menu/` (6 PNG + manifest)

| 파일명 | 해상도 | 크기 | 모드 | 투명 배경 |
|---|---|---|---|---|
| `nav_facility.png` | 72×88 | 8.0 KB | RGBA | 부분 |
| `nav_members.png` | 72×88 | 7.6 KB | RGBA | 부분 |
| `nav_party.png` | 72×88 | 10.8 KB | RGBA | 부분 |
| `nav_party_normal.png` | 72×88 | 10.0 KB | RGBA | 부분 |
| `nav_party_selected.png` | 72×88 | 10.8 KB | RGBA | 부분 |
| `nav_stats.png` | 72×88 | 8.5 KB | RGBA | 부분 |
| `manifest.json` | — | 1.1 KB | JSON | — |

역할: 좌측 메뉴(길드원/파티/능력치/시설) 버튼 아트. 신규 패키지에 대응 파일 없음.

---

## 3. `assets/ui/party/summary_icons/` (5)

| 파일명 | 해상도 | 크기 | 모드 | 투명 배경 |
|---|---|---|---|---|
| `icon_avg_level.png` | 292×294 | 140.7 KB | RGBA | Y (투명) |
| `icon_combat.png` | 280×300 | 134.0 KB | RGBA | Y (투명) |
| `icon_jobs.png` | 277×321 | 142.3 KB | RGBA | Y (투명) |
| `icon_party.png` | 319×306 | 164.2 KB | RGBA | Y (투명) |
| `icon_synergy.png` | 303×317 | 154.6 KB | RGBA | Y (투명) |

역할: 현재 파티 요약 타일(인원/평균레벨/직업집계/전투력/시너지).  
`icon_jobs.png`는 **직업 5종 개별 배지**가 아니라 검·활·지팡이가 합쳐진 **집계 문장**이다.

---

## 4. `assets/sprites/icons/` (12)

| 파일명 | 해상도 | 크기 | 모드 | 투명 배경 |
|---|---|---|---|---|
| `gate.png` | 32×32 | 0.3 KB | RGBA | Y (투명) |
| `gold.png` | 32×32 | 0.3 KB | RGBA | Y (투명) |
| `guild.png` | 32×32 | 0.3 KB | RGBA | Y (투명) |
| `inn.png` | 32×32 | 0.3 KB | RGBA | Y (투명) |
| `med.png` | 32×32 | 0.3 KB | RGBA | Y (투명) |
| `quest.png` | 32×32 | 0.3 KB | RGBA | Y (투명) |
| `rep.png` | 32×32 | 0.3 KB | RGBA | Y (투명) |
| `shop.png` | 32×32 | 0.3 KB | RGBA | Y (투명) |
| `smith.png` | 32×32 | 0.3 KB | RGBA | Y (투명) |
| `storage.png` | 32×32 | 0.3 KB | RGBA | Y (투명) |
| `time.png` | 32×32 | 0.3 KB | RGBA | Y (투명) |
| `train.png` | 32×32 | 0.3 KB | RGBA | Y (투명) |

역할: 타운/시설 HUD용 저해상도 칩. 파티 화면에서는 현재 코드가 스탯·스킬 **임시 폴백**으로 일부 사용 (`med`, `train`, `guild`, `rep`, `storage`, `quest`, `gate`, `smith`).

---

## 5. `assets/sprites/items/` (26)

전부 64×64 RGBA, 투명 배경 Y. 인벤/상점 소형 아이콘.

| 파일명 | 크기 |
|---|---|
| `amulet_ward.png` | 3.2 KB |
| `armor_chain.png` | 2.5 KB |
| `armor_leather.png` | 2.3 KB |
| `axe_battle.png` | 2.2 KB |
| `belt_power.png` | 1.9 KB |
| `blade_rune.png` | 2.7 KB |
| `boots_leather.png` | 1.9 KB |
| `crystal_fire.png` | 2.8 KB |
| `dagger_swift.png` | 2.3 KB |
| `elixir_str.png` | 2.6 KB |
| `enhance_stone.png` | 4.2 KB |
| `helm_iron.png` | 2.3 KB |
| `leather_scrap.png` | 2.9 KB |
| `ore_iron.png` | 2.9 KB |
| `ore_mithril.png` | 3.4 KB |
| `plate_guardian.png` | 2.8 KB |
| `potion_hp_m.png` | 3.7 KB |
| `potion_hp_s.png` | 3.6 KB |
| `potion_mp_m.png` | 3.7 KB |
| `potion_mp_s.png` | 3.6 KB |
| `ring_copper.png` | 3.3 KB |
| `ring_silver.png` | 3.7 KB |
| `shield_wood.png` | 3.4 KB |
| `staff_oak.png` | 2.2 KB |
| `sword_basic.png` | 2.4 KB |
| `sword_steel.png` | 2.5 KB |

---

## 6. `assets/items/` (43)

전부 256×256 RGBA, 투명 배경 Y. 고해상도 아이템 일러스트.  
(이전 문서 헤더의 “41”은 오류 → 디스크 실측 **43**으로 정정.)

| 파일명 | 크기 |
|---|---|
| `battle_axe.png` | 45.9 KB |
| `bow.png` | 2.8 KB |
| `chain_armor.png` | 3.2 KB |
| `copper_ring.png` | 3.4 KB |
| `crest_shield.png` | 3.2 KB |
| `double_axe.png` | 59.3 KB |
| `enhance_stone.png` | 5.2 KB |
| `fire_crystal.png` | 2.6 KB |
| `flanged_mace.png` | 41.4 KB |
| `gem_dagger.png` | 42.8 KB |
| `gold_pouch.png` | 3.0 KB |
| `hand_axe.png` | 48.0 KB |
| `health_potion.png` | 3.2 KB |
| `health_potion_mid.png` | 3.2 KB |
| `iron_helmet.png` | 1.9 KB |
| `iron_ore.png` | 3.0 KB |
| `iron_sword.png` | 36.2 KB |
| `leather_armor.png` | 3.2 KB |
| `leather_boots.png` | 1.4 KB |
| `leather_helmet.png` | 1.4 KB |
| `leather_scrap.png` | 2.9 KB |
| `lion_hammer.png` | 64.0 KB |
| `magic_crystal.png` | 5.2 KB |
| `magic_staff.png` | 3.9 KB |
| `mana_potion.png` | 3.3 KB |
| `mana_potion_mid.png` | 3.3 KB |
| `mithril_ore.png` | 3.2 KB |
| `ornate_rapier.png` | 36.2 KB |
| `ornate_sword.png` | 49.1 KB |
| `plate_armor.png` | 2.7 KB |
| `power_belt.png` | 1.0 KB |
| `ritual_dagger.png` | 42.0 KB |
| `rusty_sword.png` | 41.2 KB |
| `scimitar.png` | 45.7 KB |
| `silver_ring.png` | 3.5 KB |
| `spiked_flail.png` | 61.8 KB |
| `spiked_mace.png` | 40.2 KB |
| `steel_arming_sword.png` | 36.9 KB |
| `strength_elixir.png` | 2.2 KB |
| `twin_daggers.png` | 52.4 KB |
| `ward_amulet.png` | 2.7 KB |
| `wooden_shield.png` | 5.9 KB |
| `wooden_sword.png` | 41.2 KB |

코드에서 파티 스킬/스탯 폴백으로 **실존** 참조되는 예: `crest_shield.png`, `health_potion.png`, `fire_crystal.png`.  
코드에 적혀 있으나 **디스크에 없는** 경로(조사 시점): `blade_zwei.png`, `crystal_shadow.png`, `amulet_flame.png`, `armor_knight.png`, `cloak_shadow.png` → `_first_tex`가 다음 후보로 넘어감.

---

## 7. 초상화 (변경 금지 · 확인만)

| Job | 경로 | 해상도 | 크기 | 모드 | 투명 |
|---|---|---|---|---|---|
| lord | `assets/sprites/characters/portrait_lord.png` | 96×96 | 15.7 KB | RGBA | Y |
| tank | `assets/sprites/characters/portrait_tank.png` | 96×96 | 19.3 KB | RGBA | Y |
| dps | `assets/sprites/characters/portrait_dps.png` | 96×96 | 18.0 KB | RGBA | Y |
| healer | `assets/sprites/characters/portrait_healer.png` | 96×96 | 18.5 KB | RGBA | Y |
| mage | `assets/sprites/characters/portrait_mage.png` | 96×96 | 18.7 KB | RGBA | Y |

`PORTRAIT_CROP` (`party_formation_panel.gd`, 유지):

| job | Rect2 (x, y, w, h) |
|---|---|
| lord | (0, 0, 65, 93) |
| tank | (0, 7, 96, 87) |
| dps | (0, 2, 96, 88) |
| healer | (0, 4, 96, 91) |
| mage | (0, 0, 96, 93) |

---

## 8. 신규 패키지 `Design_Documents/party_formation_ui_v1.0/package/`

경로 접두어: `Design_Documents/party_formation_ui_v1.0/package/`

### 8.1 직업 아이콘 5

| 상대 경로 | 해상도 | 크기 | 모드 | 투명 배경 | 시각 요약 |
|---|---|---|---|---|---|
| `assets/icons/job/job_leader.png` | 256×256 | 131.1 KB | RGBA | 부분 | 금 왕관+월계수 |
| `assets/icons/job/job_tank.png` | 256×256 | 125.9 KB | RGBA | 부분 | 은·청 사분면 방패 |
| `assets/icons/job/job_dealer.png` | 256×256 | 126.8 KB | RGBA | 부분 | 교차 장검 |
| `assets/icons/job/job_healer.png` | 256×256 | 119.1 KB | RGBA | 부분 | 녹색 십자 |
| `assets/icons/job/job_mage.png` | 256×256 | 130.6 KB | RGBA | 부분 | 보라 별/룬 |

공통: 동일 금색 사각 프레임 + 어두운 내부. 완전 투명 픽셀은 극소수(헤일).

### 8.2 능력치 아이콘 3

| 상대 경로 | 해상도 | 크기 | 모드 | 투명 배경 | 시각 요약 |
|---|---|---|---|---|---|
| `assets/icons/stat/stat_hp.png` | 256×256 | 115.9 KB | RGBA | N (전역 헤이즈) | 빨간 하트 |
| `assets/icons/stat/stat_atk.png` | 256×256 | 121.7 KB | RGBA | N (전역 헤이즈) | 대각 검+충격광 |
| `assets/icons/stat/stat_def.png` | 256×256 | 125.5 KB | RGBA | N (전역 헤이즈) | 파란 방패 |

### 8.3 스킬 아이콘 6 (스타일 샘플)

| 상대 경로 | 해상도 | 크기 | 모드 | 투명 배경 | 시각 요약 |
|---|---|---|---|---|---|
| `assets/icons/skill/skill_slash.png` | 256×256 | 124.2 KB | RGBA | N (헤이즈) | 검 슬래시 궤적 |
| `assets/icons/skill/skill_guard.png` | 256×256 | 126.4 KB | RGBA | N (헤이즈) | 발광 방패 |
| `assets/icons/skill/skill_command.png` | 256×256 | 123.3 KB | RGBA | 부분 | 왕관 |
| `assets/icons/skill/skill_burst.png` | 256×256 | 124.6 KB | RGBA | N (헤이즈) | 빨간 수정 파편 |
| `assets/icons/skill/skill_heal.png` | 256×256 | 119.3 KB | RGBA | N (헤이즈) | 잎+녹색 + |
| `assets/icons/skill/skill_arcane.png` | 256×256 | 128.7 KB | RGBA | N (헤이즈) | 보라 소용돌이 |

### 8.4 액션 아이콘 9

| 상대 경로 | 해상도 | 크기 | 모드 | 투명 배경 | 시각 요약 |
|---|---|---|---|---|---|
| `assets/icons/action/action_cancel.png` | 256×256 | 116.2 KB | RGBA | N (헤이즈) | 적색 X |
| `assets/icons/action/action_trash.png` | 256×256 | 108.5 KB | RGBA | N (헤이즈) | 휴지통 |
| `assets/icons/action/action_confirm.png` | 256×256 | 114.2 KB | RGBA | N (헤이즈) | 체크 |
| `assets/icons/action/action_pause.png` | 256×256 | 105.2 KB | RGBA | 부분 | 일시정지 |
| `assets/icons/action/action_play.png` | 256×256 | 108.5 KB | RGBA | 부분 | 재생 |
| `assets/icons/action/action_fast_forward.png` | 256×256 | 111.2 KB | RGBA | 부분 | 빨리감기 |
| `assets/icons/action/action_home.png` | 256×256 | 115.2 KB | RGBA | 부분 | 집 |
| `assets/icons/action/action_map.png` | 256×256 | 121.4 KB | RGBA | 부분 | 지도 두루마리 |
| `assets/icons/action/action_location.png` | 256×256 | 114.0 KB | RGBA | 부분 | 위치 핀 |

### 8.5 프레임 · 참조

| 상대 경로 | 해상도 | 크기 | 모드 | 투명 배경 | 비고 |
|---|---|---|---|---|---|
| `assets/frames/ornate_character_card_frame_source.png` | 1263×1536 | 138.5 KB | **RGB** | N (알파 없음; 체커보드 픽셀 베이크) | 초상화 창·이름판·스킬 슬롯 3 |
| `references/party_formation_reference.webp` | 1536×864 | 136.2 KB | RGB | N | 레이아웃 참조 전용 |

인덱스: `ASSET_MANIFEST.csv`, `ASSET_MANIFEST.json`, `README.md`.

---

## 9. 폴더 요약

| 위치 | 이미지 수 | 비고 |
|---|---|---|
| `assets/ui/party/frames/` | 6 | 라이브 카드/슬롯 키트 |
| `assets/ui/party/menu/` | 6 | 좌측 네비 |
| `assets/ui/party/summary_icons/` | 5 | 파티 요약 |
| `assets/sprites/icons/` | 12 | 시설 HUD 칩 |
| `assets/sprites/items/` | 26 | 64px 아이템 |
| `assets/items/` | **43** | 256px 아이템 |
| 패키지 `assets/` (icons+frame) | 24 | Design_Documents 전용 (미설치) |
| 패키지 references | 1 | layout webp |
| 초상화 5 | 5 | 경로 고정 |

PDF 원본은 `Design_Documents/party_formation_ui_v1.0/GuildMaster_Guild_Party_Formation_UI_Spec_v1.0.pdf` 한 곳만.  
폴더/중복 상세: `docs/ui/party_ui_folder_structure_review.md`.
