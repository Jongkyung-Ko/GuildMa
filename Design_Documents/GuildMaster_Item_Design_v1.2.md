# GuildMaster — 아이템 기술서 및 에셋 관리 규격

**Version 1.5.4 | 2026-12-24**  
**문서 목적:** 무기·방어구·장신구·소모품·재료·공성 병기의 데이터 규격과 고유 ID, 이미지 저장소 구조, 장비 강화(+N) 및 특수석 함입 설계를 정의한다.

> 본 문서는 GuildMaster의 아이템 데이터 및 시각 에셋을 연결하기 위한 별도 기술서다. 실제 이미지 파일은 Markdown에 내장하지 않고 `Assets/Items/`에 저장한다. 본문에 기재된 아이템 분류와 코드 체계는 프로젝트 데이터의 기준으로 사용한다. 개별 아이템의 능력치와 강화·특수석 효과 수치에는 초기 밸런스 제안값을 포함한다. 이 값은 구현 및 전투 테스트를 위한 시작값이며, 최종 확정값이 아니다. 가격·드롭률은 별도 확정 전까지 미정으로 취급한다.
>
> **v1.2.4 변경:** 북부(아이스크라운)·남부(어비스칼) 전용 무기 10종 설계·아이콘(`ART_CREATED`) 추가. 기존 무기 상점가 **1/3 재조정**.  
> **런타임(후속 반영):** `data/items.json` 등록, `shop_regions`/`min_design_village` 상점 필터, 창고·대장간 장착 경로 사용 가능.  
> **v1.3.0 변경:** §13 장비 강화(+N) 및 특수석 함입 설계·런타임 추가.  
> **v1.4.0 변경:** §7.4 엘프 세계(Lv.200–300)·오크 세계(Lv.300–400)의 무기·방어구·물약 설계 초안. 이번 개정은 문서만 다루며 `data/items.json`·아이콘·상점 필터는 후속 구현이다.  
> **v1.5.0 변경:** §7.5 파티 전투 소모품. 사냥터·던전·미션에서 물약과 같은 전투 아이템 칸으로 사용한다. 절대무적·공격/방어 증강, 전체 폭탄, AI봇·몬스터 소환을 `data/items.json`과 아이콘에 등록한다.  
> **v1.5.1 변경:** 드래곤·골렘·마왕 소환 표시 크기를 기존 대비 70%로 줄인다. 골렘은 걷기·공격 프레임을 재생한다. 절대무적·공격 증강·방어 증강이 유지되는 동안 대상은 무지개빛으로 반짝인다.  
> **v1.5.3 변경:** §7.5 소환 아이템과 폭탄(공격 소모품)을 공성 전장과 공성 보스 전투에서도 사용한다. 절대무적·공격 증강·방어 증강은 기존처럼 사냥터·던전·미션에서만 쓴다.  
> **v1.5.4 변경:** 절대무적·공격 증강·방어 증강도 공성에서 사용한다. 공성 전장에서 이 증강과 폭탄은 군주가 있는 성문에만 적용된다.

---

## 1. 공식 아이템 아트 기준

### 1.1 기준 이미지

공식 아이템 아이콘의 기준 이미지는 `판타지 RPG 아이템 아이콘 16종 세트.png`이다. 본 문서의 초기 아이템 레지스트리는 이 이미지에 실제로 포함된 16개 아이콘만을 기준으로 한다.

- 이미지 구성: 4열 × 4행, 총 16개 아이콘
- 이미지 사용 원칙: 원본 디자인을 임의로 변경하거나 다른 아이템 시트의 이미지로 대체하지 않는다.
- 원본 파일은 보존하고, 개별 아이콘 분리가 필요하면 원본의 아이콘을 그대로 추출한다.
- 인벤토리, 상점, 장비창, 보상 화면 등에서 동일한 아이템 ID는 동일한 아이콘을 사용한다.
- 아이콘의 개별 파일 경로는 실제 추출 및 저장이 완료된 뒤 확정한다.

### 1.2 16종 아이콘 확인 목록

| 위치(행-열) | 확인된 외형 | 문서상 작업명 | 분류 | 비고 |
|---|---|---|---|---|
| 1-1 | 녹슨 검 | 녹슨 검 | 무기/한손검 | 작업명 |
| 1-2 | 은빛 철검 | 철검 | 무기/한손검 | 작업명 |
| 1-3 | 푸른 보석 장식 검 | 보석 장식 검 | 무기/한손검 | 작업명 |
| 1-4 | 나무 검 | 나무 검 | 무기/한손검 | 작업명 |
| 2-1 | 원형 나무 방패 | 나무 원형 방패 | 방어구/방패 | 작업명 |
| 2-2 | 사자 문장 방패 | 문장 방패 | 방어구/방패 | 작업명 |
| 2-3 | 갈색 가죽 갑옷 | 가죽 갑옷 | 방어구/갑옷 | 작업명 |
| 2-4 | 은빛 판금 갑옷 | 판금 갑옷 | 방어구/갑옷 | 작업명 |
| 3-1 | 가죽 투구 | 가죽 투구 | 방어구/투구 | 작업명 |
| 3-2 | 철제 투구 | 철제 투구 | 방어구/투구 | 작업명 |
| 3-3 | 활 | 활 | 무기/활 | 작업명 |
| 3-4 | 푸른 보석 장식 지팡이 | 마법 지팡이 | 무기/지팡이 | 작업명 |
| 4-1 | 붉은 액체 물약 | 체력 물약 | 소모품/HP 물약 | 회복량 미정 |
| 4-2 | 푸른 액체 물약 | 마나 물약 | 소모품/MP 물약 | 회복량 미정 |
| 4-3 | 푸른 마력 수정 | 마력 수정 | 재료/결정·특수석 | 특수석 함입(마나계) 후보. §13 참고 |
| 4-4 | 금화가 담긴 주머니 | 골드 주머니 | 기타/재화 표현 | 골드 재화 표시용 |

위 이름은 이미지의 외형을 식별하기 위한 작업명이며, 세계관 설정에 따른 최종 명칭은 아니다. 이미지에서 확인할 수 없는 능력치, 등급, 가격, 효과는 확정하지 않는다.

---

## 2. 아이템 분류 체계

| 대분류 | 코드 | 세부 유형 | 용도 |
|---|---|---|---|
| 무기 | `WPN` | 검, 대검, 도끼, 창, 단검, 활, 지팡이, 둔기 | 공격 능력 및 전투 역할 강화 |
| 방어구 | `ARM` | 투구, 갑옷, 장갑, 신발, 방패 | 생존 및 방어 능력 강화 |
| 장신구 | `ACC` | 반지, 목걸이, 부적 | 보조 능력치 및 특수 효과 |
| 물약·소모품 | `CON` | HP 물약, MP 물약, 단체 HP/MP 물약, 해독제, 상태 회복제, 일시 강화 물약 | 사용 시 소모되는 회복·보조 아이템 |
| 재료 | `MAT` | 광석, 결정, 가죽, 천, 약초, 몬스터 부산물 | 제작·강화·교환에 사용 |
| 강화 재료 | `ENH` | 강화석, 마력 결정, 보호 촉매 | 장비 강화에 사용 |
| 퀘스트 아이템 | `QST` | 의뢰 증표, 던전 열쇠, 보스 전리품 | 특정 의뢰·진행 조건에 사용 |
| 기타 | `ETC` | 보관·이벤트·분류 미정 아이템 | 위 분류에 포함되지 않는 아이템 |

### 2.1 장비 슬롯

| 슬롯 코드 | 슬롯명 | 장착 대상 |
|---|---|---|
| `MAIN` | 주무기 | 무기 |
| `OFF` | 보조 장비 | 방패 또는 보조 무기 |
| `HEAD` | 머리 | 투구 |
| `BODY` | 몸통 | 갑옷 |
| `HANDS` | 손 | 장갑 |
| `FEET` | 발 | 신발 |
| `BACK` | 등 | 망토 등 |
| `RING` | 반지 | 반지 |
| `NECK` | 목 | 목걸이 |
| `CHARM` | 부적 | 부적 |

장비 가능 직업과 슬롯 호환 규칙은 실제 직업별 장비 밸런스 문서에서 확정한다. 특정 직업 전용 여부가 확정되지 않은 장비는 기본적으로 `직업 제한 없음`으로 간주하지 말고 데이터에서 `미정`으로 관리한다.

---

## 3. 아이템 고유 ID 규칙

### 3.1 기본 형식

`ITM_{CATEGORY}_{TYPE}_{NNN}`

예시:
- `ITM_WPN_SWD_001` — 무기 / 검 / 001번
- `ITM_ARM_HLM_001` — 방어구 / 투구 / 001번
- `ITM_ACC_RNG_001` — 장신구 / 반지 / 001번
- `ITM_CON_HPP_001` — 소모품 / HP 물약 / 001번
- `ITM_MAT_ORE_001` — 재료 / 광석 / 001번

ID는 영구 고유값이다. 아이템 이름·설명·능력치가 바뀌어도 ID를 바꾸지 않는다. 삭제하거나 사용 중지한 ID도 다른 아이템에 재사용하지 않는다.

### 3.2 유형 코드

| 대분류 | 유형 | 코드 |
|---|---|---|
| 무기 | 한손검 | `SWD` |
| 무기 | 대검 | `GSW` |
| 무기 | 도끼 | `AXE` |
| 무기 | 창 | `SPR` |
| 무기 | 단검 | `DAG` |
| 무기 | 활 | `BOW` |
| 무기 | 지팡이 | `STF` |
| 무기 | 둔기 | `MCE` |
| 방어구 | 투구 | `HLM` |
| 방어구 | 갑옷 | `BDY` |
| 방어구 | 장갑 | `GLV` |
| 방어구 | 신발 | `BOT` |
| 방어구 | 방패 | `SHD` |
| 방어구 | 망토 | `CLO` |
| 장신구 | 반지 | `RNG` |
| 장신구 | 목걸이 | `NCK` |
| 장신구 | 부적 | `TAL` |
| 소모품 | HP 물약 | `HPP` |
| 소모품 | MP 물약 | `MPP` |
| 소모품 | 단체 HP 물약 | `PHP` |
| 소모품 | 단체 MP 물약 | `PMP` |
| 소모품 | 해독제 | `ANT` |
| 소모품 | 상태 회복제 | `CLR` |
| 소모품 | 강화 물약 | `BST` |
| 재료 | 광석 | `ORE` |
| 재료 | 결정 | `CRY` |
| 재료 | 가죽 | `LEA` |
| 재료 | 천 | `CLO` |
| 재료 | 약초 | `HER` |
| 재료 | 몬스터 부산물 | `MON` |
| 강화 재료 | 강화석 | `STN` |
| 강화 재료 | 마력 결정 | `MCR` |
| 강화 재료 | 보호 촉매 | `PRT` |
| 퀘스트 | 증표 | `TOK` |
| 퀘스트 | 열쇠 | `KEY` |
| 퀘스트 | 보스 전리품 | `TRP` |
| 공성 | 투석·발석 | `CAT` |
| 공성 | 화포·완구 | `CAN` |
| 공성 | 폭발물·뇌 | `BOM` |
| 공성 | 충차·파성 | `RAM` |
| 공성 | 운제·목갑 | `TOW` |
| 공성 | 화차·신기전 | `ARK` |
| 공성 | 노포·대형 쇠뇌 | `CRS` |

