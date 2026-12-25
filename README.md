# 灰烬王冠 · Crown of Ashes

一款以方格战术与角色培养为双核心的原创单机 SRPG。十七岁的亡国王子夺回故土后，必须决定谁来承担这片大陆维持繁荣的代价。

**M19-E 敌军与战马 · 序章至第十九章，四条结局路线**　双击 [启动游戏.bat](启动游戏.bat)，在「人物画廊」对比 34 人新旧肖像，在「演武场」把「角色」设为「随武器」，将「骑乘」切到「步战」，选择「普攻 → 暴击」，点击左侧的武器立即试演。持剑时按「步剑换人」比较艾德里安、罗兰、凯尔。选「击倒」再点「开始试演」，重复点「击倒」切换胜姿。选「开启战役」或按 Enter / 手柄 A 开始序章。第一战护送王子从南门撤离。第一章守住民居、招募同伴并击退山贼，战后进入整备。第四章守城结束后开放行路图。第十六章表决决定最后三章的路线。

后续计划见 [M19-F 至 M24 开发路线](docs/roadmap.md#后续计划) 和 [M19-F 飞行兵种与空中战斗清单](docs/m19-f.md)。

下方 `builds/` 中的安装包、录像和截图为本地产物，不随 Git 克隆下载。从源码运行请先阅读[开发环境说明](docs/development.md)。

进入「演武场」，按 X 或点左上角「动作研究」。先切到艾琳娜，选择战马、枪兵和暴击，再把片段换成格挡。按空格暂停，逗号和句号逐帧回看。[操作与范围](docs/m19-e.md) · [研究面板](builds/m19e-panel.png) · [25 秒实机录像](builds/CrownOfAshes-M19-E.mp4)

查看 [M19-D 攻防说明](docs/m19-d.md)、[十人防守姿态](builds/m19d-defense.png) 与 [演武录像](builds/CrownOfAshes-M19-D.mp4)。进入「演武场」，反复点「反击」切换片段，按「开始试演」。默认第一段保留原反击。

此前有 [M19-C1 动作与验收](docs/m19-c1.md) 和 [六人近战录像](builds/CrownOfAshes-M19-C1.mp4)。在「步战」下选「暴击」，再点「斧　重劈」即可看布鲁诺前跃。

此前有 [M19-C 个性化步战](docs/m19-c.md)、[三剑士同屏](builds/m19c-swords.mp4)、[十人实录](builds/CrownOfAshes-M19-C.mp4) 和 [八类武器对照](builds/m19c-weapons.png)。

此前有 [M19-B 八类武器与验收](docs/m19-b.md)、[八类动作对照](builds/m19b-weapons.png) 和 [战斗录像](builds/CrownOfAshes-M19-B.mp4)。

上阶段见 [M19-A 制作与验收](docs/m19-a.md)、[三人对照](builds/m19a/lineup.png) 和 [步剑实录](builds/CrownOfAshes-M19-A.mp4)。

往期有 [M18-E 收势验收](docs/m18-e.md)、[五种胜姿](builds/m18e-sheet.png) 或 [五种击倒实录](builds/CrownOfAshes-M18-E.mp4)。上一版见 [M18-D 单手剑验收](docs/m18-d.md)、[动作对照](builds/d18-sheet.png) 或 [实机录像](builds/CrownOfAshes-M18-D-preview.mp4)。[M18-C 样板](docs/m18-c.md) 保留作对照。上一版见 [M18-B 全员肖像与成长](docs/m18-b.md)。对比 [M18-A 样板](docs/m18-a.md) 和 [M17 战斗动画](docs/m17.md)。换机启动步骤见[开发交接记录](docs/battle-motion.md)。

- [Windows x64 解压包](builds/CrownOfAshes-M19-E-Windows-x64.zip) 含 EXE 和 PCK，请一起解压。保留 [M7 静音包](builds/CrownOfAshes-M7-Windows-x64.zip)。
- [Android 调试包](builds/CrownOfAshes-M19-E-debug.apk) 已接入触控、改键、上下分区和独立副屏。仍需真机验收。
- [M16 试玩和验收](docs/m16.md) · [M15 战场判断](docs/m15.md) · [M14 手柄与双屏](docs/m14.md) · [M12 战役范围](docs/release.md) · [键位、战役与存档](docs/development.md) · [开发路线](docs/roadmap.md)
- [序章实战录像](builds/CrownOfAshes-M16-preview.mp4) · [移动路径](builds/CrownOfAshes-M16-route.png) · [预测详情](builds/CrownOfAshes-M16-detail.png) · [像素营地](builds/CrownOfAshes-M16-camp.png) · [战前部署](builds/CrownOfAshes-M16-deploy.png) · [下屏战报](builds/CrownOfAshes-M16-lower-log.png)

**首次体验建议**　用普通速度按「继续」读完序章对白，观看王宫会合。选罗兰走到西侧先锋旁，预览攻击时直接查看出手顺序，按 LB / RB 比较武器。交战后按 Start 打开「战场记录」，可定位或按行动回溯。第一章结束后，在整备按手柄 Y 或键盘 Tab 漫步营地，点「战前部署」安排下一战。设置里的敌军默认经典，可选战术模式。

默认整屏显示战场。手柄 A 确认、B 返回、X 查看详情、Y 切换威胁，Start 打开菜单或指令，Select 查看全图。主菜单「设置 → 双屏设置」可启用独立副屏。「上下分区模拟」单独开启。

移动前点「武器」可立即换装。移动后选「攻击」，在右侧选择武器，再用方向键切换目标。按 B、Esc 或鼠标右键逐层返回。攻击预测中用 LB / RB 比较可用武器。受伤且有药时点「道具」恢复生命。第一章胜利后配置特技，第二章起满足装备、消耗和目标条件才显示「战技」。未选人时点「战场手册」查看规则。

点击蓝方角色 → 点蓝格移动 → 点射程内敌人 → 确认攻击。右键或 Esc 逐步撤销，待机结束个人行动。站在地标上结束行动可触发救援、招募和撤离。原先的三对六独立战斗在「白榆河试炼」。详见[试玩和开发说明](docs/development.md)。

攻击默认从地图进入战斗特写。长按手柄 A 或 Enter 加速，松开恢复原速。按 Start 或 Tab 跳过本次演出，在主菜单「设置」中可切换为地图演出。[键盘和手柄对照表](docs/development.md)

主菜单选择「演武场」。中栏选招式，右栏选角色、坐骑和半速，点左栏武器立即试演。剑、枪、斧、弓、拳套、法器、杖、龙石均可试看。试演不消耗战役资源。

**设计基线 v0.4**　已整理至第二十轮 Q317。Q1–237 由用户确认，Q238–300 和标注的执行补充由助手按授权选定，Q301–317 根据试玩反馈修订。以下内容含剧情及结局剧透。

先看[游戏设计总纲](docs/GDD.md)，按题号查阅[访谈与决策索引](docs/decisions.md)。M3 至 M16 的开发范围与通过条件见[开发与验收路线](docs/roadmap.md)。调整时直接修改对应专题，保留题号方便追踪。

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
| Q304–306 武器打击反馈与暴击特写 | [动作时间表](docs/presentation.md) |

数值用于原型与平衡测试。章节可达性、经济与性能目标仍需在工程中验证。
