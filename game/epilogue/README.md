# 战后回顾

加载 `res://epilogue/panel.gd`，实例作为 1280×720 独占 Control 添加到根界面。接入 closed() 和 new_cycle(data: Dictionary)，打开时主控停用战场输入，调用 open(members, camp, flags)。只读快照，模块不操作磁盘、不改战役、不播音频。隐藏或关闭后停止响应。重新 open 从本次结局开始，可浏览本周目以外已解锁的后日谈。

## 状态约定

- flags.route 取 A、B、C、S。路线合法性在议会判定，结局页不重复检查隐藏线前置。缺省 A。可选 flags.route_9、reputation 和 optional_done_101 至 optional_done_108 用于本周目的军团战报。
- members 用正式角色整数 ID 为键。可传含阵亡者的完整名册。字段 role、level、joined_chapter、kills、death_place、relic 按提供内容展示。姓名与关系 ID 对应 docs/roster.md、docs/relationships.md，个人任务对应 docs/personal.md。主角默认出现，未招募者没有个人页。成员 22 和 23 的互斥由主控在组队时保证。
- XX 为补零 ID。joined_XX 为真且缺席名册者缺省失联。dead_XX、roland_sacrificed 或成员 dead 表示死亡，纯 hp 归零不判死。missing_XX、enemy_XX、broken_XX、left_XX、injured_XX、wounded_XX 可标明状态。可统一传 flags.status_XX 或单位 ending_status，支持 alive、hurt、dead、missing、enemy、left、retired、prison、exile、rebel。死亡优先，失联者不入纪念墙。death_place_XX、mourned_XX 可覆盖地点或表示已完成悼念。个人任务完成取 personal_XX、quest_XX 或单位 personal_done。
- B 线莉赛特由 lisette_fate 标为 prison、exile 或 dead，缺省反抗。罗兰可传 roland_retired。若 kept_emergency_power 为真，主角与罗兰至少 A 且 purge_stopped 为真时隐退，否则叛离。其它离队以实际记录为准。A 线莉赛特隐退可传 status_18 为 retired。
- camp.ending_pairs 为含 a、b、rank、path 的字典数组。接受 C、B、A、A★、S，A*、A+、A☆ 也按 A★ 读取。34 组恋爱候选允许 S 或友情 A★，41 组专属和 2 组特殊关系允许 A★，另 41 组普通支援只参与追忆。每人至多一组 S、两组 A★，按两人 ID 排序去重，双向重复只记一次。已故对象保留关系占位。确认恋爱用 S，友情用 A★。S 的 unmarried 或 distance 表示不婚或异地，broken、enemy 或 flags.broken_01_03 表示决裂，键内 ID 从小到大。角色初见未成年时婚礼推迟至双方成年。
- 由 Book.new().build(members,camp,flags) 生成条目与计数。界面另插入本周目战报。S 和 A★ 数字统计已建立的关系，包含悼念或失散的组合。死亡追忆依次寻找在世伴侣、亲人、A★、最高支援者及军团记录。遗物和信物仅在文案中记录，不生成装备或写入库存。

## 继承与防重复

主控须在终战正式结算后给 camp.clear_id 一个可持久化的唯一周目标识，同一次通关回看必须使用原值。缺少时按路线去重，同线重通不会多得积分。每次 open 前把最新永久图鉴传入 camp.legacy，勿从旧战役槽倒灌积分。camp.unlocks 可带本次新增的 stories、music、supports、lore、epilogues 字符串 ID 数组。图鉴还保存文本 pages、通关标记 claims 和积分 points。不会传递名册、等级、属性、库存、战损或剧情决定。

- open 后 panel.legacy 为合并本次结局与奖励的纯值快照。普通关闭仅发 closed()，主控应在终战提交时保存该快照，也可在未创建 UI 时使用 Cycle.collect(book,camp)。同一 clear_id 重放不重复得分。
- 经两步确认发出 new_cycle(data)，不再发 closed。data.legacy 为扣费后图鉴，data.bonuses 为新周目的一次性开局配置。主控应把扣费和开局提交为同一事务，失败保留旧档，成功后为新战役另分配 clear_id。不要在收到该信号后用面板中未扣费的 legacy 覆盖结果。
- 原型积分每次通关 3 点。额外起始金 500 消耗 1 点，字段 start_gold_bonus。战斗经验 125% 消耗 2 点，字段 xp_percent。均默认关闭，空配置沿用主控默认值。主控负责实际增加起始金和套用经验倍率。未添加无实现的提前入队、转职或难度入口。

## 操作和测试

上下、滚轮或左摇杆翻页，左右或肩键跳到相邻组。回车或 A 进入下一页，Tab 或 Y 开启继承菜单，Esc、B 或鼠标右键返回。鼠标可直接点击目录、正文、按钮。新周目二次确认默认焦点在返回调整。

在仓库根目录用 Godot 4.8 执行以下参数。测试使用内存夹具，窗口截图留在 tests/epilogue，未写入玩家存档。

```
--headless --path game --import
--headless --path game --script ../tests/epilogue/matrix.gd
--headless --path game --script ../tests/epilogue/view.gd
--rendering-method gl_compatibility --path game --script ../tests/epilogue/view.gd
```

矩阵逐对检查四线、普通上限、友情、婚约、逆序去重、生死、9A/9B 名册与单人任务、无隐藏角色 S、战损和周目往返。视口用例检查键盘、模拟手柄、鼠标、隐藏状态、确认和历史回顾。实际战役存档事务、新游戏参数接入和实体手柄由主控联调。