> 코드 표기 주의: 유형 코드는 영문 대문자 3자리로 통일한다. 유형 코드는 모두 영문 대문자 3자리로 통일한다.
> 공성 아이템 ID 형식: `ITM_SG_{TYPE}_{NNN}` (대분류 코드 `SG`).

### 3.3 ID 예시

| Item ID | 아이템명(작업명) | 분류 |
|---|---|---|
| `ITM_WPN_SWD_001` | 기사의 장검 | 한손검 |
| `ITM_WPN_GSW_001` | 기사의 대검 | 대검 |
| `ITM_WPN_STF_001` | 견습 마력 지팡이 | 지팡이 |
| `ITM_ARM_HLM_001` | 철제 투구 | 투구 |
| `ITM_ARM_BDY_001` | 기사의 흉갑 | 갑옷 |
| `ITM_ARM_GLV_001` | 강화 건틀릿 | 장갑 |
| `ITM_ARM_BOT_001` | 기사의 장화 | 신발 |
| `ITM_ARM_SHD_001` | 철제 방패 | 방패 |
| `ITM_ARM_CLO_001` | 수호자의 망토 | 망토 |
| `ITM_ACC_RNG_001` | 푸른 마력 반지 | 반지 |
| `ITM_CON_HPP_001` | 하급 생명 물약 | HP 물약 |
| `ITM_CON_MPP_001` | 하급 마나 물약 | MP 물약 |
| `ITM_CON_PHP_001` | 단체 체력 물약 | 단체 HP 물약 |
| `ITM_CON_PMP_001` | 단체 마나 물약 | 단체 MP 물약 |
| `ITM_MAT_ORE_001` | 철광석 | 광석 |
| `ITM_MAT_CRY_001` | 푸른 마력 결정 | 결정 |
| `ITM_ENH_STN_001` | 기본 강화석 | 강화석 |

아이템명은 기존 대장간 이미지의 시각적 요소를 바탕으로 한 초기 작업명이며, 이미지에 이름이 표시된 확정 데이터는 아니다.

---

## 4. 아이템 데이터 필드 규격

각 아이템은 최소한 아래 필드를 가진다.

| 필드 | 타입 | 필수 | 설명 |
|---|---|---|---|
| `item_id` | string | 필수 | 고유 아이템 ID |
| `name` | string | 필수 | 표시 이름 |
| `category` | enum | 필수 | `WPN/ARM/ACC/CON/MAT/ENH/QST/SG/ETC` |
| `type` | string | 필수 | 세부 유형 코드 |
| `rarity` | enum | 필수 | 아이템 등급 |
| `description` | string | 필수 | 아이템 설명 |
| `icon_path` | string | 필수 | 인벤토리 아이콘 경로 |
| `world_sprite_path` | string | 선택 | 바닥 드롭·월드 표시 이미지 |
| `equip_slot` | string | 장비만 | 장비 슬롯 |
| `allowed_classes` | array | 장비만 | 장착 가능 직업 |
| `stat_modifiers` | object | 필수(빈 객체 허용) | 장비 능력치 변경값. 예: `{"ATK": 5, "DEF": 2}` |
| `use_effect` | object | 소모품만 | 사용 시 회복·효과. 예: `{"restore_hp": 80}` / `{"restore_mp": 25, "target": "party"}` |
| `sell_price` | integer | 선택 | 상점 판매가. 미정이면 필드 생략 또는 null |
| `stack_limit` | integer | 필수 | 최대 중첩 수 |
| `sellable` | boolean | 필수 | 판매 가능 여부 |
| `tradable` | boolean | 필수 | 거래 가능 여부 |
| `consumable` | boolean | 필수 | 사용 시 소모 여부 |
| `item_status` | enum | 필수 | `DRAFT/READY/ACTIVE/DEPRECATED` |

`stat_modifiers`, 가격, 드롭률, 강화 한도 등의 밸런스 값은 별도 확정 전까지 미정으로 둘 수 있다. 필드 자체는 데이터 호환성을 위해 유지한다.

---

## 5. 등급 체계

장비 등급은 아이템의 희귀도와 획득 가치를 표시하는 용도다. 길드원 S/A/B/C/D 등급과는 별개 체계이며 혼용하지 않는다.

| 아이템 등급 | 코드 | UI 표시 권장 색상 | 설계 의미 |
|---|---|---|---|
| 일반 | `N` | 회색 | 기본 장비·재료 |
| 고급 | `U` | 초록색 | 일반보다 우수 |
| 희귀 | `R` | 파란색 | 유의미한 특성 또는 성능 |
| 영웅 | `E` | 보라색 | 높은 가치의 장비 |
| 전설 | `L` | 주황색/금색 | 매우 희귀한 장비 |
| 신화 | `M` | 붉은색 | 최상위 특별 아이템 |

등급별 능력치 배율, 드롭률, 강화 한도는 아직 확정하지 않는다. 등급은 UI 표시와 데이터 분류를 먼저 지원한다.

---

## 6. 이미지 에셋 코드 및 파일명 규칙

### 6.1 파일명

`{ITEM_ID}_{ASSET_TYPE}.{EXT}`

예시:
- `ITM_WPN_SWD_001_ICON.png`
- `ITM_WPN_SWD_001_WORLD.png`
- `ITM_WPN_SWD_001_EQUIP.png`

| 에셋 종류 | 접미사 | 설명 |
|---|---|---|
| 인벤토리 아이콘 | `_ICON` | 인벤토리·상점·장비 슬롯 |
| 월드 드롭 스프라이트 | `_WORLD` | 바닥에 떨어진 아이템 |
| 장착 외형 | `_EQUIP` | 캐릭터가 장착했을 때 외형 |
| 획득 연출 | `_GET` | 아이템 획득 효과가 별도 이미지일 때 |
| 강화 연출 | `_ENHANCE` | 강화 화면의 개별 아이템 연출 |

아이콘은 기본 1:1 정사각형 PNG, 투명 배경을 권장한다. 원본 제작 해상도와 게임 내 표시 크기는 아트 파이프라인 확정 후 조정한다.

### 6.2 저장소 폴더 구조

```text
GuildMaster/
├── Design_Documents/
│   └── GuildMaster_Item_Design.md
│
└── Assets/
    └── Items/
        ├── Icons/
        │   ├── Weapons/
        │   │   ├── Sword/
        │   │   ├── Greatsword/
        │   │   ├── Axe/
        │   │   ├── Spear/
        │   │   ├── Dagger/
        │   │   ├── Bow/
        │   │   ├── Staff/
        │   │   └── Mace/
        │   ├── Armor/
        │   │   ├── Helmet/
        │   │   ├── Body/
        │   │   ├── Gloves/
        │   │   ├── Boots/
        │   │   ├── Shield/
        │   │   └── Cloak/
        │   ├── Accessories/
        │   │   ├── Ring/
        │   │   ├── Necklace/
        │   │   └── Talisman/
        │   ├── Consumables/
        │   │   ├── Potions/
        │   │   └── Remedies/
        │   ├── Materials/
        │   ├── Enhancement/
        │   └── Quest/
        ├── World/
        ├── Equipment/
        └── Effects/
```

### 6.3 코드와 경로 연결 예시

| Item ID | 에셋 종류 | 경로 |
|---|---|---|
| `ITM_WPN_SWD_001` | 아이콘 | `Assets/Items/Icons/Weapons/Sword/ITM_WPN_SWD_001_ICON.png` |
| `ITM_ARM_BDY_001` | 아이콘 | `Assets/Items/Icons/Armor/Body/ITM_ARM_BDY_001_ICON.png` |
| `ITM_CON_HPP_001` | 아이콘 | `Assets/Items/Icons/Consumables/Potions/ITM_CON_HPP_001_ICON.png` |
| `ITM_MAT_ORE_001` | 아이콘 | `Assets/Items/Icons/Materials/ITM_MAT_ORE_001_ICON.png` |

경로는 프로젝트 루트 기준 상대 경로로 기록한다. 실제 파일이 생성되기 전에는 경로 예약 상태로만 관리한다.

---

## 7. 공식 초기 아이템 레지스트리 (16종)

아래 16개 항목만 현재 기준 이미지에서 확인된 공식 초기 아이템 목록이다. 이름은 외형을 구분하기 위한 작업명이며, 등급과 능력치 등 밸런스 값은 미확정이다. 아이콘 파일은 개별 추출 및 저장 전까지 원본 시트의 위치를 참조한다.

| Item ID | 작업명 | 분류/슬롯 | 원본 위치 | 등급 제안 | 초기 특성치 제안 | 상태 |
|---|---|---|---|---|---|---|
| `ITM_WPN_SWD_001` | 녹슨 검 | 무기/한손검·MAIN | 1행 1열 | 일반(N) | ATK +5 | DRAFT |
| `ITM_WPN_SWD_002` | 철검 | 무기/한손검·MAIN | 1행 2열 | 고급(U) | ATK +9 | DRAFT |
| `ITM_WPN_SWD_003` | 보석 장식 검 | 무기/한손검·MAIN | 1행 3열 | 희귀(R) | ATK +12, 치명타 확률 +2%p | DRAFT |
| `ITM_WPN_SWD_004` | 나무 검 | 무기/한손검·MAIN | 1행 4열 | 일반(N) | ATK +3 | DRAFT |
| `ITM_ARM_SHD_001` | 나무 원형 방패 | 방어구/방패·OFF | 2행 1열 | 일반(N) | DEF +4 | DRAFT |
| `ITM_ARM_SHD_002` | 문장 방패 | 방어구/방패·OFF | 2행 2열 | 희귀(R) | DEF +7, MDEF +3 | DRAFT |
| `ITM_ARM_BDY_001` | 가죽 갑옷 | 방어구/갑옷·BODY | 2행 3열 | 일반(N) | DEF +5, HP +15 | DRAFT |
| `ITM_ARM_BDY_002` | 판금 갑옷 | 방어구/갑옷·BODY | 2행 4열 | 고급(U) | DEF +9, HP +30 | DRAFT |
| `ITM_ARM_HLM_001` | 가죽 투구 | 방어구/투구·HEAD | 3행 1열 | 일반(N) | DEF +2, HP +10 | DRAFT |
| `ITM_ARM_HLM_002` | 철제 투구 | 방어구/투구·HEAD | 3행 2열 | 고급(U) | DEF +4, MDEF +2 | DRAFT |
| `ITM_WPN_BOW_001` | 활 | 무기/활·MAIN | 3행 3열 | 고급(U) | ATK +7, 치명타 확률 +2%p | DRAFT |
| `ITM_WPN_STF_001` | 마법 지팡이 | 무기/지팡이·MAIN | 3행 4열 | 고급(U) | MATK +8, MP +15 | DRAFT |
| `ITM_CON_HPP_001` | 체력 물약 | 소모품/HP 물약 | 4행 1열 | 일반(N) | 사용 시 HP 80 회복 (단일) | DRAFT |
| `ITM_CON_MPP_001` | 마나 물약 | 소모품/MP 물약 | 4행 2열 | 일반(N) | 사용 시 MP 50 회복 (단일) | DRAFT |
| `ITM_CON_PHP_001` | 단체 체력 물약 | 소모품/단체 HP 물약 | 추가 아이콘 | 희귀(R) | 살아 있는 아군 전원 HP 40 회복 | READY |
| `ITM_CON_PMP_001` | 단체 마나 물약 | 소모품/단체 MP 물약 | 추가 아이콘 | 희귀(R) | 살아 있는 아군 전원 MP 25 회복 | READY |
| `ITM_MAT_CRY_001` | 마력 수정 | 재료/결정·특수석 | 4행 3열 | 미정 | 장착 스탯 없음; 특수석 함입(마나계) 후보. §13 | DRAFT |
| `ITM_ETC_GLD_001` | 골드 주머니 | 기타/재화 표현 | 4행 4열 | 미정 | 사용/획득 시 골드 50 지급(초기 제안) | DRAFT |

