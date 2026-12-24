# 并行集成

按 AGENTS.md，基于当前 dev 快照在自己 Orca worktree 独立本地提交，不合其他分支、不推送。UTF8 静态类型 Godot 4.8，隔离测试数据。不得操作真实玩家记录、加入音频或自行导出。读 docs/roadmap.md 及相关设计文档。主控负责场景、战役和 HUD 等接入、构建与导出。包含资源元数据，提交自测，报告实际验证、已知缺口与新增 SHA。

## arsenal

负责 M5 职业与装备衔接。只写 game/camp/ 与 tests/arsenal/，不要更改原 Hub.open、command 以及公开 API。读 game/camp/README、game/progression/careers.gd、equipment、progression、camp。实现独占可交互职业面板 game/camp/career_panel.gd extends Control，API open(unit:Dictionary,camp:Dictionary,chapter:int)（chapter 是即将出征章节），signal closed()，主控在收到后隐藏并恢复 hub。支持鼠标键盘与手柄、隐藏停止处理，窗口截图检查。展示成长、武器熟练和上限、晋升与横转消耗及条件、切换前后变化预览与确认。实际沿用 Careers 并接入 Gear 装备撤销和重算、借用、转职不刷收益、不可重卖，证书库存统一 promotion/transfer 及特殊材料，主角保证合理章节获得王权证。另提供静态 Gear.qualify(u:Dictionary) 同步武器与坐骑职业资格，包括魔法学派与单 SS，不改动经验，主控在出战时调用。训练与技能书沿用 Careers.train。Hub 增加 home 的 command missions、visitors、personal 三入口（前两者仅当 camp.has_missions 或 camp.has_visitors 为 true，personal 在成员页，camp.has_personal）。bonds 当 camp.has_bonds 为 true 时再显示，避免未实现入口。保证原 camp、gear 的无头用例仍过。核对 route9 和 route_9。界面尽量沿用现有像素风格。

## march-play

负责 M7 战役主场景自动实战测试，限新增 tests/integration/march_play.gd 与 tests/march_play/。读 tests/integration/frontier.gd、tests/march/test_march.gd、README。以 extends "frontier.gd" 继承辅助函数和 TestBook，在固定种子、正式名册主控场景上完成第 5–10 章两线逐场实际操作及结果校验，至少一次据点存读、回溯和第 7、10 章隔离。可构建第四章后样本军团，勿修改战斗中的属性和位置。跳过演出。多项选择按钮用 answer_加 id。后续章节通过 hub 的 world、depart、go 进入，涉及额外入口主控后续另测。为自测，可临时在本工作树修改 game/campaign、game/memory 等接入 march，禁止提交这些临时改动，验证后恢复自己的临时代码。主控另行实现相同接口，进度只要 game.begin_chapter 支持 5–10，Run.Operations 切换到 march，hub.last_playable 和 Memory.LAST_CHAPTER 设为 10、camp_command 和其他流程不变即可。关卡本身不改。建议临时注入只用于继承的场景验证。报告平衡、可通关操作和要点。
