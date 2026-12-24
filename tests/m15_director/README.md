# M15 导演层接入

在 Match 持有 `var director := preload("res://direction/director.gd").new()`，setup 中在 HUD 后执行 `add_child(director)`，与 HUD 共用 1280×720 的游戏视口。演出默认隐藏。调用方负责切到 busy、刷新地图并串行等待，完成后再交还操作权。播放时重复调用会直接返回。

- 开场对白结束后，在进入操作或教学前调用一次 `await director.play(self, "prologue" if campaign.chapter == 0 else "chapter", {})`。读档不重播。序章复用现有棋盘寻路、角色与环境绘制，六条走位按王宫开局编号编排，7.8 秒后与当前地图变换对齐。
- 更新 team、turn 后调用 `await director.play(self, "phase", {})`。需要提前显示时可显式传入 team 和 turn。
- 增援已加入军队、重要地标事件已结算后调用 `await director.play(self, "event", {"cell": cell, "text": note})`。cell 为 Vector2i。短句单行显示，长文省略，完整信息仍由主控提供。无有效坐标时仅显示横幅。
- 键盘、手柄按钮、鼠标左右键或触摸按下均可跳过。外层输入若提前拦截，可在 director.visible 时转发 `director.skip()` 并消费该次操作。fast 略过演出，duel.reduced 改用静态横幅和固定特写。主控仍负责相遇对白。

## 验证

在仓库根目录运行，实窗截图保存在隔离后的 user://。通过标记为 M15_DIRECTOR_PASS。

```powershell
$env:APPDATA = "$env:TEMP\m15-dir-app"
$env:LOCALAPPDATA = "$env:TEMP\m15-dir-local"
New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
$godot = "D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path game --import
& $godot --headless --path game --script ../tests/m15_director/check.gd
& $godot --path game --audio-driver Dummy --script ../tests/m15_director/check.gd -- --shots
```