**능력치 표기 기준:** 장비의 `ATK`, `MATK`, `DEF`, `MDEF`, `HP`, `MP`는 착용 중 캐릭터의 해당 능력치에 더하는 고정값이다. 치명타 확률은 퍼센트포인트(%p) 단위로 더한다. 물약 회복량은 사용 시 즉시 회복하는 양이며, 최대 HP/MP를 초과해 회복하지 않는다. 단체 물약은 대상이 “살아 있고 해당 자원이 최대치 미만인 아군 전원”이며, 한 명도 해당하지 않으면 사용하지 않고 수량을 소모하지 않는다. 마력 수정은 장착 스탯을 주지 않으며, 특수석 함입 시 마나계 효과를 부여한다(§13).

### 7.1 런타임 소모품 매핑 (`data/items.json`)

전투·상점 런타임 ID와 설계 ID의 대응. `heal_party: true`이면 전투에서 전원 적용.

| 런타임 ID | 표시명 | 효과 | 아이콘 |
|---|---|---|---|
| `potion_hp_s` | 체력 물약(소) | 단일 HP +30 | `assets/items/health_potion.png` |
| `potion_hp_m` | 체력 물약(중) | 단일 HP +80 | `assets/items/health_potion_mid.png` |
| `potion_mp_s` | 마나 물약(소) | 단일 MP +20 | `assets/items/mana_potion.png` |
| `potion_mp_m` | 마나 물약(중) | 단일 MP +55 | `assets/items/mana_potion_mid.png` |
| `potion_hp_party` | 단체 체력 물약 | 전원 HP +40 (`heal_party`) | `assets/items/party_health_potion.png` |
| `potion_mp_party` | 단체 마나 물약 | 전원 MP +25 (`heal_party`) | `assets/items/party_mana_potion.png` |
| `elixir_str` | 힘의 영약 | 전원 공격 +10 | `assets/items/strength_elixir.png` |

위 수치는 길드원·몬스터 능력치 설계서의 레벨 1 기준값과 비교해 잡은 **인간 세계 초반 밸런스 제안값**이다. 엘프·오크 세계 레벨에서는 이 회복량이 최대 HP/MP의 일부만 채우므로, 지역 티어 물약은 §7.4에 따로 둔다. 확정 밸런스가 아니며, 장착 슬롯 중복·직업별 제한·가격·드롭률은 후속 밸런스 작업에서 검증한다. 기존 v1.0의 28개 예시 목록은 실제 기준 이미지에 없는 아이템을 포함하므로 공식 레지스트리에서 제외했다. 이후 새 아이템 아트가 승인되면 별도 항목으로 추가하고 ID를 부여한다.

### 7.2 공성 병장기 레지스트리 (10종, ART_CREATED + MOTION_ART)

조선시대 병장기 모티프의 **배치형 소모 병기**. 일반 사냥·미션에서는 사용할 수 없다. 공성 성문·보스존(사냥터 보스 구역)에 소환되면 **이동 스프라이트 → 공격 스프라이트 → (해당 시) 탄환/충격 VFX** 순으로 연출한다.

#### 사용 규칙

| 규칙 | 내용 |
|---|---|
| 사용 장소 | `siege_gate`(공성 성문) 및/또는 `boss_zone`(보스·골렘·공성 구조물) |
| 역할 | `GATE` 성문만 · `ASSAULT` 보스존 우선 · `DUAL` 둘 다 |
| **성문용(`GATE`) 소멸** | **가동 시간이 끝나면 반드시 사라진다** (체력만으로 유지하지 않음) |
| 배치 | 사용 시 인벤 1개 소모. **동일 ID 공성기는 1기만 가동** — 타이머로 사라진 뒤에야 같은 공성기를 다시 호출할 수 있다 |
| 상점 | 카테고리 `siege`(공성). 구매 상세에 **설명·용도·사용 장소·가동 시간**을 표시 |
| 전투 연출 | `sprite_move` / `sprite_attack` / `sprite_projectile` (런타임 필드). 본체 384×384, 탄환·충격 256×256, RGBA 투명 배경 |

#### 목록

| Design ID | 런타임 ID | 이름 | 역할 | ATK | 가동(초) | 구조 HP | 가격 | 아이콘 | 상태 |
|---|---|---|---|---:|---:|---:|---:|---|---|
| `ITM_SG_CAT_001` | `siege_trebuchet` | 발석기 | GATE | 85 | **15** | 180 | 2800 | `assets/items/siege/trebuchet.png` | MOTION_ART |
| `ITM_SG_RAM_001` | `siege_battering_ram` | 충차 | GATE | 55 | **20** | 420 | 1900 | `assets/items/siege/battering_ram.png` | MOTION_ART |
| `ITM_SG_RAM_002` | `siege_gate_hammer` | 파성추 | GATE | 140 | **18** | 260 | 3400 | `assets/items/siege/gate_hammer.png` | MOTION_ART |
| `ITM_SG_CAN_001` | `siege_mortar` | 중완구 | DUAL | 70 | 20* | 220 | 3200 | `assets/items/siege/mortar.png` | MOTION_ART |
| `ITM_SG_CAN_002` | `siege_general_arrow` | 대장군전 | ASSAULT | 160 | 8† | 120 | 4500 | `assets/items/siege/general_arrow.png` | MOTION_ART |
| `ITM_SG_BOM_001` | `siege_thunder_bomb` | 비격진천뢰 | ASSAULT | 95 | 3‡ | 80 | 2200 | `assets/items/siege/thunder_bomb.png` | MOTION_ART |
| `ITM_SG_BOM_002` | `siege_scatter_gun` | 질려포 | DUAL | 35×5 | 18 | 150 | 2600 | `assets/items/siege/scatter_gun.png` | MOTION_ART |
| `ITM_SG_ARK_001` | `siege_hwacha` | 화차 | ASSAULT | 28×12 | 24 | 200 | 3800 | `assets/items/siege/hwacha.png` | MOTION_ART |
| `ITM_SG_TOW_001` | `siege_tower` | 운제 | GATE | 15 | **30** | 500 | 2400 | `assets/items/siege/siege_tower.png` | MOTION_ART |
| `ITM_SG_CRS_001` | `siege_ballista` | 노포 | DUAL | 110 | 16 | 160 | 3000 | `assets/items/siege/ballista.png` | MOTION_ART |

\*중완구: 시간 또는 구조물 HP 소진 중 먼저. †대장군전: 1발 후 포가 잔존 8초(성문 위력 40%). ‡비격진천뢰: 지연 후 폭발 1회.

아이콘 경로 예약(설계): `Assets/Items/Icons/Siege/{TYPE}/ITM_SG_{TYPE}_{NNN}_ICON.png`. 런타임은 `res://assets/items/siege/*.png`.

#### 7.2.1 소환 연출·탄환 아트 (사냥터/보스존)

런타임 폴더: `res://assets/sprites/siege/{folder}/`  
파일: `move.png`(이동·배치), `attack.png`(공격 동작), `projectile.png`(탄환 또는 충격/폭발 VFX).
모든 공성기는 공격 프레임 `attack_00.png`–`attack_05.png`와 탄환/충격 프레임 `projectile_00.png`–`projectile_02.png`을 재생한다. 발석기·노포·중완구 등 비행형은 투석/발사 프레임에서 탄환이 슬링·포구를 떠나 조준한 성문으로 날아간다. 충차·파성추 등 충격형은 타격 지점에 충격 프레임을 재생한다. 서문은 성문이 오른쪽이라 본체를 좌우 반전해 투석 방향이 성문을 향한다. 동문은 반전 없이 왼쪽 성문을 향한다.

| 런타임 ID | folder | 이동(`move_anim`) | 공격(`attack_anim`) | 탄환 종류(`projectile_kind`) | projectile 의미 |
|---|---|---|---|---|---|
| `siege_trebuchet` | `trebuchet` | `wheels_roll` 바퀴 전진·장전 | `arm_throw` 투석 암 스윙 | `stone` | 투석 암석 |
| `siege_battering_ram` | `battering_ram` | `wheels_roll` 충차 전진 | `ram_thrust` 용두 충돌 | `impact` | 충돌 파편·스파크(탄환 없음) |
| `siege_gate_hammer` | `gate_hammer` | `wheels_roll` 가대 이동 | `hammer_swing` 철추 하강 | `impact` | 타격 충격파 |
| `siege_mortar` | `mortar` | `wheels_reposition` 포가 재배치 | `muzzle_fire` 발사·반동 | `cannonball` | 철제 포환 |
| `siege_general_arrow` | `general_arrow` | `cart_roll` 발사대 이동 | `rocket_launch` 1발 발사 | `rocket_arrow` | 대장군전 로켓 화살 |
| `siege_thunder_bomb` | `thunder_bomb` | `place_fuse` 설치·도화선 | `detonate` 폭발 | `explosion` | 폭발 VFX(탄환 없음) |
| `siege_scatter_gun` | `scatter_gun` | `wheels_aim` 조준·이동 | `volley_fire` 다연장 발사 | `pellets` | 산탄 5발 팬 |
| `siege_hwacha` | `hwacha` | `wheels_roll` 화차 기동 | `rocket_salvo` 신기전 일제사 | `singijeon` | 신기전 1발 |
| `siege_tower` | `siege_tower` | `wheels_roll` 운제 전진 | `ladder_archer` 사다리 전개·엄호사격 | `arrow` | 탑상 화살 |
| `siege_ballista` | `ballista` | `wheels_reposition` 노포 재배치 | `bolt_fire` 볼트 발사 | `bolt` | 대형 쇠뇌 볼트 |

