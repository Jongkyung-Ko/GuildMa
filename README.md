# GuildMaster

판타지 길드 운영 RPG — **1단계: 마을 허브 · 시설 UI**

플레이어는 길드마스터가 되어 마을에서 시설을 이용하고, 모험가를 영입하며, 사냥터에서 자동전투를 진행합니다.

전투는 직업별 공격 애니메이션(준비→타격→복귀)과 타격 프레임 동기화 데미지를 사용합니다.  
스프라이트는 투명 PNG + NEAREST 필터이며, GitHub Pages 웹 빌드로 배포됩니다.

## 실행 방법

1. [Godot 4.3+](https://godotengine.org/download) 설치
2. Godot에서 이 폴더(`project.godot`)를 프로젝트로 열기
3. F5(실행) 또는 재생 버튼

권장 해상도: **1280×720**, 텍스처 필터 **Nearest** (프로젝트에 설정됨)

에이전트/시각 QA 루프: [`AGENTS.md`](AGENTS.md), [`docs/autonomous-visual-review.md`](docs/autonomous-visual-review.md). 자동 테스트만으로 시각 PASS를 주장하지 않습니다.

## 플레이 흐름

1. **시작 화면** → 새 게임 / 이어하기(저장 슬롯 10개) / 설정 / 종료
2. **마을**에서 건물 클릭 → 시설 화면
3. 시설에서 영입·구매·파티 훈련·회복·의뢰 수락 등. 훈련장은 한 번에 한 파티만 쓰며, 골드를 내고 일정 시간 훈련하면 마을별 상한 레벨까지 경험치를 얻는다(규칙은 [`Design_Documents/GuildMaster_Leveling_Balance_v1.0.md`](Design_Documents/GuildMaster_Leveling_Balance_v1.0.md) §9). 여관 명단은 스크롤되며, 영입 명성은 후보 CP에 따라 마을 상한보다 낮아질 수 있다. 규칙은 [`Design_Documents/GuildMaster_Inn_Scouts_v1.0.md`](Design_Documents/GuildMaster_Inn_Scouts_v1.0.md)
4. **마을로 돌아가기**로 허브 복귀
5. **성문** → **그림자 지하묘** 입장 → 층 허브(미니맵) → 전투 → 클리어 후 다음 층
6. 사냥터 N/S/E/W 탐사는 후속 Phase (성문의 시험 출정은 유지)

## 폴더 구조

```
01_Documents/     기획 원본 (GDD, 안내)
02_Assets/        참고 아트 원본 (수정하지 않음)
assets/           런타임 에셋 + art_reference 복사본
scenes/           타이틀 / 마을 / 시설
scripts/          게임 상태 · UI · 라우팅
data/             밸런스·아이템·모험가·의뢰 (JSON)
```

## 초기 데이터

- 군주 1 + 탱커/딜러/힐러/마법사 각 1
- 시작 골드·명성 등은 `data/balance.json`에서 조정

## 자료 출처

기획·콘셉트 이미지: GitHub `Jongkyung-Ko/GuildMa` 자료 패키지.  
원본 참고 이미지는 `02_Assets/` 및 `assets/art_reference/`에 보존되어 있으며, 게임 배경으로 통째로 사용하지 않습니다.
