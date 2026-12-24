# M11 按键设置联调

## 主控接入

在 start.gd 中让面板作为根视口内最后一个子节点，放在 session 及可选的 Display 之后。不要挂在 Display.scene 内。面板隐藏时也要保留在树中，负责把实体键转换为旧脚本认识的逻辑键。不要同时填充 Display.bindings。移动端触控生成的逻辑键直接进入子视口，保持原义。

```gdscript
const Remap = preload("res://remap/panel.gd")
var remap := Remap.new()

func install_remap(use_player_settings: bool) -> void:
    add_child(remap)
    if use_player_settings:
        remap.configure()
    remap.changed.connect(session.hud.queue_redraw)
    remap.closed.connect(session.hud.queue_redraw)

func open_remap() -> void:
    for child: Node in session.get_children():
        if child.has_method("navigate"):
            child.release()
    remap.open()
```

- 主控在设置按钮分支调用 open_remap()，保持原设置页，closed() 后恢复按钮焦点。面板自行隐藏。若移动端已挂载，开前调用 display.interrupt()，改用 remap.open(display.primary.region)，按实际可触控区域选择避开铰链的一侧。布局切换时重调 open(新区域)。外接副屏触控直达 secondary_touch，面板可见时主控应暂停该转发。应用暂停时调 remap.interrupt()。
- Android 系统返回通知由 mobile/display.gd 的 NOTIFICATION_WM_GO_BACK_REQUEST 统一分流。面板可见时调用 remap.back() 并跳过原 _back()，防止退两层。关掉系统默认返回退出。普通键盘与手柄由面板先收，无须另行转发。
- configure() 读写 user://controls-v1.json，丢失时默认，损坏时提示并回退。测试、--smoke 及无头启动跳过 configure() 或传空字符串，仅内存使用。测试也可传唯一临时路径。面板自身不改 InputMap。键盘增加 Q 上一人，保留 WASD 和小键盘确认副键。手柄沿用侧栏结束回合，左摇杆轴保持固定。PageUp、PageDown 留给图鉴。
- 提示可用 remap.bindings.hint("accept", session.hud.controls == "pad")，支持 up/down/left/right/accept/back/prev/next/panel/wait/threat/end_turn。手柄 end_turn 返回空字符串。按 changed() 重绘。需替换 ui/hud.gd 425、532–556，campaign/match.gd 447、506、519，battle/duel/duel.gd 176，camp/{hub,collection,career_panel}、personal/panel、skills/support_panel、epilogue/panel 的提示。图鉴和支援的 Q/E 翻页分别对应 prev/end_turn，结局 Y 对应 threat，按页面语义生成文案。原有 KEYS/PAD 表和 match 的 ui_cancel 可保留，避免二次映射。

## 复现

从仓库根目录使用 Godot 4.8 运行 `--headless --path game --import`，再运行 `--headless --path game --script ../tests/remap/check.gd` 和 `--headless --path game --script ../tests/mobile/check.gd`。改键测试换用 `--windowed --resolution 1280x720` 代替 headless 后输出 %TEMP%/coa_remap.png。

打开面板，选“上”按确认再按下方向键，检查交换提示，返回取消或确认交换。键盘侧栏设 F，确认设 J，返回设 K。切换手柄，侧栏设 Select，退出面板后验证新旧键、战斗选人和取消。重载检查保存，折叠区域点还原默认，再点确认，Tab 应重新打开侧栏。测试使用脚本事件和模拟分区，未验证 Android 系统返回、外接触控、实体手柄及断连重连。
