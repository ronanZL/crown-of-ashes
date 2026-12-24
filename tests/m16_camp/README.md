# M16 营地复现

在工作树根目录以新 PowerShell 执行。测试使用独立用户目录，触摸测试另用 integration/campaign.gd 的一次性战役目录。窗口截图写在隔离的 user://，日志按用例与渲染模式区分。

```powershell
$g = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
$base = Join-Path $env:TEMP ("m16-camp-" + [guid]::NewGuid())
foreach ($key in 'APPDATA','LOCALAPPDATA','TEMP','TMP') {
    $dir = Join-Path $base $key
    New-Item -ItemType Directory -Force $dir | Out-Null
    Set-Item "Env:$key" $dir
}
function Invoke-CampTest($test, $window = $false) {
    $opts = @('--path','game')
    if ($window) {
        $opts += @('--windowed','--resolution','1280x720','--rendering-method','gl_compatibility')
    } else {
        $opts += '--headless'
    }
    if ($test -eq 'import') {
        $opts += '--import'
    } else {
        $opts += @('--script',"../tests/$test.gd")
    }
    if ($test -eq 'm16_camp/touch') { $opts += @('--','--mobile') }
    $log = Join-Path $base ($test.Replace('/','-') + "-$window.log")
    & $g @opts *> $log
    $code = $LASTEXITCODE
    Get-Content $log
    if ($code -ne 0 -or (Select-String -Path $log -Pattern 'ERROR')) { throw $log }
}
Invoke-CampTest import
foreach ($case in 'm16_camp/check','m16_camp/touch','camp/state','camp/view','gear/economy','gear/equipment','arsenal/state','arsenal/view','arsenal/gear_view','collection/state','collection/view') {
    Invoke-CampTest $case
}
Invoke-CampTest m16_camp/check $true
Invoke-CampTest m16_camp/touch $true
```

- 首页保留传统列表。点“漫步营地”、按 Tab 或 Y 切换。方向键、十字键、左摇杆定位，回车或 A 互动，Esc、右键或 B 返回。Q / 空格、肩键或顶部按钮翻组。单屏触控由移动显示层转换点击，分屏副屏沿用列表。触摸专项用实际主场景注入屏幕按下与抬起事件。
- 第 4 章后开放食堂、铁匠与商人，第 10 章后开放马厩。军帐进入编队，营门连通行路图或早期出征。驻营者按部署顺序每组四人，过滤非当代、阵亡、缺席、休养及不在队成员。支援可执行时优先提示，随后考虑伤势、武器与剧情。选择角色可查看立绘和近况，沿用 bonds、personal、成员整备入口。
- 列表和场景都提供战前部署。当 cleared 小于 last_playable 且未过终章时发出 command("deploy_preview", unit_id)。不扣点、不推进战役。预览画面归主控，正式支援对白归支援模块。
- 对照从序章逐章运行至 19 章，无悬赏、无额外奖励。基线 28700 金、39 普通矿、6 稀有矿。第 4 章后每周期最多买 1 普通矿，固定 500 金，全部购入后 22200 金、52 普通矿、6 稀有矿。共用周期与重开不补货。
- 全修显示实得耐久。应急修理全军每期一次，缺至少 5 点时按全修单价向上取整修 5 点，不付矿。2000 金基价、25 上限、零耐久时应急花 200 金，随后全修 800 金及 1 稀有矿。直接全修 1000 金及 1 稀有矿。借用品不可修。限购记录为 camp.stock 的 @ore、@patch。
- 商人每期从已到供应章节的稀有商队货物中指定一件减 100 金，再算芙蕾雅折扣。保留章节、收藏和每期一件门槛，图鉴、商人共用价格与库存，卖回不补货。未增加目录数量。
- 窗口验看 list、grounds、talk、featured、early 五张截图。专项预期无头 64 项、窗口 69 项，触控输出 M16_TOUCH_OK。完整导出和战役整合由主控执行。