**연출 타이밍(제안, 전투 로직 미구현):**

1. 소환 → `sprite_move` 표시하며 배치 지점으로 이동(고정형은 짧은 배치 모션).
2. 사거리/타깃 확정 → `sprite_attack` 재생.
3. 원거리형은 `sprite_projectile`을 탄도 스프라이트로 비행; 근접/폭발형은 타격 지점에 `projectile`(impact/explosion)를 1회 재생.
4. `duration_sec` 또는 `despawn` 조건 충족 시 본체 소멸.

데이터 필드(런타임 `data/items.json`): `sprite_move`, `sprite_attack`, `sprite_projectile`, `move_anim`, `attack_anim`, `projectile_kind`.

**런타임 연출 (`siege_engine.gd`):** 소환 시 `sprite_move` 표시 → 사격 틱마다 `sprite_attack` 포즈 전환 → `projectile_kind`가 `impact`/`explosion`이면 성문(또는 타깃)에 `sprite_projectile` 충격 연출, 그 외는 엔진→타깃 비행 후 히트 플래시. 성문 HP·적 피해 틱과 동기.

### 7.3 지역 전용 무기 (북부·남부, ACTIVE)

중부(엘드리아, 마을 1–3, Lv 1–36)에는 **신규 무기를 추가하지 않는다**. 아래 10종은 북부·남부 성 지역 상점에서만 판매·출현한다. 런타임: `data/items.json` + `GameState.shop_items_by_category` / `item_available_in_shop`.

#### 7.3.1 가격 재조정 제안 (기존 무기 ×1/3)

현재 상점가가 사냥 골드 대비 과도하므로, 기존 무기 가격을 약 **1/3**로 낮춘다. (방어구·장신구 동일 비율 적용 여부는 후속 확정.)

| 런타임 ID | 이름 | ATK | 기존 가격 | **제안 가격** | 희귀도 |
|---|---|---:|---:|---:|---|
| `sword_basic` | 초보자 검 | 12 | 2400 | **800** | common |
| `staff_oak` | 참나무 지팡이 | 10 | 3000 | **1000** | common |
| `sword_steel` | 강철 장검 | 22 | 4800 | **1600** | uncommon |
| `axe_battle` | 전투 도끼 | 26 | 5200 | **1730** | uncommon |
| `dagger_swift` | 신속의 단검 | 16 | 6100 | **2030** | rare |
| `blade_rune` | 룬 검 | 38 | 14800 | **4930** | epic |

#### 7.3.2 출현 규칙 (제안)

| 규칙 | 내용 |
|---|---|
| 지역 키 | `shop_regions`: `["north"]` 또는 `["south"]` (중부 `central`/`eldria` 제외) |
| 성·마을 | 북부 Icecrown: 프로스트하임·스톤가드·그레이브홀 (Lv 37–72) / 남부 Abysscal: 데몬폴·데드크라운·어비스게이트 (Lv 73–100) |
| 중부 | 신규 무기 **미출현**. 기존 6종만 유지(가격 1/3 적용) |
| 아이콘 규격 | 256×256 RGBA, 검정 배경, 기존 `assets/items/*.png`와 동일 그래픽 수준 |
| 원본 | `tools/item_icon_replacements/regional_weapons/*_src.jpg` |
| 구현 상태 | 아이콘 `ART_CREATED`. `items.json` 등록·상점 필터·멤버 장착(`slot: weapon`) **ACTIVE** |

#### 7.3.3 북부 · 아이스크라운 (Frostlands) 전용 무기 5종

| Design ID | 런타임 ID | 이름 | 유형 | 희귀도 | ATK | 제안 가격 | 출현 | 아이콘 | 상태 |
|---|---|---|---|---|---:|---:|---|---|---|
| `ITM_WPN_SWD_101` | `sword_frost` | 서리날 검 | 한손검·MAIN | uncommon | 32 | 2800 | 프로스트하임+ | `assets/items/sword_frost.png` | ACTIVE |
| `ITM_WPN_AXE_101` | `axe_glacier` | 빙하 전투도끼 | 도끼·MAIN | rare | 40 | 3600 | 스톤가드+ | `assets/items/axe_glacier.png` | ACTIVE |
| `ITM_WPN_BOW_101` | `bow_northwind` | 북풍의 활 | 활·MAIN | rare | 34 | 3400 | 북부 전 마을 | `assets/items/bow_northwind.png` | ACTIVE |
| `ITM_WPN_STF_101` | `staff_rime` | 서리안개 지팡이 | 지팡이·MAIN | rare | 30† | 3200 | 그레이브홀+ | `assets/items/staff_rime.png` | ACTIVE |
| `ITM_WPN_DAG_101` | `dagger_permafrost` | 영구동토 단검 | 단검·MAIN | rare | 28 | 3000 | 북부 전 마을 | `assets/items/dagger_permafrost.png` | ACTIVE |

†지팡이: 런타임에 `matk` 분리가 없으면 우선 `atk`로 기록. 마법 분리는 후속.

#### 7.3.4 남부 · 어비스칼 (Abyss Peaks) 전용 무기 5종

| Design ID | 런타임 ID | 이름 | 유형 | 희귀도 | ATK | 제안 가격 | 출현 | 아이콘 | 상태 |
|---|---|---|---|---|---:|---:|---|---|---|
| `ITM_WPN_SWD_201` | `blade_abyss` | 심연의 검 | 한손검·MAIN | epic | 48 | 5200 | 데몬폴+ | `assets/items/blade_abyss.png` | ACTIVE |
| `ITM_WPN_AXE_201` | `axe_voidcleaver` | 공허 절도끼 | 도끼·MAIN | epic | 54 | 5800 | 데드크라운+ | `assets/items/axe_voidcleaver.png` | ACTIVE |
| `ITM_WPN_BOW_201` | `bow_doomstring` | 종말시위 활 | 활·MAIN | epic | 46 | 5400 | 남부 전 마을 | `assets/items/bow_doomstring.png` | ACTIVE |
| `ITM_WPN_STF_201` | `staff_nether` | 나락 지팡이 | 지팡이·MAIN | epic | 44† | 5600 | 어비스게이트 | `assets/items/staff_nether.png` | ACTIVE |
| `ITM_WPN_DAG_201` | `dagger_soulpierce` | 영혼관통 단검 | 단검·MAIN | epic | 42 | 5000 | 남부 전 마을 | `assets/items/dagger_soulpierce.png` | ACTIVE |

#### 7.3.5 티어 요약

| 구간 | 대표 ATK | 가격대(1/3 경제) | 비고 |
|---|---|---|---|
| 중부 (기존) | 10–38 | 800–4930 | 가격만 재조정 |
| 북부 (신규) | 28–40 | 2800–3600 | Icecrown 전용 |
| 남부 (신규) | 42–54 | 5000–5800 | Abysscal 전용 |

시작 골드 5000 기준: 중부 초반 무기는 즉시 구매 가능, 북부 무기는 사냥·미션 누적 후, 남부는 종반 목표 장비.

### 7.4 엘프·오크 세계 무기·방어구·물약 (DRAFT)

인간 세계 마을 1–9는 Lv.1–100이다. 그다음 세계는 `data/world/worlds.json`과 `GuildMaster_Leveling_Balance_v1.0.md` §2를 따른다.

| 세계 | 설계 마을 | 사냥 밴드 | 성 |
|---|---|---|---|
| 엘프 · 달빛숲 / 은빛고원 / 고대수림 | 10–18 | Lv.200–300 | 루나실 · 아르카디아 · 실피드 |
| 오크 · 붉은초원 / 철엄니 고원 / 잿불협곡 | 19–27 | Lv.300–400 | 그롬가르 · 카르가쉬 · 모르둠 |

현재 런타임 카탈로그의 최고 장비는 남부 무기(요구 레벨 73–97, ATK 42–54)와 요구 레벨 12·DEF 28인 방어구다. 물약은 §7.1의 인간 세계 초반 회복량만 있다. 엘프·오크 세계에 들어서면 이 장비와 물약은 그 세계 레벨에 맞지 않는다. 아래 목록은 그 공백을 메우는 **설계 초안**이며, 아이콘과 `items.json` 등록 전까지 상태는 `DRAFT`다.

장신구는 이번 개정 범위에 넣지 않는다. 인간 세계 북부·남부의 방어구·물약 티어 공백도 별도 후속으로 둔다.

#### 7.4.1 현재 공백과 상점 키

| 항목 | 현재 상태 |
|---|---|
| 무기 | 인간 중부 6종, 북부 5종, 남부 5종, 마왕 검 1종. 엘프·오크 전용 무기 없음 |
| 방어구 | 6종 모두 요구 레벨 1–12, 최고 DEF 28. 지역 티어 없음 |
| 물약 | 체력 소/중 30/80, 마나 소/중 20/55, 단체 40/25, 힘의 영약 공격 +10. 상위 티어 없음 |
| 장착 슬롯 | 런타임 방어 슬롯은 `armor` 하나다. 갑옷·방패·투구·장화는 같은 슬롯을 쓴다 |

상점 필터는 지금 성 지역만 본다. `arcadia`·`kargash`는 `north`, `sylphid`·`mordum`는 `south`로 가고, `lunasil`·`gromgar`는 `central`로 떨어진다. 그 결과 엘프 북부 상점에 요구 레벨 37–61의 아이스크라운 무기가, 엘프·오크 중부 상점에 인간 중부 장비가 열릴 수 있다. 설계 마을 번호 게이트만으로는 세계를 가르지 못한다. 엘프 마을 13은 밴드 13이라 북부 무기 `min_design_village` 4를 통과한다.

구현 때 상점 키를 세계별로 나눈다. 기존 `central` / `north` / `south`는 인간 세계 성에만 쓴다.

| 성 | 상점 키 | 설계 마을 | 사냥 밴드 | 지역 입장 레벨 |
|---|---|---|---|---:|
| 루나실 | `elf_central` | 10–12 | 200–235 | 200 |
| 아르카디아 | `elf_north` | 13–15 | 236–271 | 236 |
| 실피드 | `elf_south` | 16–18 | 272–300 | 272 |
| 그롬가르 | `orc_central` | 19–21 | 300–335 | 300 |
| 카르가쉬 | `orc_north` | 22–24 | 336–371 | 336 |
| 모르둠 | `orc_south` | 25–27 | 372–400 | 372 |

