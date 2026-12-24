# M13 战场触控回归

在工作树根目录使用 PowerShell。实窗测试期间保持 Godot 窗口在前台，并留出 540×960 的竖屏空间。

```powershell
$g = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
$previous = $env:APPDATA
try {
    $env:APPDATA = Join-Path $env:TEMP 'm13-touch'
    New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
    & $g --headless --path game --import
    & $g --headless --path game --script ../tests/mobile/check.gd
    & $g --resolution 1280x720 --path game --script ../tests/mobile/check.gd
    & $g --headless --path game --script ../tests/m13_touch/check.gd -- --mobile
    & $g --resolution 1280x720 --path game --script ../tests/m13_touch/check.gd -- --mobile
} finally {
    $env:APPDATA = $previous
}
```

检查退出码 0、无 ERROR，旧测试打印 `MOBILE errors=0`，新测试打印 `M13_TOUCH_OK`。新测试复用 integration/campaign.gd 的独立临时存档和清理逻辑。实窗输出 `%TEMP%\coa_m13_touch_*.png`，含竖屏、横屏、强制单屏、上下分区、独立下屏纹理和手册、详情、换装、预测。

主场景通过 `--mobile` 安装 Display。测试将序章敌人移到 (7,4)，触控选人、预移动到 (7,3)、立即换装、另选攻击武器，与手柄交替比较预测，再取消预测与移动。按键沿用 HUD active、choose 和 Button.icon。基线移动后若未提供 handbook 则直接调用 choose 验证手册逻辑，手册、详情和武器行复用 answer_*。分区和独立显示沿用 configure、set_layout、secondary_texture 和带 generation 的 secondary_touch。

Windows 模拟不覆盖 Android 真机安全区、触控物理尺寸、真实手柄和原生副屏同步。新测试止于取消，攻击提交和回溯见 tests/integration/orders.gd。主场景沿用原 HUD 文案，部分提示仍提及右键。
