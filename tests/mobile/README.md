# M11 显示层接入与独立验证

## 主场景接入

在 Start 完成 session.setup 和添加现有 Navigation 后调用一次。仅 Android 或显式模拟时启用，Windows 试玩和 --smoke 仍走原入口。Display 挂在 Start 下，与 session 同级。它把原 session 移进 1280×720 SubViewport，Start.session 引用不变。不要再按原树路径查找 session，也不要给副屏创建第二个 Match。

```gdscript
const MobileDisplay = preload("res://mobile/display.gd")
var display := MobileDisplay.new()

func enable_mobile() -> void:
    get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    get_tree().quit_on_go_back = false
    Input.emulate_mouse_from_touch = false
    add_child(display)
    display.attach(session)
```

建议在启动完成后 call_deferred 调用。主控在 Android 导出配置允许传感器旋转（display/window/handheld/orientation 选 Sensor），关闭 input_devices/pointing/emulate_mouse_from_touch、emulate_touch_from_mouse 与 application/config/quit_on_go_back。根窗口禁用拉伸以使用真实像素，保留项目 1280×720 和 Compatibility。Android 未指定 safe 时使用 DisplayServer 的安全区。其他模块无需引用此脚本。

## 分区和原生桥

configure 每次传完整快照。safe、hinge 为根视口坐标的 Rect2，external 为副屏纹理的 Vector2i 像素尺寸，external_safe 为纹理坐标的 Rect2。原生回调切到 Godot 主线程后调用。插拔、遮挡、旋转和折叠变化都要刷新快照。尺寸变化也会自动重新布局。传空字典撤销注入。

```gdscript
display.configure({"safe":Rect2(12,8,1256,704),"hinge":Rect2(0,348,1280,24)})
display.configure({"external":Vector2i(1280,720),"secondary_touch":false})
display.set_layout(false,true) # 交换两屏内容
display.set_layout(true) # 强制单屏
display.set_layout(false) # 恢复自动
display.configure() # 热拔且无铰链
```

优先独立显示，其次水平铰链，再次竖屏上下排布，横屏默认整屏。竖向铰链选一侧。primary_touch 与 secondary_touch 默认均为 true，仅一面可触控时该面显示完整操作。独立显示设备 ID、物理主屏选择和副屏送显由原生桥负责。监听 layout_changed(layout_name, token)，仅 external 模式读取 secondary_texture()。在 frame_post_draw 后取画面，触控用副屏纹理像素构造 InputEventScreenTouch / InputEventScreenDrag，保留 index 和 canceled，调用 secondary_touch(event, token)。每次触摸从按下到松开沿用按下时的 token，不得用新 token 重放旧队列。主屏交给 Godot 自身输入，不重复注入。原生中断可调用 interrupt()。

bindings 是物理 JoyButton 到逻辑 JoyButton 的字典，清空恢复默认。手柄沿用 Navigation，改键界面、持久化与自定义键名提示需要主控或输入模块接入。地图双指缩放后可拖动，长按或点详情再点格查看。战斗速度只调整当前特写。非战场的全屏菜单与整备沿用原画面，结算及确认在辅助屏放大。未接入 Android 原生桥，尚需真机核对安全区、字号与实际触控尺寸、手柄和系统返回键事件、后台恢复、双屏同步与全流程通关。

## Windows 复现

在仓库根目录执行，导入可能重写已有资源的 .import 换行，勿纳入提交。

```powershell
$engine = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $engine --headless --path game --import
& $engine --headless --path game --script ../tests/mobile/check.gd
& $engine --path game --resolution 1280x720 --script ../tests/mobile/check.gd
```

逐次核对退出码 0、无 ERROR，测试打印 MOBILE errors=0。窗口版将 single、fold、external_preview、external_duel、duel 五张 PNG 写入 %TEMP% 下的 coa_mobile_ 前缀文件。测试加载真实 start.tscn，在白榆河试炼点 (3,3) → (5,3) → (6,3)，覆盖手柄与触控切换、失焦与断连、缩放、预移动确认、预测热拔、单面触控、交换、反击中换屏与跳过、模拟失败页重试和窄竖屏。失败页为注入状态，未跑整场胜负或战役，不写玩家存档。
