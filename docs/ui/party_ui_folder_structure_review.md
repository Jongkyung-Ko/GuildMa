# Party UI Folder Structure Review

조사일: 2026-12-01 (Asia/Seoul)  
브랜치 목적: 파티 UI **설계 자료만** `main` 기준으로 정리 (게임 코드·런타임 `assets/` 미변경).

관련 문서: `party_ui_asset_inventory.md`, `party_ui_asset_duplicate_check.md`, `party_ui_final_asset_mapping.md`

---

## 1. 런타임 vs 설계용 구분

| 구분 | 위치 | 이번 작업 |
|---|---|---|
| **런타임** | `assets/ui/party/`, `assets/sprites/`, `assets/items/` | 읽기·검사만. **이동/삭제/덮어쓰기 없음** |
| **설계용** | `Design_Documents/party_formation_ui_v1.0/` | 패키지 유지, PDF 중복 제거, manifest BOM 수정 |
| **문서** | `docs/ui/party_ui_*.md`, `guild_party_formation_*.md` | 실측 기준으로 갱신 |

패키지 에셋을 `assets/ui/party/`에 설치하지 않음.

---

## 2. 최종 설계 패키지 폴더 트리

```
Design_Documents/party_formation_ui_v1.0/
├── GuildMaster_Guild_Party_Formation_UI_Spec_v1.0.pdf   ← 사양서 원본 (유일)
├── README.md
└── package/
    ├── ASSET_MANIFEST.csv          (25 rows, BOM 제거)
    ├── ASSET_MANIFEST.json         (25 entries)
    ├── README.md
    ├── assets/
    │   ├── frames/                 (1) ornate_character_card_frame_source.png
    │   └── icons/
    │       ├── job/                (5)
    │       ├── stat/               (3)
    │       ├── skill/              (6)
    │       └── action/             (9)
    └── references/
        └── party_formation_reference.webp
```

### 폴더별 파일 수 (설계 패키지)

| 경로 | 파일 수 | manifest category |
|---|---|---|
| `package/assets/icons/job/` | 5 | job |
| `package/assets/icons/stat/` | 3 | stat |
| `package/assets/icons/skill/` | 6 | skill |
| `package/assets/icons/action/` | 9 | action |
| `package/assets/frames/` | 1 | frame |
| `package/references/` | 1 | reference |
| **합계** | **25** | csv=json=disk **일치** |

분류(job/stat/skill/action/frames)는 파일명·manifest·폴더가 일치한다.

---

## 3. 런타임 조사 폴더 파일 수 (변경 없음)

| 폴더 | 이미지 수 |
|---|---|
| `assets/ui/party/frames/` | 6 |
| `assets/ui/party/menu/` | 6 |
| `assets/ui/party/summary_icons/` | 5 |
| `assets/sprites/icons/` | 12 |
| `assets/sprites/items/` | 26 |
| `assets/items/` | **43** (이전 문서 헤더 41 → 정정) |
| 패키지 `package/assets/` | 24 (+ reference webp는 references/) |

---

## 4. PDF 중복 정리

| 경로 | SHA-256 | 조치 |
|---|---|---|
| `Design_Documents/party_formation_ui_v1.0/GuildMaster_Guild_Party_Formation_UI_Spec_v1.0.pdf` | `322be67c…533b74` | **유지 (원본)** |
| `docs/ui/GuildMaster_Guild_Party_Formation_UI_Spec_v1.0.pdf` | `322be67c…533b74` (원본과 **바이트 동일**) | **제거** |
| `…/package/docs/GuildMaster_…Spec_v1.0.pdf` | `078b025b…8bef04` (바이트 다름, **추출 텍스트 SHA 동일**) | **제거** (동일 문서의 다른 바이너리 재출력으로 판단; 원본으로 통일) |

문서 링크는 모두 원본 경로로 통일.

---

## 5. 완전 중복 파일 (SHA-256)

런타임 파일은 **삭제하지 않음** (역할 유지 / 금지 사항).

| SHA-256 (앞 16자) | 파일들 | 역할 판정 | 조치 |
|---|---|---|---|
| `b3a6b163fb0a5e73…` | `assets/ui/party/menu/nav_party.png` · `nav_party_selected.png` | 바이트 단위 동일. 선택 상태 아트와 일반 별칭이 동일 픽셀 | **유지** (런타임). 문서에 중복으로 기록 |
| `4f5189a6ea85f468…` | `assets/items/enhance_stone.png` · `magic_crystal.png` | 서로 다른 아이템 ID, 동일 픽셀 | **유지** (아이템 레지스트리 역할 분리) |
| `7a4fab537d327f9e…` | `assets/items/rusty_sword.png` · `wooden_sword.png` | 서로 다른 아이템 ID, 동일 픽셀 | **유지** |

