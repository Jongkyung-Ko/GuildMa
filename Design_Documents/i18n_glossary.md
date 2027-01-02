# 게임 용어표 (한국어 · English · 中文简体)

- 전체 번역표: `data/i18n/strings.csv`(화면 글자), `data/i18n/data.csv`(데이터 이름·설명·대사). 이 문서는 주요 용어만 모은 것이다.
- **고정 표기**는 홈페이지와 같아야 한다. 바꾸려면 홈페이지도 함께 바꾼다.
- 그림에 박힌 글자는 언어 설정과 상관없이 영어다.

## 번역 추가·수정

1. CSV를 고친다. `%s`, `%d`는 세 언어에서 순서와 종류가 같아야 하고, 줄바꿈은 `\n`으로 쓴다.
2. `python3 tools/check_i18n.py`로 빠진 번역과 코드에 남은 한글을 찾는다.
3. 중국어에 새 글자를 썼으면 `tools/build_i18n_font.py`로 글꼴 서브셋을 다시 만든다.

코드에서는 `tr("KEY")`, static 함수에서는 `I18n.t("KEY")`를 쓴다. 이름이 들어가는 문장은 `tr("KEY") % I18n.a([이름, 수])`로 이름까지 번역한다. 저장 파일에는 한국어 원문을 저장하고 표시할 때 번역한다.

## 고정 표기 — 기본

| 한국어 | English | 中文 |
|---|---|---|
| 길드마스터 | Guild Master | 公会大师 |
| 길드 | Guild | 公会 |
| 파티 | Party | 队伍 |
| 골드 | Gold | 金币 |
| 마석 | Mana Stone | 魔石 |
| 마석가공소 | Mana Stone Workshop | 魔石加工坊 |
| 마왕 | Demon King | 魔王 |
| 마왕의 검 | Sword of the Demon King | 魔王之剑 |
| 천상의 검 | Celestial Sword | 天界之剑 |
| 등급상승물약 | Rank-Up Potion | 升阶药水 |

## 고정 표기 — 세계·성 ("○○ 성"은 Castle / 城)

| 한국어 | English | 中文 |
|---|---|---|
| 인간의 세계 | Human World | 人类世界 |
| 엘프의 세계 | Elven World | 精灵世界 |
| 오크의 세계 | Orc World | 兽人世界 |
| 엘드리아 | Eldria | 艾尔德里亚 |
| 아이스크라운 | Icecrown | 冰冠 |
| 어비스칼 | Abyssal | 艾比斯卡尔 |
| 루나실 | Lunasil | 露娜希尔 |
| 아르카디아 | Arcadia | 阿卡迪亚 |
| 실피드 | Sylphid | 希尔芙德 |
| 그롬가르 | Gromgar | 格罗姆加尔 |
| 카르가쉬 | Kargash | 卡尔加什 |
| 모르둠 | Mordum | 莫尔多姆 |

## 고정 표기 — 점령 길드

| 한국어 | English | 中文 |
|---|---|---|
| 아이언월 | Ironwall | 铁壁 |
| 프로스트월 | Frostwall | 霜壁 |
| 어비스가드 | Abyss Guard | 深渊守卫 |
| 달빛맹약 | Moonlight Covenant | 月光盟约 |
| 은빛성약 | Silver Oath | 白银誓约 |
| 고대수호 | Ancient Wardens | 远古守卫 |
| 붉은깃발 | Red Banner | 赤旗 |
| 철엄니 | Ironfang | 铁牙 |
| 잿불군단 | Ember Legion | 余烬军团 |

## 고정 표기 — 군주

| 한국어 | English | 中文 |
|---|---|---|
| 카론 | Caron | 卡隆 |
| 에이라 | Aira | 艾拉 |
| 네르갈 | Nergal | 内尔加尔 |
| 루미엘 | Lumiel | 露米尔 |
| 아르웬 | Arwen | 阿尔文 |
| 실바나 | Sylvana | 希尔瓦娜 |
| 그롬 | Grom | 格罗姆 |
| 카르갈 | Kargal | 卡尔加尔 |
| 굴단 | Guldan | 古尔丹 |

## 고정 표기 — 그림 속 길드원

공성 그림(`siege_ui_layout_ref.png`, `right_battle_ref.png`)에만 나오는 이름이다. 그림에는 영어로 넣는다.

| 한국어 | English | 中文 |
|---|---|---|
| 카일 | Kyle | 凯尔 |
| 앨린 | Aylin | 艾琳 |
| 로난 | Ronan | 罗南 |
| 케이 | Kay | 凯伊 |

## 고정 표기 — 보스

| 한국어 | English | 中文 |
|---|---|---|
| 펜리르 | Fenrir | 芬里尔 |
| 말카브 | Malcav | 马尔卡夫 |
| 말라키 | Malachi | 马拉奇 |
| 고르곤 | Gorgon | 戈耳工 |
| 릴리스 | Lilith | 莉莉丝 |
| 본 골렘 | Bone Golem | 白骨魔像 |