#### 7.4.2 출현 규칙

| 규칙 | 내용 |
|---|---|
| 지역 키 | `shop_regions`에 위 여섯 키 중 하나. 인간 키 `central`/`north`/`south`와 섞지 않는다 |
| 마을 게이트 | `min_design_village`는 그 지역 첫 마을(10, 13, 16, 19, 22, 25). 지역 후반 장비는 그 지역 셋째 마을 |
| 요구 레벨 | 무기·방어구 `req_level`은 출현 마을의 사냥 밴드 최저 이상 |
| 인간 장비 | `shop_regions`가 없는 인간 초반 장비·물약은 다른 세계 상점에도 남을 수 있다. 그 세계 레벨에서는 교체 대상이다 |
| 아이콘 | 256×256 RGBA, 검정 배경, 기존 `assets/items/*.png`와 같은 규격. 경로만 예약하고 파일은 아직 없다 |
| 구현 상태 | 문서 `DRAFT`. 아이콘·`items.json`·상점 키 분리는 후속 |

무기 수치는 남부 무기와 같은 비율을 유지한다. 같은 레벨 C등급 DPS의 기본 ATK 대비 물리 무기 ATK는 대략 25–30%다. 지팡이는 ATK보다 MATK를 높게 둔다. 방어구 중갑 DEF는 같은 레벨 C등급 탱커 기본 DEF의 대략 37–48%다. 물약 중급 회복량은 지역 입장 레벨 C등급 DPS 최대 HP, 마법사 최대 MP의 대략 35–40%다. 단체 물약 1인 회복량은 같은 티어 단일 중급의 절반 안팎이다.

#### 7.4.3 무기 30종

지역마다 검·도끼·활·지팡이·단검 5종. 지팡이는 `atk`와 `matk`를 같이 적는다.

**엘프 중부 · 달빛숲 (`elf_central`, 마을 10+, Lv.200)**

| Design ID | 런타임 ID | 이름 | 유형 | 희귀도 | ATK | MATK | 요구 | 제안 가격 | 출현 |
|---|---|---|---|---|---:|---:|---:|---:|---|
| `ITM_WPN_SWD_301` | `sword_moonlight` | 달빛 장검 | 한손검 | rare | 108 | — | 200 | 8200 | 실바렌+ |
| `ITM_WPN_AXE_301` | `axe_worldtree` | 세계수 전투도끼 | 도끼 | rare | 118 | — | 212 | 9000 | 이슬가+ |
| `ITM_WPN_BOW_301` | `bow_dew` | 이슬 활 | 활 | rare | 104 | — | 200 | 8600 | 달빛숲 전 마을 |
| `ITM_WPN_STF_301` | `staff_starlight` | 별빛 지팡이 | 지팡이 | epic | 96 | 124 | 224 | 8800 | 반딧불골+ |
| `ITM_WPN_DAG_301` | `dagger_silverleaf` | 은빛잎 단검 | 단검 | rare | 100 | — | 200 | 8400 | 달빛숲 전 마을 |

**엘프 북부 · 은빛고원 (`elf_north`, 마을 13+, Lv.236)**

| Design ID | 런타임 ID | 이름 | 유형 | 희귀도 | ATK | MATK | 요구 | 제안 가격 | 출현 |
|---|---|---|---|---|---:|---:|---:|---:|---|
| `ITM_WPN_SWD_311` | `sword_frostleaf` | 서리잎 검 | 한손검 | rare | 132 | — | 236 | 9800 | 서리잎+ |
| `ITM_WPN_AXE_311` | `axe_crystal` | 수정 전투도끼 | 도끼 | epic | 142 | — | 248 | 10800 | 별무리+ |
| `ITM_WPN_BOW_311` | `bow_silverwind` | 은빛바람 활 | 활 | rare | 128 | — | 236 | 10200 | 은빛고원 전 마을 |
| `ITM_WPN_STF_311` | `staff_mistwell` | 안개샘 지팡이 | 지팡이 | epic | 120 | 154 | 260 | 10400 | 안개샘+ |
| `ITM_WPN_DAG_311` | `dagger_starcluster` | 별무리 단검 | 단검 | rare | 124 | — | 236 | 10000 | 은빛고원 전 마을 |

**엘프 남부 · 고대수림 (`elf_south`, 마을 16+, Lv.272)**

| Design ID | 런타임 ID | 이름 | 유형 | 희귀도 | ATK | MATK | 요구 | 제안 가격 | 출현 |
|---|---|---|---|---|---:|---:|---:|---:|---|
| `ITM_WPN_SWD_321` | `sword_amberwood` | 호박숲 검 | 한손검 | epic | 156 | — | 272 | 11600 | 이끼문+ |
| `ITM_WPN_AXE_321` | `axe_vinecleaver` | 덩굴 절도끼 | 도끼 | epic | 168 | — | 284 | 12800 | 덩굴다리+ |
| `ITM_WPN_BOW_321` | `bow_twilight` | 황혼 활 | 활 | epic | 152 | — | 272 | 12000 | 고대수림 전 마을 |
| `ITM_WPN_STF_321` | `staff_eternal` | 영원의 지팡이 | 지팡이 | epic | 144 | 184 | 296 | 12400 | 황혼잎+ |
| `ITM_WPN_DAG_321` | `dagger_moonshadow` | 달그림자 단검 | 단검 | epic | 148 | — | 272 | 11800 | 고대수림 전 마을 |

**오크 중부 · 붉은초원 (`orc_central`, 마을 19+, Lv.300)**

| Design ID | 런타임 ID | 이름 | 유형 | 희귀도 | ATK | MATK | 요구 | 제안 가격 | 출현 |
|---|---|---|---|---|---:|---:|---:|---:|---|
| `ITM_WPN_SWD_401` | `sword_bloodbanner` | 피의깃발 검 | 한손검 | epic | 186 | — | 300 | 15200 | 피의깃발+ |
| `ITM_WPN_AXE_401` | `axe_ruststeppe` | 붉은초원 전투도끼 | 도끼 | epic | 198 | — | 312 | 16400 | 뼈문+ |
| `ITM_WPN_BOW_401` | `bow_bone` | 뼈시위 활 | 활 | epic | 182 | — | 300 | 15600 | 붉은초원 전 마을 |
| `ITM_WPN_STF_401` | `staff_skull` | 해골 지팡이 | 지팡이 | epic | 176 | 214 | 324 | 16000 | 북소리골+ |
| `ITM_WPN_DAG_401` | `dagger_scout` | 정찰 단검 | 단검 | epic | 180 | — | 300 | 15400 | 붉은초원 전 마을 |

**오크 북부 · 철엄니 고원 (`orc_north`, 마을 22+, Lv.336)**

| Design ID | 런타임 ID | 이름 | 유형 | 희귀도 | ATK | MATK | 요구 | 제안 가격 | 출현 |
|---|---|---|---|---|---:|---:|---:|---:|---|
| `ITM_WPN_SWD_411` | `sword_irontusk` | 철엄니 검 | 한손검 | epic | 210 | — | 336 | 17600 | 잿가루+ |
| `ITM_WPN_AXE_411` | `axe_chain` | 쇠사슬 전투도끼 | 도끼 | legend | 222 | — | 348 | 19000 | 쇠사슬+ |
| `ITM_WPN_BOW_411` | `bow_highland` | 고원 활 | 활 | epic | 206 | — | 336 | 18200 | 철엄니 전 마을 |
| `ITM_WPN_STF_411` | `staff_cinder` | 잿불 지팡이 | 지팡이 | legend | 200 | 244 | 360 | 18600 | 늑대이빨+ |
| `ITM_WPN_DAG_411` | `dagger_wolffang` | 늑대이빨 단검 | 단검 | epic | 204 | — | 336 | 17800 | 철엄니 전 마을 |

**오크 남부 · 잿불협곡 (`orc_south`, 마을 25+, Lv.372)**

| Design ID | 런타임 ID | 이름 | 유형 | 희귀도 | ATK | MATK | 요구 | 제안 가격 | 출현 |
|---|---|---|---|---|---:|---:|---:|---:|---|
| `ITM_WPN_SWD_421` | `sword_magma` | 용암 검 | 한손검 | legend | 236 | — | 372 | 20400 | 용암목+ |
| `ITM_WPN_AXE_421` | `axe_ashcleaver` | 잿불 절도끼 | 도끼 | legend | 248 | — | 384 | 22000 | 해골능+ |
| `ITM_WPN_BOW_421` | `bow_wyvern` | 와이번 활 | 활 | legend | 232 | — | 372 | 21000 | 잿불협곡 전 마을 |
| `ITM_WPN_STF_421` | `staff_chaos` | 혼돈 지팡이 | 지팡이 | legend | 224 | 272 | 396 | 21400 | 검은굴+ |
| `ITM_WPN_DAG_421` | `dagger_ember` | 잿불 단검 | 단검 | legend | 228 | — | 372 | 20600 | 잿불협곡 전 마을 |

아이콘 경로 예약: `assets/items/{런타임 ID}.png`.

#### 7.4.4 방어구 24종

지역마다 갑옷·방패·투구·장화 4종. 모두 `category: armor`, `slot: armor`다. 한 캐릭터는 이 중 하나만 입는다. 상점에는 네 종류를 같이 두고, 역할에 맞는 조각을 고르게 한다.

| 조각 | 역할 |
|---|---|
| 갑옷 | 그 지역 최고 DEF |
| 방패 | 갑옷보다 낮은 DEF, 탱커용 중간값 |
| 투구 | 방패보다 낮은 DEF |
| 장화 | 가장 낮은 DEF, 보조 능력치(민첩) |

**엘프**

| Design ID | 런타임 ID | 이름 | 조각 | DEF | 요구 | 제안 가격 | 상점 키 | 출현 마을 |
|---|---|---|---|---:|---:|---:|---|---:|
| `ITM_ARM_BDY_301` | `armor_moonbark` | 달빛껍질 갑옷 | 갑옷 | 140 | 200 | 9600 | `elf_central` | 10 |
| `ITM_ARM_SHD_301` | `shield_dew` | 이슬 방패 | 방패 | 90 | 200 | 6400 | `elf_central` | 10 |
| `ITM_ARM_HLM_301` | `helm_silverleaf` | 은빛잎 투구 | 투구 | 70 | 212 | 5600 | `elf_central` | 11 |
| `ITM_ARM_BOT_301` | `boots_moonpath` | 달빛길 장화 | 장화 | 50 | 200 | 4800 | `elf_central` | 10 |
| `ITM_ARM_BDY_311` | `armor_silverplate` | 은빛고원 갑옷 | 갑옷 | 175 | 236 | 11400 | `elf_north` | 13 |
| `ITM_ARM_SHD_311` | `shield_crystal` | 수정 방패 | 방패 | 112 | 236 | 7600 | `elf_north` | 13 |
| `ITM_ARM_HLM_311` | `helm_mist` | 안개 투구 | 투구 | 88 | 248 | 6800 | `elf_north` | 14 |
| `ITM_ARM_BOT_311` | `boots_highland` | 고원 장화 | 장화 | 62 | 236 | 5800 | `elf_north` | 13 |
| `ITM_ARM_BDY_321` | `armor_amberguard` | 호박 수호 갑옷 | 갑옷 | 210 | 272 | 13400 | `elf_south` | 16 |
| `ITM_ARM_SHD_321` | `shield_vine` | 덩굴 방패 | 방패 | 136 | 272 | 9000 | `elf_south` | 16 |
| `ITM_ARM_HLM_321` | `helm_twilight` | 황혼 투구 | 투구 | 106 | 284 | 8000 | `elf_south` | 17 |
| `ITM_ARM_BOT_321` | `boots_elderroot` | 고목뿌리 장화 | 장화 | 74 | 272 | 7000 | `elf_south` | 16 |

