# M17-C 命中与防守抽帧

在仓库根目录用独立 PowerShell 进程执行。将导入和脚本测试分开运行，避免编辑器与 SceneTree 同时退出时报告 RID 泄漏。

```powershell
$env:APPDATA = Join-Path $env:TEMP "coa-m17-impact-$PID"
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
function Invoke-ReactionTest($name,$options) {
    $log = Join-Path $env:APPDATA "$name.log"
    & $godot --path game --audio-driver Dummy @options *> $log
    $exit = $LASTEXITCODE
    if ($exit -ne 0 -or (Select-String -Path $log -Pattern 'ERROR:')) { throw "$log exit $exit" }
    Get-Content $log -Tail 3
}
Invoke-ReactionTest import @('--headless','--import')
Invoke-ReactionTest headless @('--headless','--script','../tests/m17_reactions/check.gd')
Invoke-ReactionTest window @('--windowed','--script','../tests/m17_reactions/check.gd')
```

两次脚本均应打印 M17_REACTIONS_OK 和截图目录。20 组事件各采样 101 个时点，检查动作、峰值、回位、减弱晃动与只读性。实窗按左右朝向交替排列，保存 impact-页码-相位百分数.png，47 为接触，56 为随动，78 为收势或击倒，48 为减弱晃动。第 0 页依次为剑枪斧弓拳魔杖龙，第 1 页为招架、格挡、重甲、三级暴击、三种闪避与协防，第 2 页为步行击倒、骑乘退场、拳击招架和避杖。只抽样现有骨架，不覆盖所有兵种与坐骑。

## 接线

在 duel.gd 预加载 res://battle/duel/reactions.gd。防守分支示例基于 b276f73，保留 idle 呼吸相位。offset 已是画面像素，横向只镜像一次。下例直接移动根节点，若新骨架自行消费位移，避免再叠加 stagger。

```gdscript
var state := Reactions.sample(event,victim,beat,t,knocked_down,reduced)
pose = state.pose
if pose != "idle":
    phase = state.phase
recoil = state.offset*Vector2(d,1)
pos += recoil
```

在原 effects 武器光效与未命中划线位置调用 Reactions.draw(self,event,victim,beat,t,point,d,knocked_down,reduced)。point 已是含震屏的实际接触点，旧版测试使用 hit_pos + shake - Vector2(22*d,0)。保留原有数字、弹道与协防提示。down 由主控传入，步行与骑乘分别以 fall 和 retreat 复用 defeat 淡出。duck、lean、step 共用 dodge 骨架，通过时机、位移和风线区分。减弱模式缩小位移，去除跳步高度和粒子。