설계 패키지 ↔ 런타임 간 **동일 SHA / 동일 basename 충돌: 없음**.

### `nav_party*` 상세

| 파일 | 바이트 | SHA | phash vs selected |
|---|---|---|---|
| `nav_party.png` | 11027 | `b3a6…` | 동일 파일 |
| `nav_party_selected.png` | 11027 | `b3a6…` | — |
| `nav_party_normal.png` | 10193 | `3055…` (다름) | phash 거리 **0** (시각적 동일 계열, 색 톤만 다름 — 전 픽셀 RGB 미세 차이) |

`guild_hall_screen.gd`는 normal/selected 쌍을 사용. **역할이 다르므로 삭제 금지.**

---

## 6. 유사 이미지 (perceptual hash ≤ 6, SHA 비동일)

주요 클러스터 (전부 런타임 · 삭제 안 함):

| 클러스터 | 예 | 비고 |
|---|---|---|
| 시설 칩 32×32 | `gate/gold/guild/inn/med/quest/smith/storage/train` 등 | 원형 칩 실루엣 동일·색만 다름 → phash 0에 가까움 |
| 포션/반지 | `health_potion`↔`mana_potion` (phash 0), ring copper↔silver | 색 변형 |
| `nav_party_normal` ↔ `nav_party(_selected)` | phash 0 | 위 §5 |
| basename만 공유 | `enhance_stone.png`, `leather_scrap.png` in `sprites/items`(64) vs `items`(256) | 해상도·SHA 다름. 이중 해상도 세트 |

패키지 아이콘(job/stat/skill/action)끼리는 프레임이 같아 서로 유사할 수 있으나 **역할·파일명 분류가 다르므로 유지**.

---

## 7. 제거한 중복 파일과 사유

| 제거 경로 | 사유 |
|---|---|
| `docs/ui/GuildMaster_Guild_Party_Formation_UI_Spec_v1.0.pdf` | 원본과 SHA-256 완전 동일 |
| `Design_Documents/party_formation_ui_v1.0/package/docs/GuildMaster_…pdf` | 텍스트 동일·바이너리만 다른 중복 등록 → 원본 단일화 |

런타임 PNG **0건 제거**.

---

## 8. Manifest · 문서 정합성

| 검사 | 결과 |
|---|---|
| csv 행 수 == json 항목 == disk 이미지(+webp) | **25 = 25 = 25** |
| manifest 경로 실존 | 전부 True |
| CSV UTF-8 BOM (`\ufefffile`) | **제거 완료** → 헤더 `file` |
| `assets/items` 문서 개수 | **43**으로 정정 (구 헤더 41 오류) |
| 존재하지 않는 문서 경로 | PDF 사본·`package/docs` 링크 제거 |

---

## 9. 유지할 파일 (요약)

**설계용 유지**

- 원본 PDF 1
- 패키지 아이콘 24 + 프레임 1 + 참조 webp 1
- manifest / README

**런타임 유지 (검사만)**

- `assets/ui/party/**` 전부
- `assets/sprites/icons|items/**`, `assets/items/**`
- 초상화 `portrait_*.png` 및 `PORTRAIT_CROP` (코드 미변경)

---

## 10. 최종 SHA-256 검사 결과 (핵심)

```
canonical PDF:
322be67c06264447c9ab7bf9f6f5fa6e18ef398922fcbcf7bb1badd5fc533b74

nav_party.png == nav_party_selected.png:
b3a6b163fb0a5e7398d632b8f5638c9b99d6d10afee69d024c30da830a220e4a

nav_party_normal.png (distinct):
3055873e4f0156acbbe6d75d9af3046d2d9e439b34a00ec145f0ec715cc5d2a0

items enhance_stone.png == magic_crystal.png:
4f5189a6ea85f468ceb0721fe2688294b983e9b583e08a9f65dbfe0146b44706

items rusty_sword.png == wooden_sword.png:
7a4fab537d327f9ee8d547fe630dfa65f8e18670c5b12ae2e4a43c6f3cf4d420
```

스캔 범위 이미지 총 **122**파일 (런타임 조사 폴더 + 패키지 assets).  
설계 패키지와 런타임 사이 exact SHA 교차 중복 **0**.

---

## 11. PR 범위 메모

이전 PR #88은 `cursor/stats-item-design-v12-7edc` 기반이라 아이템/전투/스탯 변경이 섞여 있었다.  
본 정리는 `main`에서 분기한 `cursor/party-ui-folder-structure-7edc`에 **파티 UI 설계 파일만** 포함한다.