**오크**

| Design ID | 런타임 ID | 이름 | 조각 | DEF | 요구 | 제안 가격 | 상점 키 | 출현 마을 |
|---|---|---|---|---:|---:|---:|---|---:|
| `ITM_ARM_BDY_401` | `armor_bloodhide` | 피혁 갑옷 | 갑옷 | 250 | 300 | 16800 | `orc_central` | 19 |
| `ITM_ARM_SHD_401` | `shield_bone` | 뼈 방패 | 방패 | 162 | 300 | 11200 | `orc_central` | 19 |
| `ITM_ARM_HLM_401` | `helm_rust` | 녹슨 철 투구 | 투구 | 126 | 312 | 10000 | `orc_central` | 20 |
| `ITM_ARM_BOT_401` | `boots_steppe` | 초원 장화 | 장화 | 88 | 300 | 8600 | `orc_central` | 19 |
| `ITM_ARM_BDY_411` | `armor_irontusk` | 철엄니 갑옷 | 갑옷 | 290 | 336 | 19600 | `orc_north` | 22 |
| `ITM_ARM_SHD_411` | `shield_chain` | 쇠사슬 방패 | 방패 | 188 | 336 | 13000 | `orc_north` | 22 |
| `ITM_ARM_HLM_411` | `helm_tusk` | 엄니 투구 | 투구 | 146 | 348 | 11600 | `orc_north` | 23 |
| `ITM_ARM_BOT_411` | `boots_irontusk` | 철엄니 장화 | 장화 | 102 | 336 | 10000 | `orc_north` | 22 |
| `ITM_ARM_BDY_421` | `armor_cinderplate` | 잿불 판금 | 갑옷 | 330 | 372 | 22800 | `orc_south` | 25 |
| `ITM_ARM_SHD_421` | `shield_magma` | 용암 방패 | 방패 | 214 | 372 | 15200 | `orc_south` | 25 |
| `ITM_ARM_HLM_421` | `helm_ember` | 잿불 투구 | 투구 | 166 | 384 | 13600 | `orc_south` | 26 |
| `ITM_ARM_BOT_421` | `boots_cinder` | 잿불 장화 | 장화 | 116 | 372 | 11800 | `orc_south` | 25 |

장화는 DEF와 함께 민첩 보너스를 준다. 제안값은 엘프 장화 AGI +4 / +5 / +6, 오크 장화 AGI +7 / +8 / +9다. 갑옷의 추가 체력 보너스는 전투 테스트 후 정한다.

#### 7.4.5 물약

인간 세계 물약(§7.1)은 그대로 둔다. 엘프·오크 지역 상점에는 그 지역 티어를 추가한다. 지역마다 체력 소/중, 마나 소/중, 단체 체력, 단체 마나, 힘의 영약 7종이다. 힘의 영약은 인간 세계와 같이 전투 중 아군 공격력을 올린다.

회복량은 지역 입장 레벨 기준이다. 단일 물약은 가장 급한 아군 1명, 단체 물약은 살아 있고 자원이 최대치 미만인 아군 전원에게 적용한다.

| 상점 키 | 입장 Lv | 체력 소 | 체력 중 | 마나 소 | 마나 중 | 단체 체력 | 단체 마나 | 영약 ATK | 중급 가격 | 단체 가격 | 영약 가격 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `elf_central` | 200 | 360 | 900 | 200 | 500 | 450 | 230 | +24 | 1600 | 3200 | 2400 |
| `elf_north` | 236 | 420 | 1050 | 230 | 580 | 520 | 260 | +28 | 1800 | 3600 | 2700 |
| `elf_south` | 272 | 480 | 1200 | 260 | 660 | 600 | 300 | +32 | 2000 | 4000 | 3000 |
| `orc_central` | 300 | 520 | 1320 | 290 | 720 | 660 | 330 | +36 | 2300 | 4600 | 3400 |
| `orc_north` | 336 | 600 | 1480 | 320 | 800 | 740 | 360 | +40 | 2600 | 5200 | 3800 |
| `orc_south` | 372 | 640 | 1620 | 350 | 880 | 810 | 400 | +44 | 2900 | 5800 | 4200 |

소형 가격은 같은 지역 중급의 약 40%로 둔다. 런타임 ID는 `potion_hp_s_{세계}_{지역}` 형식을 쓴다. 예: `potion_hp_m_elf_central`, `potion_mp_party_orc_south`, `elixir_str_elf_north`. Design ID는 지역 순서로 `ITM_CON_HPP_301`부터 이어 간다. 표시 이름에는 지역을 붙인다. 예: `달빛 체력 물약(중)`, `잿불 단체 마나 물약`.

아이콘은 액체 색으로 티어를 구분한다. 엘프는 은빛·초록, 오크는 붉은빛·잿빛. 인간 세계 물약 아이콘을 재사용하지 않는다.

#### 7.4.6 티어 요약

| 구간 | 무기 ATK | 중갑 DEF | 체력 물약(중) | 가격대(무기) |
|---|---|---:|---:|---|
| 인간 남부 (현재) | 42–54 | 28 (요구 12) | 80 | 5000–5800 |
| 엘프 중부 | 96–118 | 140 | 900 | 8200–9000 |
| 엘프 북부 | 120–142 | 175 | 1050 | 9800–10800 |
| 엘프 남부 | 144–168 | 210 | 1200 | 11600–12800 |
| 오크 중부 | 176–198 | 250 | 1320 | 15200–16400 |
| 오크 북부 | 200–222 | 290 | 1480 | 17600–19000 |
| 오크 남부 | 224–248 | 330 | 1620 | 20400–22000 |

엘프 세계 시작 장비는 인간 세계 마왕 검(ATK 62, 요구 100)보다 높게 둔다. 오크 세계 시작 장비는 엘프 남부 장비보다 높게 둔다.

#### 7.4.7 후속 구현 순서

1. `shop_region_for_village`가 엘프·오크 성을 위 여섯 키로 돌려주게 한다. 인간 북부·남부 키와 분리한다.
2. §7.4 항목을 `data/items.json`에 `DRAFT`가 아닌 판매 가능 상태로 등록한다. 가격은 이 표의 제안값을 시작값으로 쓴다.
3. 아이콘을 `assets/items/`에 추가한다.
4. 엘프·오크 각 지역 상점에서 해당 무기·방어구·물약만 열리고, 다른 세계 전용 장비는 열리지 않는지 확인한다.
5. 전투 테스트 후 ATK·DEF·회복량·가격을 조정한다.

### 7.5 파티 전투 소모품 (ACTIVE)

사냥터·던전·미션 전투에서 기존 물약 칸(`CombatItemSlots`)으로 사용한다. 절대무적·공격 증강·방어 증강·폭탄·소환 아이템은 공성 전장 아이템 칸과 공성 보스 전투에서도 사용한다. 공성 전장에서 절대무적·공격 증강·방어 증강은 군주가 있는 성문의 살아 있는 아군에게만 걸리고, 폭탄은 그 성문의 살아 있는 수비 병력에게만 피해를 준다. 다른 성문의 아군·적은 효과를 받지 않는다. 공성 보스 전투는 성문이 하나라서 파티 전체에 적용된다. 소환수는 군주가 있는 성문에 아군으로 나타나며, 성문 배치 인원(최대 10)에 포함되지 않는다. 특수 조우·시험 전투에서는 이 파티 소모품을 사용하지 않는다. 효과가 성립하지 않으면 수량을 소모하지 않는다. 수치는 시작 밸런스이며 확정값이 아니다.

사용 장소가 맞으면 물약과 같이 전투 중 즉시 발동한다. 파티 버프와 폭탄의 대상은 살아 있는 유닛이다. 소환수는 길드원 파티와 별개이며, 길드원이 모두 쓰러지면 소환수가 남아 있어도 패배한다. 방·층·미션 칸을 넘어갈 때 살아 있는 소환수는 유지되고, HP가 0인 소환수는 다시 살리지 않는다.

| 런타임 ID | 표시명 | 효과 | 지속 | 가격 | 아이콘 |
|---|---|---|---|---:|---|
| `party_invuln` | 절대무적 | 파티 전체 피해 무시, 공격·마법공격 2배 | 10초 | 1800 | `assets/items/party_invuln.png` |
| `party_atk_x2` | 공격 증강 | 파티 전체 공격·마법공격 2배 | 10초 | 1200 | `assets/items/party_atk_x2.png` |
| `party_def_x2` | 방어 증강 | 파티 전체 방어·마법방어 2배 | 10초 | 1200 | `assets/items/party_def_x2.png` |
| `bomb_low` | 폭탄(하) | 적 전체 피해 40 × 파티 레벨 배율 | 즉시 | 400 | `assets/items/bomb_low.png` |
| `bomb_mid` | 폭탄(중) | 적 전체 피해 90 × 파티 레벨 배율 | 즉시 | 900 | `assets/items/bomb_mid.png` |
| `bomb_high` | 폭탄(상) | 적 전체 피해 180 × 파티 레벨 배율 | 즉시 | 1800 | `assets/items/bomb_high.png` |
| `bot_mage` | 마력발사 AI봇 | 마법사처럼 원거리 마력 공격 | 출정 종료 또는 HP 0 | 1600 | `assets/items/bot_mage.png` |
| `bot_healer` | 힐러 AI봇 | 힐러처럼 이동하며 아군 치료 | 출정 종료 또는 HP 0 | 1600 | `assets/items/bot_healer.png` |
| `bot_archer` | 화살 AI봇 | 궁수처럼 화살 공격 | 출정 종료 또는 HP 0 | 1600 | `assets/items/bot_archer.png` |
| `summon_dragon` | 드래곤 소환 | 드래곤이 아군으로 전투 | 출정 종료 또는 HP 0 | 2800 | `assets/items/summon_dragon.png` |
| `summon_golem` | 골렘 소환 | 골렘이 아군으로 전투 | 출정 종료 또는 HP 0 | 2200 | `assets/items/summon_golem.png` |
| `summon_goblin` | 고블린 소환 | 고블린이 아군으로 전투 | 출정 종료 또는 HP 0 | 800 | `assets/items/summon_goblin.png` |
| `summon_demon_king` | 마왕 소환 | 마왕이 아군으로 전투 | 15초 또는 HP 0 | 3600 | `assets/items/summon_demon_king.png` |
| `summon_behemoth` | 괴수보스 소환 | 괴수 보스가 아군으로 전투 | 15초 또는 HP 0 | 3600 | `assets/items/summon_behemoth.png` |

