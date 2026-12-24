# 灰烬王冠 · Crown of Ashes

一款以方格战术与角色培养为双核心的原创单机 SRPG。十七岁的亡国王子夺回故土后，必须决定谁来承担这片大陆维持繁荣的代价。

**Windows 试玩 M1.1 · 白榆河渡口**　双击 [启动游戏.bat](启动游戏.bat)，点「开始游戏」或按 Enter / 手柄 A。场上有三名我军和六名敌军。全灭敌军且艾德里安生还即可获胜。此版本是独立战斗试炼，不含战役存档、养成和音频。

点击蓝方角色 → 点蓝格移动 → 点射程内敌人 → 确认攻击。右键或 Esc 逐步撤销，待机结束个人行动。建议先让上路的艾琳娜移到斧兵左侧一格。详见[试玩和开发说明](docs/development.md)。

攻击默认从地图进入战斗特写。按 Esc 或手柄 B 跳过本次演出，在主菜单「设置」中可切换为地图演出。[键盘和手柄对照表](docs/development.md)

**设计基线 v0.3**　已整理至第十六轮 Q303。Q1–237 由用户确认，Q238–300 和标注的执行补充由助手按授权选定，Q301–303 根据试玩反馈修订。以下内容含剧情及结局剧透。

先看[游戏设计总纲](docs/GDD.md)，按题号查阅[访谈与决策索引](docs/decisions.md)。调整时直接修改对应专题，保留题号方便追踪。

| 想查看或调整的内容 | 文档 |
| --- | --- |
| 世界、章节、四种结局 | [故事大纲](docs/story.md) |
| 地形、判定、预测和回溯 | [战斗](docs/battle.md) · [特技](docs/skills.md) |
| 转职、经验、装备与法术 | [培养](docs/progression.md) · [装备](docs/equipment.md) |
| 34 人资料与属性 | [名册](docs/roster.md) · [数值表](docs/stats.md) |
| Q152–162 个人技、任务、专属装备与觉醒 | [四阶段表](docs/personal-skills.md) · [逐题决定](docs/personal.md) |
| Q163–219 支援、恋爱、协同与后日谈 | [支援规则](docs/support.md) · [118 组关系](docs/relationships.md) |
| Q220–251 招募、离队、战损与悼念 | [招募流程](docs/recruitment.md) · [角色去向](docs/consequences.md) |
| Q252–262 地图、据点与经济 | [活动、价格和补给](docs/camp.md) |
| Q263–277 关卡与战斗执行 | [部署、AI、难度及结算](docs/encounters.md) |
| Q278–287 画面、触控与声音 | [表现规格](docs/presentation.md) |
| Q288–300 外部数据、存档与开发顺序 | [技术设计与验收](docs/TDD.md) |
| Q301–303 战斗转场、手柄与 Android 双屏 | [演出与操作](docs/presentation.md) · [移植验收](docs/TDD.md) |

数值用于原型与平衡测试。章节可达性、经济与性能目标仍需在工程中验证。