## 마을

| 한국어 | English | 中文 |
|---|---|---|
| 프로스트하임 | Frostheim | 霜之乡 |
| 스톤가드 | Stoneguard | 石卫镇 |
| 그레이브홀 | Gravehall | 墓堂镇 |
| 엘더우드 | Elderwood | 古木镇 |
| 문섀도우 | Moonshadow | 月影镇 |
| 미스트폴 | Mistfall | 雾落镇 |
| 데몬폴 | Demonfall | 魔陨镇 |
| 데드크라운 | Deadcrown | 亡冠镇 |
| 어비스게이트 | Abyssgate | 渊门镇 |
| 실바렌 | Silvaren | 希尔瓦伦 |
| 이슬가 | Dewmere | 露畔 |
| 반딧불골 | Firefly Hollow | 萤火谷 |
| 서리잎 | Frostleaf | 霜叶 |
| 별무리 | Starmoss | 星群 |
| 안개샘 | Mistwell | 雾泉 |
| 이끼문 | Mossgate | 苔门 |
| 덩굴다리 | Vinebridge | 藤桥 |
| 황혼잎 | Duskleaf | 暮叶 |
| 피의깃발 | Bloodbanner | 血旗 |
| 뼈문 | Bonegate | 骨门 |
| 북소리골 | Drumhollow | 鼓声谷 |
| 잿가루 | Ashdust | 灰烬村 |
| 쇠사슬 | Chaincamp | 铁链 |
| 늑대이빨 | Wolffang | 狼牙 |
| 용암목 | Lavawood | 熔岩颈 |
| 해골능 | Skullridge | 骷髅岭 |
| 검은굴 | Blackmaw | 黑窟 |

## 직업·전술

| 한국어 | English | 中文 |
|---|---|---|
| 군주 | Lord | 领主 |
| 탱커 | Tank | 坦克 |
| 딜러 | DPS | 输出 |
| 힐러 | Healer | 治疗 |
| 마법사 | Mage | 法师 |
| 공격 | Attack | 攻击 |
| 방어 | Defend | 防御 |
| 치유우선 | Heal First | 治疗优先 |
| 후퇴 | Retreat | 撤退 |
| 작전 | Tactic | 作战 |
| 균형 공격 | Balanced | 均衡进攻 |
| 탱커 푸쉬 | Tank Push | 坦克推进 |
| 파이어 앤 런 | Fire and Run | 边打边退 |
| 일점사 | Focus Down | 集火 |

## 스킬

| 한국어 | English | 中文 |
|---|---|---|
| 지휘 | Command | 指挥 |
| 수비 | Guard | 守备 |
| 돌격 | Charge | 突击 |
| 방패 막기 | Shield Block | 盾牌格挡 |
| 도발 | Taunt | 嘲讽 |
| 견고함 | Fortitude | 坚固 |
| 연속 베기 | Flurry | 连续斩 |
| 급습 | Ambush | 突袭 |
| 일섬 | Flash Slash | 一闪 |
| 치유 | Heal | 治愈 |
| 축복 | Blessing | 祝福 |
| 보호막 | Barrier | 护盾 |
| 마력탄 | Mana Bolt | 魔力弹 |
| 화염구 | Fireball | 火球 |
| 냉기탄 | Frost Bolt | 寒冰弹 |

## 시설

| 한국어 | English | 中文 |
|---|---|---|
| 길드 본부 | Guild HQ | 公会总部 |
| 여관 | Inn | 旅馆 |
| 상점 | Shop | 商店 |
| 대장간 | Blacksmith | 铁匠铺 |
| 훈련장 | Training Ground | 训练场 |
| 창고 | Warehouse | 仓库 |
| 의무실 | Infirmary | 医务室 |
| 병원 | Hospital | 医院 |
| 회계소 | Tax Office | 会计所 |
| 마석가공소 | Mana Stone Workshop | 魔石加工坊 |
| 광산 | Mine | 矿山 |
| 의뢰 게시판 | Quest Board | 委托公告板 |
| 성문 | Castle Gate | 城门 |

## 진행·성장

| 한국어 | English | 中文 |
|---|---|---|
| 사냥터 | Hunting Ground | 狩猎场 |
| 던전 | Dungeon | 地下城 |
| 미션 | Mission | 任务 |
| 길드전 | Guild War | 公会战 |
| 공성전 | Siege | 攻城战 |
| 출정 | Set Out | 出征 |
| 전투력 | Combat Power | 战斗力 |
| 등급 | Rank | 等级 |
| 강화 | Enhanced | 强化 |
| 특수석 함입 | Socket Gem | 镶嵌特殊石 |
| 경험치  +%d | EXP  +%d | 经验值  +%d |

## 희귀도