파티 레벨 배율은 `1 + 0.12 × (평균 레벨 − 1)`이다. 소환 HP·공격·방어에도 같은 배율을 곱한다. 같은 아이템의 소환수는 동시에 하나만 유지한다.

소환 외형:

| 아이템 | 전투 스프라이트 |
|---|---|
| `bot_mage` | `assets/sprites/characters/motion_drafts/mage_nia/` |
| `bot_healer` | `assets/sprites/characters/motion_drafts/healer_mira/` |
| `bot_archer` | `assets/sprites/characters/motion_drafts/dps_soren/` |
| `summon_dragon` | `assets/sprites/monsters/summon_dragon/idle.png` 및 `walk/`, `attack/` 4프레임 (신규) |
| `summon_golem` | `assets/sprites/monsters/bosses/bone_golem/idle.png` 및 `walk/`, `attack/` 4프레임 |
| `summon_goblin` | `assets/sprites/monsters/goblin/frame_*.png` |
| `summon_demon_king` | `assets/sprites/monsters/bosses/demon_king/idle.png` 및 기존 `walk/`, `attack/` |
| `summon_behemoth` | `assets/sprites/monsters/bosses/behemoth/idle.png` |

AI봇 아이콘은 해당 캐릭터 시트를, 골렘·고블린·마왕·괴수 아이콘은 기존 몬스터 아트를 재사용한다. 절대무적·증강·폭탄·드래곤 아이콘과 드래곤 전투 스프라이트는 새로 그린다. 드래곤과 골렘은 대기 1장과 걷기 4장, 공격 4장을 쓰며, 이동 중에는 걷기 프레임이, 공격 중에는 공격 프레임이 재생된다. 드래곤·골렘·마왕 소환의 전투 표시 크기는 같은 몬스터 시트 기준 크기의 70%다. 절대무적·공격 증강·방어 증강의 지속 시간 동안 효과를 받은 유닛은 무지개빛으로 반짝인다. 폭탄(하·중·상)을 쓰면 적 쪽에 폭발이 여러 번 터지고 뻥 소리가 나며, 맞은 적은 폭발이 끝날 때까지 깜빡인다. 스킬과 일반 공격의 기합 소리는 전투 배경음보다 잘 들리도록 키운다.

---

## 8. 아이템 데이터 예시

아이템 데이터는 이미지 파일명에 의존하지 않고 `item_id`로 조회한다. 아래는 데이터 구조 예시이며, 수치는 실제 밸런스 확정값이 아니다.

```json
{
  "item_id": "ITM_WPN_SWD_001",
  "name": "녹슨 검",
  "category": "WPN",
  "type": "SWD",
  "rarity": "N",
  "description": "오래 사용해 녹이 슨 기본 한손검.",
  "equip_slot": "MAIN",
  "allowed_classes": [],
  "stat_modifiers": {"ATK": 5},
  "stack_limit": 1,
  "sellable": true,
  "tradable": true,
  "consumable": false,
  "icon_path": "Assets/Items/Icons/Weapons/Sword/ITM_WPN_SWD_001_ICON.png",
  "world_sprite_path": "Assets/Items/World/ITM_WPN_SWD_001_WORLD.png",
  "item_status": "DRAFT"
}
```

---

## 9. 제작·검수 상태 관리

| 상태 | 의미 |
|---|---|
| `DRAFT` | 아이템 정의 초안 |
| `DESIGN_PENDING` | 이미지 디자인 대기 |
| `ART_CREATED` | 이미지 파일 생성 |
| `ART_REVIEWED` | 이미지 검수 완료 |
| `READY` | 데이터와 이미지 경로 검증 완료 |
| `ACTIVE` | 게임에서 사용 가능 |
| `DEPRECATED` | 신규 사용 중지, 기존 데이터 호환용 유지 |

- 이미지가 실제 저장소에 존재하고 파일명이 ID 규칙과 일치해야 `ART_CREATED`로 변경한다.
- 이미지 크기·투명 배경·실루엣을 검수해야 `ART_REVIEWED`로 변경한다.
- 데이터 필드와 이미지 경로가 모두 검증된 뒤 `READY`로 변경한다.
- `ACTIVE`는 게임 콘텐츠에서 실제 사용하기로 승인된 아이템에만 부여한다.

---

## 10. 개발 및 검색 규칙

1. 게임 데이터의 기본 키는 `item_id`다.
2. UI는 `item_id`를 통해 `icon_path`를 조회한다.
3. 인벤토리·상점·장비창·드롭 보상은 동일한 아이템 레지스트리를 참조한다.
4. 아이템 이름을 파일 검색 키로 사용하지 않는다.
5. 이미지가 교체되어도 `item_id`는 유지한다.
6. 이미지가 없는 경우 임시 아이콘을 사용할 수 있지만, 해당 아이템의 ID와 레지스트리 행은 유지한다.
7. 문서 경로와 실제 파일 경로가 다르면 레지스트리를 먼저 수정한 후 구현 데이터에 반영한다.

### 구현 전 체크리스트

- [ ] 아이템 ID 중복 없음
- [ ] 대분류·유형 코드가 규칙과 일치
- [ ] 장비 아이템의 슬롯 정의
- [ ] 아이콘 파일 존재 여부 확인
- [ ] 아이콘 경로가 프로젝트 루트 기준으로 유효
- [ ] 등급 테두리와 강화 수치는 UI에서 별도 렌더링
- [ ] 특수석 소켓·함입 효과는 UI에서 별도 렌더링 (§13)
- [ ] 미등록 `crystal_*` / `special_*` 재료의 `items.json` 등록 여부 확인
- [ ] 미확정 능력치·가격·드롭률을 확정값으로 오인하지 않도록 상태 표시

---

## 11. 미확정 사항

다음 내용은 이번 문서에서 최종값으로 확정하지 않는다.

- 아이템별 공격력·방어력·회복량 등 구체적인 밸런스 수치 (초기 제안값은 §7·§12. 엘프·오크 초안은 §7.4)
- 아이템 가격, 판매가, 상점 판매 목록
- 엘프·오크 장비·물약의 아이콘 아트와 `items.json` 등록 (§7.4, 문서만 반영)
- 인간 세계 북부·남부 방어구·물약의 레벨 티어
- 엘프·오크 장신구
- 몬스터별 드롭 테이블과 드롭 확률
- 직업별 장착 제한의 세부 규칙
- 강화·특수석의 **최종** 발동률·계수 (초안은 §13, 전투 테스트 후 조정)
- 강화 +7 재료를 화염 결정에서 분리할지 여부 (§13.1.1)
- 장신구 함입 여부 및 패시브 목록
- 특수석 아이콘 최종 아트
- 제작 레시피와 재료 소모량
- 아이템 아이콘의 최종 픽셀 크기와 스프라이트 규격

강화 단계(+0~+10)·실패 규칙(`keep`)·단계별 재료 초안, 특수석 함입 구조와 효과표 초안은 **§13**에 둔다. 위 미확정 항목은 후속 밸런스·제작 문서 또는 §13 개정에서 확정한다.


## 12. 초기 아이템 능력치 적용 규칙

1. 장비의 능력치는 캐릭터의 기본 능력치 및 레벨 성장 결과에 더한다.
2. `ATK`와 `MATK`는 각각 물리·마법 공격력에 더하고, `DEF`와 `MDEF`는 각각 물리·마법 방어력에 더한다.
3. `HP`와 `MP` 장비 보너스는 최대치에 더한다. 현재 HP/MP 처리 방식은 장착·해제 시 프로젝트의 캐릭터 스탯 갱신 규칙을 따른다.
4. 치명타 확률 보너스는 퍼센트포인트(%p)로 합산하며, 캐릭터 시스템에 정의된 상한이 있으면 그 상한을 적용한다.
5. 물약은 사용 시 회복량만큼 회복하되 최대 HP/MP를 넘지 않는다. 사용 후 인벤토리 수량을 1 감소시킨다.
5-1. 단일 HP/MP 물약은 해당 자원이 부족한 아군 1명(가장 급한 대상)에게만 적용한다.
5-2. 단체 HP/MP 물약(`heal_party`)은 살아 있고 자원이 최대치 미만인 아군 전원에게 동일 회복량을 적용한다. 대상이 없으면 사용 실패·미소모.
6. 마력 수정은 장착 스탯을 직접 올리지 않는다. **특수석 함입** 시 무기(타격 시 MP 회복) / 방어구(피격 시 MP 회복) 효과를 부여하는 재료다. 상세는 §13.2.
7. 골드 주머니의 50 골드는 초기 테스트 제안값이다. 재화 경제 밸런스가 정해지면 조정한다.
8. 표의 모든 수치는 `DRAFT` 상태의 제안값이다. 실제 게임에 반영하기 전 전투 테스트와 사용자 승인을 거쳐 조정한다.
9. 장비의 `+N` 강화 배율과 특수석 소켓 효과는 §13 규칙을 따른다. 강화는 수치 성장, 함입은 전투 트리거 효과로 역할을 분리한다.

### 12.1 밸런스 제안값 검증 포인트

- 검·활·지팡이의 공격 보너스가 레벨 1 직업 기본 공격력에 비해 지나치게 크지 않은지 확인한다.
- 방패·갑옷·투구의 방어 보너스가 탱커의 기본 DEF를 과도하게 증폭하지 않는지 확인한다.
- HP/MP 물약 회복량은 레벨 1 기준 길드원 자원량과 비교해 초반 회복 아이템으로 기능하는지 확인한다.
- 엘프·오크 물약은 그 지역 입장 레벨의 C등급 DPS HP, 마법사 MP와 비교해 중급이 최대치의 대략 35–40%를 회복하는지 확인한다(§7.4.5).
- 엘프·오크 물리 무기가 같은 레벨 C등급 DPS 기본 ATK의 대략 25–30%인지, 중갑이 같은 레벨 C등급 탱커 기본 DEF의 대략 37–48%인지 확인한다(§7.4.2).
- 단체 물약의 1인당 회복량이 단일(중) 물약보다 낮고, 파티 합산 가치가 가격(희귀)에 비해 과하지 않은지 확인한다.
- 동일 슬롯 장비는 한 개만 장착되도록 하고, 방패는 `OFF`, 무기·활·지팡이는 `MAIN` 슬롯을 사용한다.
- 강화(+N)와 특수석 함입을 함께 장착했을 때 피흡·감속·마나 회복이 초반 전투를 붕괴시키지 않는지 §13.2.5 가드레일로 검증한다.

