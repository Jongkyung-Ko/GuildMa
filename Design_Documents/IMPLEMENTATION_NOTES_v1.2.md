# Design v1.2 구현 메모

구현 기준 문서:

- `GuildMaster_Member_Monster_Stats_v1.2.md`
- `GuildMaster_Item_Design_v1.2.md`
- `GuildMaster_Mission_Quest_v1.0.md`
- `GuildMaster_Leveling_Balance_v1.0.md`
- `GuildMaster_Inn_Scouts_v1.0.md`

## 반영한 내용

- 직업별 레벨 1 기본 능력치·성장량·S/A/B/C/D 등급 배율
- 군주 초기 능력치와 STR/INT/VIT/AGI/WIS 포인트 파생
- 일반 몬스터 유형 계수 + 레벨/등급 보정, 마을 1~9 몬스터 풀
- 보스 9종 고정 능력치·스킬 ID(`SK_BOS_Vxx_nn`)·페이즈 경계 70%/40% 및 3페이즈 ATK+20%/CD-15%
- 공식 아이템 16종 레지스트리(`ITM_*`), `stat_modifiers`, 아이콘 경로, 등급 코드 N/U/R/E/L/M
- 기존 상점/대장간 UI·레거시 유료 아이템·강화 재료는 유지
- 세계 지도 마을↔사냥터/던전 연결은 **중부 → 북부 → 남부** 난이도 순 (`data/world/village_boss_links.json`). 설계 마을 1~9 능력치 표는 유지하고, 지리 배선만 재연결한다.
- 세계 지도 연출 (`shaders/world_map_life.gdshader`, 움직임 지도는 `tools/world_map/build_life_maps.py`로 생성, 원화는 모두 1280×720)
  - 인간: 북부 눈, 중부 호수 반짝임·안개·강과 폭포, 남부 화산 연기·용암
  - 엘프: 북부 눈과 호수, 중부 강과 폭포·호수·안개 샘·빛나는 나무와 반딧불·벚꽃잎, 남부 호박빛 반딧불
  - 오크: 북부 먹구름·재·진영 연기, 중부 연무와 불씨, 남부 화산 연기·용암·불티
- 세계 지도 상단 바와 오른쪽 메뉴: 얇은 파란 테두리. 주요 동작(입장·공성전·길드전·던전) 버튼은 더 밝은 파란색
- 미션 의뢰(7칸 일직선): 마을 독립 밸런스, 퀘스트 1→4 레벨 상승, 지역 내 마을별 퇴치 몬스터 분리 (`data/quests.json` v3, `GuildMaster_Mission_Quest_v1.0.md`)
- 레벨·경험치: 다음 레벨 요구량 `100 + 20×(L−1)`, 상한 1000, 마을별 처치·보스·완료 경험치, 출정 파티 지급, 따라잡기 (`data/design/leveling.json`, `GuildMaster_Leveling_Balance_v1.0.md`)
- 사냥 교전 시간: 일반 방 약 23초, 정예 방 약 35–45초, 보스는 일반 방의 약 3배. 이후 사냥터 동시 출현 5–7, 정예 방 정예 2마리, 보스 HP는 설계표 고정값 (`data/combat/hunts.json`, `data/design/monster_stats.json`, `GuildMaster_Member_Monster_Stats_v1.2.md` §8.1)
- 여관 스카우트: 마을별 방문 명단, 목록 세로 스크롤, `req_reputation`은 마을 상한. 실효 영입 명성은 같은 마을 CP에 따라 내려간다 (`data/adventurers.json`, `GuildMaster_Inn_Scouts_v1.0.md`)
- 마을 던전 지하 7층 확장: 인간·엘프·오크 27개 마을 던전(`data/combat/dungeons.json`)을 지하 3층에서 지하 7층으로 확장. 기존 1~3층 데이터는 유지(3층은 중층 보스)하고 4~7층 심층 몬스터·호위 및 최종 보스(`level_offset`, `boss_level_bonus`)를 추가. `shadow_crypt`(11층)와 `den_south_volcano`(7층)는 유지

## 사냥터 출구(성문) 화면 (2026-12-31 결정)

- 왼쪽 사냥터, 오른쪽 던전의 카드 두 장으로 보여준다. 모양과 배치는 의뢰 게시판 카드를 따르고, 배경은 관련 그림을 흐리게 쓴다.
- 카드에는 소개 문구, 보스 이름과 레벨, 획득 아이템, 클리어 경험치(1인당)를 표시한다. 값은 모두 기존 데이터에서 읽는다(`hunts.json`, `dungeons.json`, `bosses.json`, `leveling.json`).
- 던전 보스 레벨은 `boss_level` + 클리어 보너스 + 해당 층 `boss_level_bonus`다. 사냥터 보스 레벨은 같은 `boss_level` + 그 사냥터 클리어 보너스다.
- 사냥터·보스 드롭 16종(늑대·멧돼지 가죽, 참나무 목재, 천, 구리·은·금 광석, 부품, 힘줄, 낡은 지도, 길드 증표, 던전 열쇠, 왕실 인장)은 현재 판매만 가능한 재료다. 상점에서 살 수 없다(`shop: false`). 향후 용도 후보는 `GuildMaster_Item_Design_v1.2.md` §13.1.2에 있고, 미확정·미구현이다. 가격은 기존 같은 등급 재료의 최저가에 맞춘 임시값이다: 일반 60 G, 고급 180 G, 희귀 400 G(판매가는 40%).