| 한국어 | English | 中文 |
|---|---|---|
| 일반 | Common | 普通 |
| 고급 | Uncommon | 高级 |
| 희귀 | Rare | 稀有 |
| 영웅 | Epic | 英雄 |
| 전설 | Legendary | 传说 |
| 신화 | Mythic | 神话 |

## 능력치

| 한국어 | English | 中文 |
|---|---|---|
| 공격력 | Attack | 攻击力 |
| 방어력 | Defense | 防御力 |
| 마법 공격력 | Magic Attack | 魔法攻击力 |
| 마법 방어력 | Magic Defense | 魔法防御力 |
| 이동 속도 | Move Speed | 移动速度 |
| 공격 속도 | Attack Speed | 攻击速度 |
| 치명타 | Critical | 暴击 |
| 회피 | Dodge | 闪避 |
| 명중 | Accuracy | 命中 |
| 최대 HP | Max HP | 最大 HP |
| 최대 MP | Max MP | 最大 MP |

## 공성

| 한국어 | English | 中文 |
|---|---|---|
| 서문 | West Gate | 西门 |
| 남문 | South Gate | 南门 |
| 동문 | East Gate | 东门 |
| 탑 | Tower | 塔 |
| 빈사 | Down | 濒死 |
| 성문 돌파 | Break Gate | 突破城门 |
| 발석기 | Trebuchet | 投石机 |
| 충차 | Battering Ram | 冲车 |
| 파성추 | Gate Hammer | 破城锤 |
| 중완구 | Mortar | 中碗口炮 |
| 대장군전 | General's Arrow | 大将军箭 |
| 비격진천뢰 | Thunder Bomb | 飞击震天雷 |
| 질려포 | Scatter Gun | 蒺藜炮 |
| 화차 | Hwacha | 火车 |
| 운제 | Siege Tower | 云梯 |
| 노포 | Ballista | 弩炮 |

## 보스 (세계별)

| 한국어 | English | 中文 |
|---|---|---|
| 달빛송곳니 펜리르 | Moonfang Fenrir | 月牙 芬里尔 |
| 은빛날개 바르가스 | Silverwing Vargas | 银翼 巴尔加斯 |
| 별빛 대현자 모르그 | Star Sage Morg | 星光大贤者 莫格 |
| 세계수 키클로트 | Worldtree Kiklot | 世界树 基克洛特 |
| 달의 세라피나 | Moon Seraphina | 月之塞拉菲娜 |
| 수정 거신 바르둠 | Crystal Bardum | 水晶巨神 巴尔杜姆 |
| 은엄니 그라모크 | Silver Tusk Gramok | 银牙 格拉莫克 |
| 황혼군주 아자르 | Dusk Lord Azar | 黄昏领主 阿扎尔 |
| 영원의 빙령 니벨 | Eternal Nibel | 永恒冰灵 尼贝尔 |
| 피의송곳니 펜리르 | Bloodfang Fenrir | 血牙 芬里尔 |
| 잿불날개 바르가스 | Cinderwing Vargas | 烬翼 巴尔加斯 |
| 해골 대현자 모르그 | Skull Sage Morg | 骷髅大贤者 莫格 |
| 전쟁목 키클로트 | Warwood Kiklot | 战争之树 基克洛特 |
| 피의 세라피나 | Blood Seraphina | 血之塞拉菲娜 |
| 뼈 거신 바르둠 | Bone Bardum | 白骨巨神 巴尔杜姆 |
| 철엄니 그라모크 | Irontusk Gramok | 铁牙 格拉莫克 |
| 잿불군주 아자르 | Cinder Lord Azar | 烬火领主 阿扎尔 |
| 용암 빙령 니벨 | Magma Nibel | 熔岩冰灵 尼贝尔 |
| 서리송곳니 펜리르 | Frostfang Fenrir | 霜牙 芬里尔 |
| 홍염의 바르가스 | Vargas of Crimson Flame | 红焰的巴尔加斯 |
| 망자의 대현자 모르그 | Morg, Archsage of the Dead | 亡者大贤者 莫格 |
| 고대수 키클로트 | Ancient Tree Kiklot | 古代树 基克洛特 |
| 유혹의 세라피나 | Seraphina of Temptation | 诱惑的塞拉菲娜 |
| 묘지의 거신 바르둠 | Bardum, Grave Colossus | 墓地巨神 巴尔杜姆 |
| 강철엄니 그라모크 | Steeltusk Gramok | 钢牙 格拉莫克 |
| 칠흑군주 아자르 | Pitch-Black Lord Azar | 漆黑领主 阿扎尔 |
| 영겁의 빙령 니벨 | Nibel, Everlasting Ice Spirit | 永劫冰灵 尼贝尔 |
| 보락 | Vorak | 沃拉克 |
| 모르가나 | Morgana | 莫甘娜 |
| 베히모스 | Behemoth | 贝希摩斯 |
| 화산 수문장 | Volcano Warden | 火山守门人 |
