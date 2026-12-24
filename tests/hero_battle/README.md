# M6 个人战斗联调

## 主控调用

```gdscript
const Arts = preload("res://skills/arts.gd")
const Q = preload("res://personal/quests.gd")

# 当代开战、读旧战场、增援。先还原实际出战单位的 personal 与专武槽。
Arts.prepare(army, chapter)
Q.Battle.begin(army, battle_id)

# 每次进入阵营阶段各调用一次。读档、回溯和再行动不重置。
Arts.reset_phase(army, team)
Q.Battle.phase(army, team, turn * 2 + team, natural_ids)

# match.gd 的战技标题改用此方法。专武战技 id 为 relic，不在公共目录。
var title := Arts.art_name(selected, art_id)
var reach := Arts.range_for(selected, art_id)
var forecast := Arts.preview(selected, target, rows, army, art_id, assist)
var events := Arts.resolve(selected, target, rows, army, rng, art_id, assist)
for e: Dictionary in events:
    actors[e.target].hp = maxi(0, actors[e.target].hp - e.damage)
Arts.commit(army, events)

# 处理再移动等动作后才终结。行动中免费指令不调用此方法。
Q.Battle.end_action(selected, waited, moved)
```

- 开战使用稳定且每场唯一的 battle_id。在初始快照前完成 begin、首次阶段刷新、支援绑定。旧档的 arts.awakened、battle.saved、battle.covered 兼容保留。读档保持 army、章节、阶段序号、地形、任务与 rng.state 一致。阵营不是 0、1 交替时请另用递增阶段号。切关清除上一场 battle，普通法术池也需换成本场基础次数。
- 主控把行动前的位置和移动数据写入预览副本对应的单位，实战传同样的实际数据。battle.moved 是已走格数，straight 是直行格数，brush、natural、weather、canto、push_legal 由地图提供。自然格含 f 和万物萌生格。返回事件 push、return_mov 须由主控执行合法位移，仍受再移动上限约束。
- 个人主动沿用 Q.Battle.command 与 use，详见 tests/personal/README.md。21 的折返在 commit 后和 end_action 前判断。治疗、鼓舞、救援、开箱、变身、召唤等地图事件仍由主控在实际动作时调用 Q.Effects.event。个人任务及装备在整备时同步，勿在预测里同步。
- 专武最终战技由 Arts.actions 自动列出，不占槽。无相连掌两段，金雀远射仅三格，赎罪重击按重甲倍率计算，整次付一次耐久。普通拳套在 begin 后启用基础回避，无相在旧接口下也生效。武器重量扣除 gear_bonus.wt 后用于个人技门槛。暗之法器默认暗属性，其他法术按 unit.element、spell、basic、ordinary、advanced、strategic 标签，有限次数用 battle.spell_uses。07 的基础额外次数在 begin 前配置，首次免耗和 08 的击杀返还针对已绑定的单击次数池。战技费用独立。
- 预览 steps 假设全中无暴击、无随机招架或幸运保命，分支概率见 parry_chance、save_chance，剩余生命看 remaining[id]。实战按实际受击者进行 2RN 命中、适用时 1RN 招架、非协攻暴击、必要时幸运保命。未命中不会花掉代承。协防沿用 Combat._guard。shares、recovery、drained、personal_changes、personal_hp 仅供展示或内部提交，不能再扣血或加血。若吸血使单位能承受反击，逐次扣主伤害期间可能暂时为零，必须等 commit 完毕再判阵亡。每次交战一次提交，动画不重复结算。
- 本次覆盖 Arts 单次交战和复用该接口的双人技主攻击。双人技的区域溅射由 duos.gd 分别调用，跨多个独立目标的共享消耗和该模块自行汇总的 remaining 未在这里重构。未接入地图输入、AI、演出和存档。主线界面、整包和导出由主控验证。

## 复现

在仓库根目录运行以下命令。夹具只在内存中操作，不读写玩家存档。

```powershell
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path game --import
& $godot --headless --path game --script ../tests/hero_battle/test_hero_battle.gd
```

用例覆盖 34 人真实名册与同属性夹具的 1、5、15、25、35 级，预测只读、重放、重复提交、三件专武、双光环、代承与觉醒、群星分担、招架与幸运、暗法吸血、有限法术、异常与净化。原有 personal、arts、later_arts、bonds 和双人技套件作为兼容回归。
