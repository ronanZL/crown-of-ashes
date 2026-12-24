# M14 按键设置联调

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
- 保持现有面板事件转发。主控在导航和移动端按转换后的逻辑码处理，手柄 JOY_BUTTON_X → inspect，JOY_BUTTON_Y → threat，JOY_BUTTON_START → panel（战场菜单），JOY_BUTTON_BACK → overview（全览）。键盘 KEY_X → wait。LT、RT、右摇杆不在这里转换。
- HUD 通过 remap.bindings.hint(action, controller) 读取当前键帽。共用 up/down/left/right/accept/back/prev/next/panel/threat，键盘另有 wait/end_turn，手柄另有 inspect/overview，缺失动作返回空字符串。按 changed() 重绘。手柄预设行按确认或点击即可切换。外部若直接调用 bindings.set_preset("xbox") 或 bindings.set_preset("nintendo")，检查返回值 OK 后自行重绘。
- bindings.preset 默认为 xbox。Godot 下、右、左、上物理位置对应 Xbox A/B/X/Y 或 Nintendo B/A/Y/X。预设转换保持原键帽上的自定义动作。Nintendo 的 LB、RB、START、Select 显示为 L、R、+、−。还原默认会恢复键盘与 Xbox 配置。旧 11 项手柄数组自动补全全览，Select 已占用则选第一个未占用的默认键。下次保存时写入新格式。
- preload("res://remap/caps.gd") 后，Caps.width(label, size) 返回绘制宽度，Caps.draw(canvas, font, center, label, size) 以中心点绘制，高度默认 26。键盘用 Caps.draw_key(canvas, font, right, label, size, limit)，right 是右侧中点，limit 默认 180，避免键盘的 ABXY 被当作面键。

## 复现

从仓库根目录在独立 PowerShell 进程中运行，使用临时 APPDATA，测试单独创建并清除唯一设置文件。

```powershell
$env:APPDATA = Join-Path $env:TEMP "m14-pad-$PID"
New-Item -ItemType Directory -Force $env:APPDATA
$godot = "D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path game --import
& $godot --headless --path game --script ../tests/remap/check.gd
& $godot --headless --path game --script ../tests/m14_pad/check.gd
& $godot --headless --path game --script ../tests/mobile/check.gd
& $godot --windowed --resolution 1280x720 --path game --script ../tests/m14_pad/check.gd
```

实窗截图保存在 %TEMP%/m14_pad_{xbox,nintendo,swap,keyboard}.png。脚本通过根视口注入按下与释放事件，验证预设、冲突、读写、逻辑码和键帽。实体手柄、Android 系统返回与外接触控需另测。
