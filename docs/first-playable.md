# 首个可玩版本 · 白榆河渡口

## 里程碑

M0 开发环境和本地基线完成。M1 以一场独立试炼验证战斗，暂不写入剧情存档。M2 制作王都序章与跨关成长，M3 扩展到第 2 章，M4 到第 4 章据点。M1 不承诺后续剧情、职业养成、战术回溯或音频。

**M1 验收**：主菜单能开始、设置和退出。蓝方三人对红方六人，先选蓝方再点蓝格预移动，可撤销，原地也可攻击或待机。点红色敌人打开预测，确认攻击，依次显示伤害、未命中、反击和追击。行动完或手动结束进入敌方，AI 向可达目标推进。敌人全灭胜利，艾德里安倒下失败，结算可重试或回主菜单。测试两种结局、取消、重新挑战、回合切换、真实鼠标点击及 Windows 导出。战斗数据见 game/core/contracts/trial.gd。

**M1.1 试玩修订**　普通攻击默认播放战斗特写。主控将双方 ID 放入 hidden_ids，棋盘暂时隐藏对应精灵，演出层用同一份事件序列展示交战。结束或跳过后只结算一次。菜单、棋盘、预览、确认与结算均可使用键盘或通用手柄操作。[试玩说明](development.md) · [Android 后续要求](presentation.md)

## 共享接口 v1

标准画布 1280×720，固定逻辑格 32px。地图 Node2D 在 (32,36)，由主控设置 scale=Vector2(1.6875,1.6875)，实际占 810×648，每格 54 屏幕像素。地图区域 x=32..841 y=36..683，UI 负责外框和右侧 x=862..1255。原点左上，坐标 Vector2i，0 起。配色深夜蓝 #101b2b、琥珀金 #f2c678、羊皮纸白、青蓝我方、朱红敌军，原创精细像素幻想风。中文用 SystemFont 微软雅黑。场景通过脚本 new() 创建。

Trial.roster() 返回 Array，元素为 Dictionary，键见源码。id 为 int，team 为 0 蓝 1 红。pos 是实际格，预移动时先改 pos，取消由主控还原。hp=0 者保留在数组中，地图、占位和 AI 忽略。Trial.ROWS 为 Array[String]，.草地 f树林 r河流 b桥 =道路 #石墙。树林步兵耗2、骑兵耗3、防+1避+20，水和墙不可行走，普通弓可跨河。其余耗1。无距离超过2的武器。

### combat-core · game/core/combat/combat.gd

RefCounted 静态函数。preview(a: Dictionary, d: Dictionary, rows: Array) -> Dictionary。合法射程按曼哈顿距离。不合法返回 {}。结果 {attacker: side, defender: side}，side={damage:int, hit:int, crit:int, count:int, follow_damage:int, remaining_hp:int}，命中暴击用 0..100 面板整数，count 是理论出手 0/1/2，无法反击时填 0。remaining_hp 是本方预测剩余，按全中无暴击和死亡中断。resolve(a: Dictionary, d: Dictionary, rows: Array, rng: RandomNumberGenerator) -> Array，依序返回 {source:int, target:int, damage:int, hit:bool, crit:bool}，source/target 为 ID，伤害实际扣除量，未命中 0。两函数均不可修改参数中的单位或地图，主控负责实际扣血。仅 resolve 消费 rng。

### battle-map · game/battle/map/board.gd

Node2D，默认局部尺寸 480×384。信号 cell_pressed(cell: Vector2i)，cell_hovered(cell: Vector2i)，hover 离开时 (-1,-1)。仅处理地图内鼠标左键，右键和 Esc 归主控。方法 refresh(view: Dictionary) -> void，set_art(art: RefCounted) -> void，play_move(id: int, path: Array, seconds: float) -> void，play_strike(event: Dictionary, seconds: float) -> void。两种 play 启动非阻塞动画，主控在移动前已改 pos，在打击前已扣血，path 含首尾格。seconds=0 瞬时完成。主控按此总时长等待后续。play_strike 负责展示伤害或闪避、冲击及暴击。
同一脚本静态函数 reachable(unit: Dictionary, units: Array, rows: Array) -> Array 返回含原地的合法停留格；path_to(unit: Dictionary, dest: Vector2i, units: Array, rows: Array) -> Array 最低消耗路径，忽略 mov 上限，供 AI 远距寻路，不可达返回 []。允许穿友军不停留。不可穿敌军。

### game-art · game/assets/pixel_art.gd

RefCounted 实例，不依赖 UI 或地图脚本。方法 draw_field(canvas: CanvasItem, rows: Array) -> void 画完整 480×384 地图，无网格；draw_unit(canvas: CanvasItem, unit: Dictionary, center: Vector2, pose: String, phase: float) -> void 在格中心附近绘制人物，phase 周期 0..1，pose 为 idle/walk/attack/hurt，足部约 center.y+10，留底部 4px 给血条。敌方向左，蓝方向右。血条、选中圈、已行动标记、网格、路径与伤害字样归地图。队伍形色清晰，友军辨识度高。地图 Agent 只在 _draw 中调用这两个方法，未注入 art 时画占位。

### game-ui · game/ui/hud.gd

Control，覆盖 1280×720，地图区 mouse_filter=IGNORE，模态与按钮拦截。信号 action(key: String)，菜单 start/settings 内部处理设置后返回/quit，规则控制的 key 为 start、quit、wait、cancel、attack、end_turn、menu、retry、threat、speed。attack 只用于确认预测攻击，选敌通过地图点击。方法 refresh(view: Dictionary) -> void，菜单或结算不显示正常战斗操作。设置至少支持普通/快速动画和威胁范围，speed 和 threat 发信号让主控切换。直接回菜单与提前结束回合可在 UI 内确认，弹窗拦截地图输入。

### 主控向 UI 和地图发同一份 view

- mode:String，值 menu/idle/selected/moved/preview/busy/victory/defeat。idle 待选择，selected 原地已选择可移动，moved 已移动，两者均可待机或直接点射程内敌军。preview 可攻击或取消，busy 禁止操作。只有 idle/selected/moved 可结束阶段。cancel 每次后退一级。
- units:Array，rows:Array，turn:int 从1起，team:int 当前行动阵营。selected、target、hover 均为单位 Dictionary，无为 {}。hover_cell:Vector2i。preview:Dictionary 如上，无为 {}。
- moves、attacks、danger、path 均为 Array[元素为 Vector2i]。attacks 是选中者当前位置射程格。danger 已按威胁开关过滤，path 为当前悬停预览路径。message:String 最新战斗或引导文案。fast:bool，threat:bool。所有键始终存在。主控负责输入状态和 hover 时刷新，UI 避免每次重建按钮。
