# 军议联调

在本工作树根目录用 Godot 4.8 控制台版运行以下命令。测试只在内存创建 Run，不调用存档接口。

```powershell
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path game --import
& $godot --headless --path game --script ../tests/politics/test_politics.gd
& $godot --headless --path game --script ../tests/council/test_consequences.gd
& $godot --headless --path game --script ../tests/council/test_council.gd
```

## 主控接线

```gdscript
const Politics = preload("res://campaign/politics.gd")
const Rules = preload("res://content/council/consequences.gd")

# Run.begin 当代主线在 Growth.carry、Gear、Arts 写完战场副本之后，保存 initial 之前
Rules.prepare(chapter,army,flags)

# Run.settle 主线胜利，Gear.finish 和 company.commit_party 之后，不再用旧 army 覆盖 members
var summary := Politics.settle(self,army)

# Match 在整备打开军议和成功返回支线或个人面板时
Politics.sync(campaign)
var options := Politics.offers(campaign)
# 主控另做分页、返回、禁用 reason 非空项与二次确认
var pick := await ask("军团听证","选定议题查看后果。",options)
var outcome := Politics.execute(campaign,pick,false)
if outcome.confirm:
    var answer := await ask("确认命令",outcome.message,[
        {"id":"yes","text":"执行","impact":outcome.message},
        {"id":"no","text":"撤令","impact":"保留现状。"}])
    if answer == "yes":
        outcome = Politics.execute(campaign,pick,true)
```

- 主线含序章、第一章及第 16 章，死亡单位原位保留 hp=0。不要用 Run.contemporary() 排除前两章。flags.death_mode 取 casual、classic 或 injury。战损写 camp.council_settled，军饷仍用整数 camp.settled。summary 沿用 Rules.settle，战损另写 camp.journal。历史、支线不推进战损。
- 编队检查 Rules.can_deploy(id,flags,selected_ids)，先排除非成员。支线 108 在 hearing_passed 时允许两位共同护送，其余地图在 joint_escort 前禁止同队。主控向支线提供队员时也应过滤休养、拒战，保留 108 的双人例外。
- offers 只读，返回 id、text、impact、reason、confirm。execute 每次重新校验，成功后刷新军团、访客和列表。个人面板需要别名时传 Politics.facts(campaign)，其内部会调用 Run.facts()。请勿在 Run.facts() 内反调。通过军议执行任务可直接记序。独立面板每次完成后调用 sync，避免两个任务都完成才第一次同步。旧档无顺序证据时保留单人任命，不追认共存。
- 归队证据可由事件写入 flags.remedies（已实际执行的补救名数组，仅限当前危机）、missing 和 found（失联与寻回的整数 ID 数组）、rescue18（见 tests/council/consequences.md）。支持报复后新完成「雪线下的灯」并救出至少两批，可核实保护疏散。旧战绩无效。支线 108 直接写 joint_escort，sync 更新支援里程碑。外部独立护送事件可写 escort_complete 后选择复命。
- 支援谈话取在队可出击伙伴中的最高等级。物资进入 camp.inventory，武器实例进入 camp.spares，沿用军械库对无商品编号初始武器的原主限制。专武、绑定装备封存，离队拆符文不扣金币。归队空手者需重新领武器，未领时沿用 Gear.loan。

## 手动复现

1. 11 章后选择辨认军服。峡谷救村，留元帅拘押公审。王都护住证人及档案，公开事实，信望至少 65。调阅缺失批示并安置俘虏。
2. 13 章后按「没有墓碑的人」「仇人的剑」顺序结案，听证后先撤令再批准任命，信望只扣 5。进入支线 108 保护药车至东站并让二人生还，回营检查允许共战。倒序测试须在第二项结案前确认失去共存资格。
3. 另一路线在皇女已入队时支持报复，核对确认名单、装备回库与暂离。两次当代战斗期限内完成疏散、核实补救、面谈归队，检查库存无复制。经典阵亡另查纪念墙和一次性悼念。

自动测试使用真实 Run、Company、Ledger、Gear、Bonds、Quests 与支线 108 事件。第 107 支线使用胜利标记验证时间顺序。未操作 UI、真实存档或整包导出。

## 旧入口回归

本工作树的 tests/council/test_consequences.gd 第 117 行直接在 Company.commit_party 后调用 Rules.settle，104 项中「保留成长，去除扣减」失败。commit_party 已移除 battle，底层无法得知 injury_cost。这里的 Politics.settle 从原始 army 取回扣值，独立测试覆盖同一路径并保留升级。若主控要修复直接调用，可让 losses.gd 在 _restore(unit) 前按需从 deployed[id].battle 复制 injury_cost，已有扣值时不要重复补偿。不要在军饷账本上直接调用底层结算。
