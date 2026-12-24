# 支线、挑战和换乘图集

运行时预载 `res://assets/extra/atlas.gd`。本模块只读单位和地图，不负责判断骑乘资格、移动消耗和伤害。

## 场景

- `field(rows: Array, chapter: int) -> Texture2D` 接收等宽非空字符串行，按 32 像素格拼接。支持普通地面 `.`、道路 `=`、林地 `f`、石墙 `#`、河水 `r` 和桥 `b`。河水和石墙格显示阻挡，四向接路、岸线、桥面和宽路接缝随地图内容更新。缓存最近八张纹理。非法地图返回 null。
- `backdrop(chapter: int) -> Texture2D` 返回 640×360 侧景，脚底约在 y=276。两个入口遇到不支持的章节均返回 null。
- 101–108 依次为复仇军战旗、王都证卷、龙墓角骨、试炼村茶馆、废弃医院、齿轮工坊、雪山营地和军团护送。111–116 依次为林地、桥梁、风雪冰脊、灯塔港口、废堡和遗迹。固定装饰只传达环境，实际目标、事件标识和车队进度由主控叠加。

## 换乘

优先调用 `draw_rider(canvas: CanvasItem, unit: Dictionary, center: Vector2, pose: String, phase: float) -> bool`。返回 true 时已绘制三层，返回 false 时交回旧绘制逻辑。只要 mount 是下表精确字符串就绘制，不检查 mounted 或 flying。

| 动作图行 | 坐骑 | mount | 同造型别名 |
| --- | --- | --- | --- |
| 1 | 战马 | horse | charger |
| 2 | 沙原鸵鸟 | ostrich | redwing |
| 3 | 霜原战狼 | wolf | snowwolf |
| 4 | 银角巨鹿 | deer | stag |
| 5 | 铁甲巨犀 | rhino | horn |
| 6 | 飞马 | pegasus | sky |
| 7 | 飞龙 | wyvern | drake |
| 8 | 狮鹫 | griffin | talon |

按 sprite 识别前五人和 hero_01 至 hero_34，再按 id 1–34 识别。其余使用两队通用骑手。武器看单位顶层 kind，按剑、枪、斧、弓、拳、魔法、杖、龙石依次使用 sword、lance、axe、bow、fist、magic、staff、dragon。缺省或未知武器画枪。队伍 0 向右，其余向左，调用方无需镜像。坐骑别名共享造型，武器按类别表现，不区分具体装备品质。飞龙为赤鳞造型。

每帧 48×40 含留边，脚底约在中心下方 11 像素。单格内按中心定位，翼尖、角和长兵器可跨出本格。使用最近邻过滤，侧景角色四倍绘制时中心 y=232。idle、walk、attack、hurt 各 2、4、4、2 帧，phase 取 0–1。三层共用时间和锚点。

## 复核

仓库根目录使用 Python 3.12、Pillow 13.0.0 与 Godot 4.8。离线生成器只读引用项目原有的 atlas_world 和 frontier 绘图函数。运行时使用本目录对应的独立资源，terrain.png 保留 Image 导入方式。

```powershell
python tools/art/extra/generate.py
Get-FileHash game/assets/extra/*.png
$godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path game --import
& $godot --headless --path game --script ../tests/extra/verify.gd
& $godot --path game --script ../tests/extra/verify.gd
```

测试用第 2 章改造的地图夹具，核验 4200 格、断桥及回溯、624 个分层帧和 768 个骑乘组合帧。窗口模式在 captures 下输出 14 张 1280×720 对照图和两张总览。actions.png 按表中顺序列出八种坐骑各 12 帧，weapons.png 按武器顺序列出 64 对镜像，逐像素检查别名和队伍方向。站位和装备组合只用于复核绘图。
