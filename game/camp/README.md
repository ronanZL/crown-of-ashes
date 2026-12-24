# 北境章间整备

在 1280×720 的根界面挂载 preload("res://camp/hub.gd").new()，连接 command(key, unit_id)，禁用原 HUD 和战场输入。每章胜利写回当代军团后调用 open(cleared, company.members, company.camp, company.choices, make)。第 3 章必须传恢复后的当代成员。打开外层页面时 hide()，原页继续时 show()，重建或读档可重新 open()。

- depart 进入 cleared + 1。last_playable 默认 4，接通第 5 章后可在 open 前改为 5。要塞、训练场、市集、修道院在地图上可用鼠标选择，方向键和左摇杆依菜单顺序轮选。
- save 打开存档。skills 打开 unit_id 对应的特技页。menu 返回主菜单。除 skills 外其余事件无需使用 unit_id。
- 第 3 章后自动加入 31，在难民营邀请 07，检查成员和 joined_XX、dead_XX、refused_XX。第 4 章战场最后一次应征由关卡模块处理。补招诺埃尔提升至至少 3 级。
- 下一章请按 camp.order 的整数 ID 顺序选人并保留关卡强制位。旧版 Company.party() 会按 ID 排序。保持武器和进度字段，战斗临时字段由主控清除。

## 数据归属

camp 为可保存的纯值字典。初始 gold 1500，ore 0。每次胜利都应调用 open，包括第 2 章，按 settled 最高已结算章防重。第 1、2、4 章各发 1200 金和 3 普通矿，参战者恢复向上取整的 30% 耐久。主控无需重复结算。请在当代战后传 camp.deployed 整数 ID 数组，缺省按全体候选计算。第 3 章无军饷。cycle 记录整备周期，ap 每期刷新为 3，第 2 章后沿用上期，回到当代后刷新。sessions 记录每人训练次数，activities 按项目和有序 ID 对记已完成活动，bonds 记录支援增量，journal 记录军饷、招募和活动。

inventory 为字符串到数量，potion、key、torch、sword、lance、axe、bow 对应药、钥匙、火把、铁剑、铁枪、铁斧、铁弓。基础药在编队页恢复 10 生命，不能复活。钥匙与火把仅备货，战场使用由关卡接入。库存新武器可售，换下的武器保留于 camp.spares，按 owner 限本人取回。单位沿用 weapon、kind、mt、hit、wt、crit、durability、max_durability，新增 forge、price（缺省 400）、proficiency（按 kind 记熟练）。+1 增 1 威力，+2 增 5 命中和 5 耐久上限。

请传 camp.seed_value 与战役成长种子一致，缺省 0。训练跨级和补招调用现有 Growth._grow(unit, seed_value, changes)，并行名册合入时需核对这个内部签名。独立 M2 未包含的早期角色按 stats 的个人和初职成长回退。训练采用当前装备武器，支援只记增量，后续支援系统负责关系升级。未接入悬赏战、后期职业或高级锻造。

## 独立回归

在仓库根目录用 Godot 4.8 运行以下参数。窗口用例截图保存在 tests/camp 下。所有夹具仅在内存中建立。

```
--headless --path game --import
--headless --path game --script ../tests/camp/state.gd
--headless --path game --script ../tests/camp/view.gd
--rendering-method gl_compatibility --path game --script ../tests/camp/view.gd
```
