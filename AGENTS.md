# 灰烬王冠协作指南

Godot Standard 4.8，静态类型 GDScript，Windows x64，Compatibility。规则以 docs/decisions.md、docs/battle.md 和 docs/equipment.md 为准。首个可玩版本范围、共享协议和任务见 docs/first-playable.md 与 tasks/。使用 UTF-8、空格缩进、中文玩家文案。禁止引入外部授权不明资源。M1–M9 保留静音构建，M10 起仅接入 Sound 生成并核验的原创音频，保留静音选项。

- 专项 Agent 在分配的 Orca 工作树内开发。只改任务指定的目录，包含自己的 .gd.uid、.import 等资源元数据，不提交缓存和构建产物。需要公共变动先通知主控。专项 Agent 只在本地分支提交，不推送、不改 main、不合并他人分支。
- 主控负责 game/scenes、game/core/contracts、game/campaign、game/ai、项目与构建配置、主线整合、测试和导出。每个模块用 preload 路径，避免依赖其他工作树尚不存在的 class_name。使用固定字典契约，避免从 Variant 用 := 推断类型。
- 本地引擎 D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe。独立验证用 --headless --path game --import 和 --headless --path game --script res://模块/测试.gd。检查退出码及 ERROR，报告测试结果、已知问题和提交哈希。编辑器缓存由各工作树独立管理。整包导出和完整测试由主控执行。
- 玩法验证以可操作、可胜负、可重试为准。规则共享于预测与执行。不要在表现代码里改变战斗状态。保留一键启动及 --smoke 能力。

## 分支与阶段交付

- 长期保留 main 和 zhaoray/dev。main 保存已验收的可玩基线，zhaoray/dev 用于日常集成与联调。每阶段从开发分支建立独立的 mNN-模块 工作树，紧急修复从 main 建立 hotfix/主题 分支，修复后同步回开发分支。
- 主控将专项提交集成到开发分支，执行全量回归、旧档兼容性检查、Windows 导出与解压启动、Android 构建与验签。记录代码版本、实测平台、模拟覆盖和未验收项。仅改文档时核对游戏、资源、工具与测试相对已验收版本的差异。
- 主控按用户授权合入和推送。先同步远端引用并检查工作区，在 main 可快进时使用 git merge --ff-only，保留提交历史。若有分歧先在开发分支整合并复验，不强推或改写主分支。用 v0.阶段号.修订号-alpha 格式的附注标签标记体验版，推送后核对远端分支和标签指向。
- 交付后检查工作树状态、独立提交或等价补丁、活动终端和未跟踪资料。用 Orca 移除已完成且可安全清理的工作树，默认保留本地分支。构建包、截图和备份留在本地 builds，发行附件按授权通过 GitHub Releases 分发。
