# 演武场接线与独立验证

将面板加入高于决斗与菜单的 CanvasLayer，使用项目的 1280 × 720 逻辑尺寸。先连接信号，在空闲状态调用 `lab.open(duel)`，它会立即请求首段。示意代码如下。

```gdscript
var lab := preload("res://battle/duel/lab.gd").new()

func install_lab(layer: CanvasLayer) -> void:
    layer.add_child(lab)
    lab.requested.connect(func(left: Dictionary, right: Dictionary, events: Array) -> void:
        duel.play(board,left,right,events,false,true)
    )
    lab.closed.connect(return_to_menu)
```

主控进入时隐藏菜单，面板可见期间屏蔽原场景的跳过、加速和菜单输入，保留 Godot GUI 事件传递。只在 `closed` 后恢复菜单。每次请求需同步启动播放，沿用 `duel.visible`、`skip()` 和 `speed`。换配置前面板结束旧播放，正常结束后在下一次处理时按循环设置重播。攻守互换保持左我右敌，首击由事件的 source 决定。

决斗侧读取 `lab_paused`、`lab_marks`（接触与脚底）、`lab_hidden`（决斗 HUD），实现 `lab_seek(delta_frames: int)` 和 `lab_info() -> String`（动作、帧号与阶段）。暂停期间仍需允许逐帧与重绘。敌军以 team 1、lab_rank 0 至 3 和 role、kind 区分，重甲兵持剑。战马只轮换 1、3、4、5，其他人上马时切换到 1。

方向键或十字键移动焦点，回车或 A 确认。空格或 X 暂停，逗号和句号或 LB 和 RB 逐帧，H 或 Y 隐藏及恢复，隐藏后点击也可恢复。F12 或 Back 保存当前画面到 `user://lab_*.png`。Esc 或 B 退出。

在仓库根目录运行 `godot --headless --path game --script ../tests/m19e_lab/check.gd`。去掉 `--headless` 可额外验证截图落盘。测试使用模拟决斗对象，未覆盖真实图集、战斗时序与主场景输入路由。
