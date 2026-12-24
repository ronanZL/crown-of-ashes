# M16 战前部署复现

从工作树根目录打开独立 PowerShell。以下命令将用户目录、日志和截图放入本次临时目录，关闭该终端即可恢复原环境。

```powershell
$base = Join-Path $env:TEMP ("coa-deploy-" + [guid]::NewGuid())
$env:APPDATA = Join-Path $base 'roam'
$env:LOCALAPPDATA = Join-Path $base 'local'
New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
$god = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
function Invoke-DeploymentCheck([string]$name, [string[]]$options) {
    $log = Join-Path $base ($name + '.log')
    & $god --path game @options *> $log
    if ($LASTEXITCODE -ne 0 -or (Select-String -Path $log -Pattern 'ERROR:|SCRIPT ERROR')) {
        throw "检查失败 $log"
    }
    Get-Content $log -Encoding utf8 -Tail 3
}
Invoke-DeploymentCheck 'import' @('--headless','--import')
foreach ($case in @('m16_deploy/check','camp/state','company_roster/test_roster','m15_forge/check','m15_growth/check')) {
    Invoke-DeploymentCheck ($case.Replace('/','-')) @('--headless','--script',"../tests/$case.gd")
}
Invoke-DeploymentCheck 'window' @('--script','../tests/m16_deploy/check.gd','--','--shots')
Get-ChildItem $env:APPDATA -Recurse -Filter '*.png'
```

专项使用内存战役及真实章节脚本。检查第 1 至 19 章和终局各路线，覆盖预览无副作用、固定人物、死亡禁用、历史与议会只读、装备来源、跨章编队、异常方案回退、七塔分区及键鼠触屏手柄输入事件。无窗口预期 84 项检查，窗口另存 bridge、history、towers 三张图，合计 87 项。检查截图中据点、目标、队列编号、历史固定标识与敌军第二页。触屏和手柄事件由测试注入。

## 主控接入

- 将 `preload("res://deployment/panel.gd").new()` 添加到 1280 × 720 的界面层，初始隐藏。营地按钮切到独立模式，暂停大地图和营地输入，调用 `panel.open(game)`。连接 `panel.closed(note: String)` 到 `return_camp`。换装、行囊及特技在返回整备后操作。
- 在 `run.begin` 的 `Growth.carry` 之后、初始快照前调用 `Deploy.apply(self,army)`，其中 `Deploy` 为上述脚本预加载。不要在恢复存档或回溯时重新套用。预览克隆战役时先移除副本的部署方案，再执行真实开局，保留原始出击格用于校验。
- 键盘方向键或手柄十字键左右切队、上下选人，Enter 或 A 依次选择两名自由位，Tab 或 Start 聚焦底栏，左右选择功能，Esc 或 B 取消选择或返回。鼠标、触屏可直接点地图、名单、页签和按钮。Q/E 或肩键翻页。
- “存为常用”立即保存 `company.camp.deployment_preset`，只含自由角色 ID 的相对次序。“读取常用”只重排本章共同自由位。“确认部署”写 `company.camp.deployment`，含地图、路线、实际人员原位、固定名单与目标顺序。未确认的调整随返回丢弃。换人、地图变更或方案损坏时保留原位。第 18S 章同步维护 `tower_zone`，其余章节仅改变出击坐标。
- 主线整合后再从营地部署并出征，核对首回合、重试和读档的站位一致，检查委托不采用主线方案。