---

## 13. 장비 강화 및 특수석 함입

**상태:** DRAFT (구현·전투 테스트 전 제안)  
**관련 런타임:** `data/balance.json` → `enhance`, 대장간 `BlacksmithPanel`, 인벤 `{id, qty, enhance}`

장비 성장은 **강화(+N)** 와 **특수석 함입(Socket)** 두 축으로 분리한다.  
강화는 수치 성장을, 특수석 함입은 전투 트리거 효과를 담당한다.

```
장비 = 기본 스탯
     × 강화 배율(+0~+10)
     + 소켓[0..N]의 특수 효과
```

대장간 UI는 **「강화」** / **「특수석 함입」** 탭으로 나눈다.

### 13.1 강화 (+0 ~ +10)

| 항목 | 값 (현행·초안) |
|---|---|
| 최대 단계 | +10 |
| 스탯 보너스 | 단계당 기본 스탯 × `0.08` (`stat_bonus_per_level`) |
| 대상 | `slot`이 `weapon` 또는 `armor`인 장비 |
| 실패 규칙 | `keep` (단계 유지, 재료·골드만 소모) |
| 성공률 | 100, 95, 90, 85, 75, 65, 55, 45, 35, 25 (%) |
| 골드 | 100 → 4500 (단계별 `gold_costs`) |

#### 13.1.1 단계별 강화 재료 (소모재)

강화 재료는 **함입하지 않고 소모**한다. 현행 `data/balance.json` 기준이다.

| +단계 (현재→다음) | 주재료 | 대체 |
|---|---|---|
| +0→+1 ~ +4→+5 | `enhance_stone` (강화석) 1~3 | — |
| +5→+6 ~ +6→+7 | `ore_iron` (철광석) | `enhance_stone` |
| +7→+8 | `crystal_fire` (화염 결정) ※강화 소모 경로 | `enhance_stone` |
| +8→+9 ~ +9→+10 | `ore_mithril` (미스릴 광석) | `enhance_stone` |

> 구현 시: 화염 결정을 **강화 소모**와 **특수석 함입** 양쪽에 쓰면 경제가 꼬이므로,  
> 강화 +7 재료를 `ore_iron` / `ore_silver` 등으로 옮기고 `crystal_*`는 함입 전용으로 고정하는 방안을 우선 검토한다. (§11 미확정)

#### 13.1.2 강화·특수 재료 카탈로그

**`data/items.json`에 등록됨**

| 런타임 ID | 이름 | 역할 |
|---|---|---|
| `enhance_stone` | 강화석 | 강화 필수 소모 (`ITM_ENH_STN_*`) |
| `ore_iron` | 철광석 | 중급 강화 소모 |
| `ore_mithril` | 미스릴 광석 | 고급 강화 소모 / 슬롯 개방 재료 후보 |
| `crystal_fire` | 화염 결정 | 특수석 후보 (현행은 +7 강화에도 사용) |
| `leather_scrap` | 가죽 조각 | 수선·방어구 제작 (강화·함입 X) |

**드롭 참조만 있고 카탈로그 미등록 → 함입/재료 등록 대상**

| 런타임 ID | 추정명 | 역할 제안 |
|---|---|---|
| `crystal_ice` | 빙결 결정 | 특수석 |
| `crystal_shadow` | 암흑 결정 | 특수석 |
| `crystal_light` | 성광 결정 | 특수석 |
| `crystal_nature` | 자연 결정 | 특수석 |
| `ITM_MAT_CRY_001` / `magic_crystal` | 마력 수정 | 특수석 (마나계) |
| `ore_copper` / `ore_silver` / `ore_gold` | 구리·은·금 광석 | 강화·제작 소모 |
| `hide_*` / `cloth_*` | 가죽·천 | 제작·수선 |
| `part_core` / `part_gear` / `part_nail` | 부품 | 슬롯 확장·기계형 특수 |
| `powder_grind` | 연마 가루 | 재함입 시 회수율 / 성공 보조 |
| `special_memory_shard` | 기억 파편 | 희귀 특수석 |
| `special_blessing` | 축복 | 보호 촉매 (`ITM_ENH_PRT_*`) |
| `special_seal_royal` 등 | 인장·열쇠·지도 | 퀘스트/컨텐츠 (함입 X) |

아이콘은 `fire_crystal`, `magic_crystal`, `enhance_stone`, 광석류가 존재한다. 빙·암·성·자연 결정 아이콘은 후속 제작한다.

### 13.2 특수석 함입 (Socket)

강화와 독립된 성장축이다. 소켓에 결정을 넣으면 **on_hit(타격시)** / **on_struck(피격시)** 효과를 부여한다.  
현 코드에는 소켓/인챈트 필드가 없으며, 본 절은 설계 초안이다.

#### 13.2.1 슬롯 수

| 장비 희귀도 | 기본 슬롯 | 비고 |
|---|---|---|
| common | 0 | `ore_mithril`×1로 1슬롯 개방 가능 |
| uncommon | 1 | |
| rare | 1 | 강화 +7 이상이면 2슬롯 |
| epic 이상 | 2 | |

- 함입 시 특수석 **1개 소모**. 교체 시 기존 석은 **파괴**(기본).
- `powder_grind`: 교체 시 이전 석 **50% 확률 회수** (선택 규칙).
- `special_blessing`: 강화 실패 보호 또는 함입 슬롯 보호 촉매.

#### 13.2.2 장비 인스턴스 데이터

스택형 `{id, qty, enhance}`만으로는 소켓을 표현하기 어렵다. 함입된 장비는 인스턴스로 저장한다.

```json
{
  "uid": "eq_8f3a…",
  "id": "sword_steel",
  "enhance": 5,
  "sockets": ["crystal_ice", "crystal_shadow"]
}
```

특수석 정의는 `data/design/socket_gems.json`(가칭)에 둔다.

```json
{
  "id": "crystal_shadow",
  "name": "암흑 결정",
  "rarity": "rare",
  "allowed_slots": ["weapon", "armor"],
  "weapon_effect": { "trigger": "on_hit", "type": "lifesteal", "value": 0.10 },
  "armor_effect": { "trigger": "on_struck", "type": "thorns", "value": 0.08 }
}
```

동일 석이라도 무기/방어구에 따라 트리거만 다르게 적용한다.

#### 13.2.3 무기 함입 효과 (타격시) — DRAFT 수치

| 특수석 | 효과 ID | 효과 | 발동 |
|---|---|---|---|
| `crystal_fire` | `on_hit_burn` | 3초간 초당 피해 = 타격 데미지 **8%** | 100% |
| `crystal_ice` | `on_hit_aspd_slow` | 대상 공격속도 **−10%**, 3초 | 100% |
| `crystal_shadow` | `on_hit_lifesteal` | 입힌 데미지 **10% HP 흡수** | 100% |
| 마력 수정 | `on_hit_mp_restore` | 입힌 데미지 **8% MP 회복** (또는 고정 +3 MP) | 100% |
| `crystal_light` | `on_hit_bonus_vs_undead` | 비생/암흑 적 데미지 **+12%** | 상시 |
| `crystal_nature` | `on_hit_poison` | 4초 독, 초당 **5%** + 받는 회복 −20% | 30% |
| `special_memory_shard` | `on_hit_echo` | **15%** 확률로 동일 타격 추가 1회 | 15% |
| `part_core` | `on_hit_armor_break` | 대상 DEF **−8%**, 4초 | 25% |

#### 13.2.4 방어구 함입 효과 (피격시) — DRAFT 수치

| 특수석 | 효과 ID | 효과 | 발동 |
|---|---|---|---|
| `crystal_ice` | `on_struck_aspd_slow` | 공격자 공격속도 **−10%**, 2.5초 | 100% |
| `crystal_shadow` | `on_struck_thorns` | 받은 데미지 **8%** 반사 | 100% |
| `crystal_light` | `on_struck_barrier` | **12%** 확률로 이번 타격 피해 **−30%** | 12% |
| 마력 수정 | `on_struck_mp_gain` | 피격 시 MP **+2** (쿨 1초) | 제한 |
| `crystal_nature` | `on_struck_regen` | 피격 후 4초간 초당 MaxHP **1%** (재발동 6초) | 쿨다운 |
| `crystal_fire` | `on_struck_burn_reflect` | 공격자 2초 화상 (초당 받은 피해 **6%**) | 100% |
| `special_memory_shard` | `on_struck_revenge` | HP 40% 이하 피격 시 주변 ATK −10% 3초, 쿨 12초 | 조건부 |

장신구 함입은 후순위(슬롯 0~1, 상시 패시브).

#### 13.2.5 밸런스 가드레일

1. 피흡·마나흡은 초기 **평타만** 적용 (스킬 피해 제외 권장).
2. 공속 감소는 보스에게 **효과 50%** 등 저항을 둔다.
3. 동일 계열 석 2개 중첩 시 합연산 대신 **감쇠**(예: 10%+10% → 16%).
4. `special_memory_shard`는 보스 전용·장비당 1개.
5. 전투력(CP) 미리보기에 특수석 가중치를 포함한다.
6. 전투 훅은 기존 스킬 필드(`lifesteal`, `slow_mult` / `aspd`, `damage_taken_mult`)를 재사용한다.

#### 13.2.6 대장간 UX

1. 장비 선택 → `+N` 및 소켓 상태 표시
2. 특수석 함입 탭에서 보유 결정 선택 → 슬롯 지정
3. 효과 한 줄 미리보기 (예: `타격 시 피흡 10%`)
4. 소액 골드 + 결정 1개 소모 → 함입
5. 장비 카드/툴팁에 `◆빙결 ◆암흑` + `+5` 병기

#### 13.2.7 구현 순서 (코딩은 별도 작업)

1. 미등록 `crystal_*` / `special_*` 등을 `items.json`에 등록 + 아이콘
2. `socket_gems.json` 효과 테이블
3. 장비 인스턴스·`sockets` 필드 및 세이브 호환
4. 대장간 함입 UI
5. 전투 `on_hit` / `on_struck` 훅 연결
6. validate 및 CP·밸런스 튜닝

### 13.3 본 챕터에서 최종 확정하지 않는 항목

- 최종 발동률·계수 (전투 테스트 후 조정)
- 강화 +7 재료를 화염 결정에서 분리할지 여부
- 장신구 함입 여부 및 패시브 목록
- 특수석 아이콘 최종 아트
- 함입 골드 비용의 확정값
