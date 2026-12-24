# 后期并行验证与移植
遵循 AGENTS.md。独立 Orca 子工作树工作，只提交本地分支，不合他人分支，不推送，不动玩家存档及全局系统配置。UTF-8，静态类型 GDScript，中文文案。Godot 无头导入及独立测试，检查退出码与 ERROR。报告接口、复现步骤、验证范围、缺口和新增提交哈希。无音频。主控整合场景、构建和导出。

## council-play

M8 正式主场景从第 10 章末样本实际按键推进 11–16 章，通关至议会验证四项选路、回溯与证据。只提交 tests/integration/council_play.gd 和 tests/council_play/。参考 tests/integration/march_play.gd 和 tests/council/README.md，继承 frontier.gd 场景辅助方法，真实角色与规则，固定种子。可独立构建 10 章战后军团与选择，不允许战中改位置或 HP。为在独立分支自测可临时改 run.gd 的 operations 函数从 11 章起返回 council/operations.gd，并设 Memory.LAST_CHAPTER=16，临时改动不提交、完成后复原。当前主控后续会在 16 章前提示未完成事项，若出现会使用 answer_depart 继续，若没有则无需点。测试至少一条完整战役，覆盖议会资格和隐藏线。报告可玩性与平衡，优先找出真问题。

## mobile-layout

M11 先实现可独立验证的 Android 触屏与上下双屏渲染适配。范围 game/mobile/、tests/mobile/，读 docs/presentation 和 TDD Q302–303。Godot 4.8 Compatibility，沿用现有 1280×720 的主场景与 hud、战斗特写，单屏手机、上下折叠分区及独立显示可共享战局，正确分配地图、战斗与操作信息，铰链避让、横竖切换、触控坐标与焦点、失焦中断、热拔回退、指令防重。入口 mobile/display.gd Node 提供 attach(session:Node) 与可注入分区模拟接口，独立副屏原生桥由主控另做，预留可输出副屏纹理与接收触控接口。不可编辑其他模块，避免循环 preload，说明主控还需哪些调用、项目参数。使用已有场景隔离测试模拟手柄、触控、折叠和双屏，实际 1280×720 窗口截图复核。不能声称安卓真机验证。

## android-build

负责 M11 Godot 4.8 的 Android 导出准备，读 tools/setup.py、tools/dev.py、docs/TDD 和项目设置。限新增 tools/android/、tests/android_build/、docs/android-build.md。可在本机 D:/develop/game-tools/android 内隔离准备官方依赖，已有 D:/develop/Java/jdk21 与 D:/develop/game-tools/downloads/templates-4.8.tpz，不改共享 Godot 配置和用户项目文件，不替用户同意软件协议，不上传资料，不做真机改动。若需要新许可证，列明依赖并优先利用已装或已有缓存的合法工具链，勿伪造同意。查官方文档验证。编写可复用的 PowerShell 或 Python 构建脚本自动在隔离目录复制必要引擎、游戏文件、配置及生成 Android 导出预设，独立包名、横屏、触摸和手柄、中文字体考虑，验证实际安装包内容及签名。可使用本地专用调试密钥，严禁提交密钥或密码。尽可能跑出 APK 及可重复构建，若不能精确列出剩余阻塞。不要接触其他工作树。
