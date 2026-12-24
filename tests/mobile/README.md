# M14 掌机显示与触控

Windows、Android 均在 session.setup 和 Navigation 安装后延迟挂载 Display。若 start 已挂载，直接复用 start.display。禁用窗口拉伸与触摸模拟鼠标，根节点处理系统返回键。单一 session 在 1280×720 SubViewport 中运行，整幅纹理等比显示。战场边界和主屏悬浮按钮由 Match、HUD 布置。Display 转发点击、悬停、滚轮、中键、键盘和手柄，长按查格，双指调用 zoom_map，放大后单指调用 pan_to。

```gdscript
get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
get_tree().quit_on_go_back = false
Input.emulate_mouse_from_touch = false
add_child(display)
display.attach(session)
display.preferences(dual,swap,touch,simulation,detail)
```

- 默认关闭独立双屏。dual 开启后等待 external 或水平 hinge，单纯竖屏保持单屏。simulation 可独立开启，优先使用安全区上下分区。set_layout(single,swap,stacked) 保留触控与详情偏好。
- swap 交换两屏。touch 控制物理下屏输入。下屏未确认可触或禁触时主屏保留全部操作。AndroidBridge 首次按下确认触控能力，禁触时不探测。主控负责保存设置、刷新主屏详情等级 0/1/2。Display 在布局变化时写入已有的 hud.dual_active，双面均可操作才置真，随后刷新战局视图。
- configure 接收完整硬件快照。safe、hinge 是根视口 Rect2，external 是副屏 Vector2i，external_safe 是纹理坐标 Rect2，primary_touch、secondary_touch 表示硬件能力。configure() 表示拔出。layout_changed(layout, generation) 通知变化，external 时在 frame_post_draw 后取 secondary_texture()。secondary_touch(event, generation) 传纹理像素坐标及按下时的代号。AndroidBridge.attach(display) 在 Android 上按偏好延迟打开原生显示。
- 副屏依据 hud.view、hud.active、hud.buttons、hub.rows、duel.records 独立绘制。切换布局取消未完成触点，不重建战局。测试基线 dbd9506 尚无全画布 HUD、dual_active 和正式设置页，主屏会原样显示基线场景。

## 根目录 PowerShell 验证

```powershell
$g = 'D:/develop/game-tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'
$old = $env:APPDATA
try {
    $env:APPDATA = Join-Path $env:TEMP "m14mobile-$PID"
    New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
    & $g --headless --path game --import
    foreach ($suite in 'mobile','m13_touch','m14_screen','android_bridge') {
        $extra = if ($suite -eq 'm13_touch') { '--mobile' } else { '' }
        & $g --headless --path game --script ../tests/$suite/check.gd -- $extra
        if ($suite -ne 'android_bridge') {
            & $g --resolution 1280x720 --path game --script ../tests/$suite/check.gd -- $extra
        }
    }
} finally {
    $env:APPDATA = $old
}
```

检查各次退出码为 0 且无 ERROR。实窗需保持前台，截图写入 %TEMP% 下 coa_mobile_*、coa_m13_touch_*、coa_screen_*。测试注入战败和第四章据点，Android 桥用模拟数据包，未覆盖真机、物理手柄及完整通关。
