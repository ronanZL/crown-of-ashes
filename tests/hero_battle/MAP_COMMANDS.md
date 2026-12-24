# 个人地图觉醒接线

`map_commands.gd` 不预载 Match。以下片段由主控放在 Match 对应入口。个人战斗阶段、读档和交战结算仍按同目录 README 处理。

## 战斗行囊

```gdscript
const MapCommands = preload("res://personal/map_commands.gd")

# field_kit 取得 options 后，在返回按钮前插入。
var star := MapCommands.entry(self)
if not star.is_empty():
    options.insert(options.size()-1,star)

# await ask 后先恢复 mode = prior，再分流，放在普通物品的 record_action 之前。
if answer == "personal":
    await MapCommands.choose(self)
    return
```

`entry` 返回空字典或带 id、text、impact、reason 的行囊条目。限制为当代、我方、出战本人，21 仅走攻击后入口。选项每页至多 8 项，Esc、B 或返回均不扣除次数。S 按顺序选二至四人，同一人可再次选择移除，含本人。13 按双方地形资格校验，换位成功后模块已调用 `await session.finish_unit()`。其余主动保留 selected 或 moved、已走格数和攻击机会。成功时模块已记录行动快照，主控不要重复记录。

16 首次存取成功消耗觉醒，本次行动内可再次进入。每次确认只转移一件，沿用 Ledger 的物资和武器存取规则，武器须符合职业与熟练度。只操作出战单位的四格 bag 与 company.camp 的 inventory、spares。借用品和专属绑定物品不能通过此入口转移。结束行动后由 Battle.end_action 清除 remote。使用 entry 可正确显示同一行动内的再次进入资格。

## 交战和阶段

```gdscript
# 我方主动交战已完成 Arts.commit，仍保留 selected，尚未调用 end_action。
await MapCommands.after_attack(self)
# 若另有普通再移动，先检查 Battle.read(selected).get("post_move",0) == 0。
await finish_unit()

# 每次阵营开始，在 Battle.phase 更新次数后同步临时地形。
Q.Battle.phase(army,team,phase_id,natural_ids)
MapCommands.sync_terrain(self)
```

21 只在实际主动攻击、存活、未行动结束且未再移动时弹出。按两点移动预算与 move_limit 取低，复用 board_script.reachable、session.travel。取消或无合法落点时保留次数，成功时沿用攻击前快照，恢复攻击前已走格数，不调用 finish_unit。普通再移动若先执行，应写正数 post_move 以阻止叠加。

19 暂按三格内非事件平地选择，允许生成在单位脚下。选择时将 [x,y] 加入 campaign.flags.pair_forests，同时用 personal_forest 标记本模块新增的那一项，调用 session.update_terrain()。三轮后 sync_terrain 只移除这一项并重建。读档、回溯仍由主控按已恢复的 flags 调用 update_terrain()。若双人技在同一格另造永久森林，请保留重复坐标或移除该格的 personal_forest 归属标记。

## 自由意志与寻路

主控若未在 Movement.cost 接入 command_c，则在选人、悬停和行走的寻路调用中使用下列视图。只给寻路使用，战斗预测和地图显示继续用原始 rows。

```gdscript
moves = board_script.reachable(selected,army,MapCommands.movement_rows(selected,rows))
var route: Array = board_script.path_to(u,dest,army,MapCommands.movement_rows(u,rows))
```

该视图只将现有森林的费用降至平地，保留墙、水面和碰撞限制。当前工作树的 board 没有控制区判定，主控若加入控制区需按 Battle.read(u).get("command_c",false) 跳过。若主控已在移动层处理 C，直接用原始 rows 即可。

## 独立验证

在仓库根目录执行下列命令。测试使用真实名册、移动、仓库和个人规则，异步会话夹具模拟选择、行动结束、地形重建和动画，不读写玩家存档。未覆盖整包 HUD、真实输入、战役回溯界面或导出。

```powershell
$g = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $g --headless --path game --import
& $g --headless --path game --script ../tests/hero_battle/test_map_commands.gd
& $g --headless --path game --script ../tests/hero_battle/test_hero_battle.gd
& $g --headless --path game --script ../tests/personal/test_personal.gd
```
