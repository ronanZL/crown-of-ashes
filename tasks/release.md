# 联调任务
遵循 AGENTS.md，独立子工作树，本地提交，不推送不合他人分支，不动玩家存档及全局系统配置。UTF-8，静态类型 GDScript，中文文案。Godot 无头导入及独立测试，检查退出码与 ERROR。报告接口、复现步骤、验证范围、缺口和新增提交哈希。无音频。主控独占 match.gd、run.gd、start.gd、tools/dev.py、hud.gd 等文件，需要主控改的部分给出调用示例。
## mission-play
M9 支线主场景联调。只新增 tests/integration/missions.gd 和 tests/mission_play/。继承 frontier.gd，经主控现有入口真实按键测试任务入口、胜败撤退、存读回溯、悬赏前两次和第三次演练、招募及旗标，至少一张实战。可固定章节结束整备样本，参考 march_play.gd。发现阻断可在本树暂修并复原，交代主控如何修。
## personal-battle
M6 34 人个人战斗效果接入，参考 tests/personal/README.md 与技能文档。仅改 game/skills/arts.gd、game/personal 下除 panel 外脚本，新增 tests/hero_battle。重点在预览和实战中接入个人及专武、觉醒，消除重复、保真随机流和回溯。给出主控接入说明，保持原接口与测试兼容。
## war-council
M6/M8 仅新增 game/campaign/politics.gd 和 tests/politics。集成 consequences.gd 于当前军团、个人任务、支援、库存。提供 static func settle(run,army:Array)、static func offers(run)->Array 返回可给 match.ask 的 id/text/impact/reason 字典含后果、static func execute(run,id:String,confirm:bool)->Dictionary 返回 ok,message,confirm。run 是现有 Run 实例避免循环 preload。主控在当代主线 commit_party 之后调 settle 一次、调 Rules.prepare、负责 UI 分页二次确认。你负责封装作用域内的战损、离队财物归还、归队、招募、共同护送与个人任务顺序和政治选择等，若需事件钩子给出。真实军团样本测试。
## pair-command
M6 双人战技接入，只新增 game/campaign/pair_command.gd 和 tests/pair_command。入口 static func choose(session) -> void，session 是当前 Match 实例，避免循环 preload，主控从行囊菜单选择双人战技时 await 调用，进入时恢复原 mode，主控负责入口、移动限额、森林变化存读，请告知旗标键。你负责可选组合、目标、预览与确认、取消、演出、决算、费用、行动结束等。参考 match.gd、skills/BONDS.md。加正式场景验证，可临时改主控但复原后提交。
## android-bridge
M11 Android 独立双屏原生 Presentation 桥。基于现有 tools/android/build.py 和 game/mobile/display.gd 实现真正 Android 扩展显示器连接和下屏触控转发，尽量采用现有工具链，避免 SDK 许可代签，无系统配置、无真机操作。只改 tools/android、game/mobile 下新增桥接脚本、tests/android_bridge、docs/android-build.md，主控负责 start.gd 和导出最终包。优先可构建、可降级的方案，别影响无外屏设备。给出主控调用和真实限制。
## pad-setup
M11 按 Q302–303 制作可保存的手柄与键盘重绑定、冲突提示和还原的设置界面。仅新增 game/remap 和 tests/remap、可改 game/ui/navigation.gd。提供 Control 的 open()、closed() 信号，主控负责设置按钮、挂载及关闭。兼容现有游戏全局输入和移动布局，勿破坏既有输入、测试隔离。给出调用方案及尚需替换的硬编码。
## full-run
M12 全流程平衡回归。只新增 tests/integration/full_run.gd 与 tests/full_run/。参考 frontier、march_play、council_play、finale_play 等现有集成脚本，实战按键不作弊，从序章一档衔接到终战，至少一线，固定种子47，允许简化视听跳过。重点查找衔接阻塞、实际等级和经济，优先报告真实问题和可复现步骤。在本树可临时修改主控排障后复原，不提交主控改动。