## 전투맵 이동 범위 (2026-12-31 결정)

- 사냥터와 의뢰 전투에서 아군, 몬스터, 보스는 나무, 바위, 통나무, 상자, 기둥이 있는 곳에 들어갈 수 없다. 등장, 이동, 밀려남, 돌진, 후퇴 모두 같다.
- 갈 수 있는 땅은 배경 그림마다 `scripts/combat/combat_field_bounds.gd`의 `GROUND_ROWS`에 적는다. 배경 그림을 바꾸거나 추가하면 이 값도 고치고 `validate_field_obstacles.gd`로 확인한다.
- 던전 배경은 기존 사각형 범위를 그대로 쓴다. 바닥의 작은 돌과 풀은 지나갈 수 있다.

## 길드홈 메인 홀 (2026-12-31 결정)

- 길드홈에는 모든 길드원이 사냥터와 같은 이미지·크기로 모인다. 군주와 군주파티는 단상 위, 나머지는 파티별로 아래 바닥에 선다.
- 말풍선은 동시에 최대 4개, 바탕 불투명도 60%. 같은 파티끼리 묻고 답하며, 진행 중인 업무(사냥·던전·의뢰·훈련·채굴)에 맞는 대사를 쓴다. 대사는 `data/ui/guild_hall_talk.json`.
- 이름은 평소에 숨기고, 마우스를 올리면 작은 요약 창이 서서히 나타난다. 막대 없이 글자만, 게임 언어와 관계없이 영어로 표시한다(이름·직업·레벨·CP·HP·MP·ATK·DEF·MATK·MDEF).
- 군주파티는 숨 쉬듯 움직인다: 한 번에 3초, 위아래 3픽셀, 발은 고정, 서로 다른 박자. 나머지 길드원 적용 여부는 미정(`BREATH_EVERYONE`).
- 구현: `scripts/ui/guild_main_hall.gd`, 검사: `scripts/core/validate_guild_main_hall.gd`

## 마석 광산 복귀 (2027-01-01 결정)

- 성 광산의 마석이 다 떨어지면 그 광산의 파티는 모두 자동으로 복귀하고, 바로 다른 업무를 맡을 수 있다.
- 이미 고갈된 광산에 남아 있던 파티는 다음 정각(게임 시간)에 복귀한다.
- 구현: `game_state.gd`의 `_recall_from_empty_mine()`, 검사: `scripts/core/validate_castle_mine.gd`

## 파티 업무 화면 (2026-12-31 결정)

- 파티마다 카드 한 장, 2열. 파티장(1번 파티원) 얼굴, 파티 CP, 인원, 평균 레벨, 조합 보너스, 나머지 파티원 얼굴, 상태(직접 출정·진행 중·완료·대기)를 보여 준다.
- 진행 중이면 업무·대상·진행 막대·남은 시간을 표시한다. 업무를 고르면 할당 전에 걸리는 시간과 비용이 나온다.
- 업무·대상 선택, 할당, 중단, 무한 반복, 결과 보기, 균등 배분, 닫기는 그대로 둔다. 균등 배분은 파란색으로 강조한다.
- 구현: `scripts/ui/party_duty_panel.gd`, 검사: `scripts/core/validate_party_duty_cards.gd`

## 설계서상 미확정이라 임의 추가하지 않은 항목

- 아이템 가격·드롭률·상점 판매 목록 확정값
- 직업별 장착 제한 세부 규칙 (`allowed_classes`는 `null`/미정)
- 강화·특수석 함입의 **최종** 수치·발동률 (초안은 `GuildMaster_Item_Design_v1.2.md` §13; 현행 대장간 +0~+10/`keep`는 유지)
- 제작 레시피
- 길드원 직업 핵심 스킬 3종은 `data/skills/core_skills.json`과 전투 시전에 연결됨. 물리 피해는 DEF, 마법 피해는 MDEF로 같은 완화 공식을 탄다. 전투가 끝나면 최대 MP의 15%가 회복되고 남은 MP는 다음 전투로 이어진다
- 보스 특수기술의 완전 신규 패턴(소환체·분신·장판 등) — 현 전투 스킬 kind 범위에서 계수/쿨다운/예고만 연결

가격이 정해지면 공식 16종에 `price`를 넣고 `item_status`를 승격하면 상점에 노출됩니다.
