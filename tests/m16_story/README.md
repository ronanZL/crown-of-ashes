# M16 剧情与关系对白

## 主控接入

HUD 预加载 `const Story = preload("res://direction/story.gd")`，在 `draw_page()` 的 dialogue 分支调用 `Story.draw(self,view,elapsed)` 后返回。elapsed 是连续秒数，主控在对话中累计并重绘。沿用 M15 的 1280×720 坐标、字体、按钮、焦点与提示条。页码在 x=132 至 240，y=590 至 642 的 x=250 至 740 可放历史、自动和已读控件。绘制代码不创建节点、不接管输入。减弱动效读取 view.reduced。

沿用 view.chapter、title、location、brief、opening、flags、turn、page（如 `2 / 4`）、speech。speech 必含 speaker、text，可指定 left、right（角色名，空串表示离场）和 mood（neutral、tense、smile、grief、angry、resolve）。序章按页切换火场，第二章按 bridge_cut 切换桥面。五幅物件特写按章节和台词关键词触发。后续章节共用场景，部分次要角色共用职业造型，未收录的新角色用旅人造型。

```gdscript
const Relations = preload("res://direction/relations.gd")
var lines := Relations.lines("wounded",3,1,campaign.flags)
# 每行可直接作为 view.speech，保留 left、right、mood。
```

`supports(a:int,b:int) -> bool` 判断是否有组合剧本。静态 `lines(event:String,a:int,b:int,flags:Dictionary={}) -> Array[Dictionary]` 使用角色编号，返回全新数组。战前 before、协攻 assist、章后 after 按剧本顺序各两句。重伤 wounded 由 b 呼唤、a 回答。死亡 death 仅 b 悼念 a，允许已写入 a 的 dead_XX 标记。choice 在选择落定后传入对应 flags。未知事件、未覆盖组合、未决选择、发言者已死均返回空数组。主控负责筛选实际在场角色、触发时机、去重及存读档，接口不修改战斗或关系状态。

覆盖 1–3、2–3、1–6、4–5、7–8、1–10、1–18、1–21、13–20、1–25、8–9。choice 另有以下分支。

| 组合 | 标记 | 取值 |
| --- | --- | --- |
| 1–3 | civilian_saved | true / false，若未营救时原标记缺省，可在结算后向临时副本显式传 false |
| 1–6 | bridge_cut | true / false |
| 8–9 | council_expanded | true / false |
| 1–21 | canyon_order | truce / pursue |
| 1–25 | marshal_fate | trial / exchange |

## 复现

仓库根目录使用新的 PowerShell 会话。图集已提交，无需 Python。若要重绘，在导入前用 Python 3.12 和 Pillow 运行 `python -B tests/m16_story/sprites.py`。它复用仓库 tools/art/portraits/bake.py 的人物绘制函数并替换眼睑绘制段，依赖该脚本的源代码结构。场景与物件由同一生成脚本逐像素绘制。

```powershell
$base = Join-Path $env:TEMP ("coa-story-" + [guid]::NewGuid())
$env:APPDATA = "$base\app"
$env:LOCALAPPDATA = "$base\local"
$env:TEMP = "$base\tmp"
$env:TMP = $env:TEMP
New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA,$env:TEMP | Out-Null
$godot = "D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"
function Invoke-StoryCheck($name,$arguments) {
    $log = "$base\$name.log"
    & $godot @arguments *> $log
    if ($LASTEXITCODE -ne 0 -or (Select-String -Path $log -Pattern 'ERROR|_FAIL')) { throw $log }
    Get-Content $log -Encoding UTF8 -Tail 4
}
Invoke-StoryCheck import @('--headless','--path','game','--import')
Invoke-StoryCheck story @('--headless','--path','game','--script','../tests/m16_story/check.gd')
Invoke-StoryCheck window @('--path','game','--audio-driver','Dummy','--script','../tests/m16_story/check.gd','--','--shots')
foreach ($case in 'portraits/verify','bonds/test_bonds','bonds/test_duos','bonds/test_panel','m15_director/check') {
    Invoke-StoryCheck ($case.Replace('/','-')) @('--headless','--path','game','--script',"../tests/$case.gd")
}
Invoke-StoryCheck oldStory @('--headless','--fixed-fps','60','--path','game','--script','../tests/integration/m15_story.gd')
```

专项以 M16_STORY_PASS 为准。测试用 HUD 子类替换绘制分支，逐页读取主线和分支，模拟鼠标点击原按钮。实窗另比对眨眼、呼吸及减弱动效，截图在日志给出的隔离 user:// 下。M15 旧剧情回归最多等待 650 帧，不限帧的 headless 运行曾在演出完成前耗尽帧数，固定 60 FPS 后得到 M15_STORY_OK。
