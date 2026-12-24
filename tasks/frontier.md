# M3–M4 并行工作契约

这是《灰烬王冠》M3–M4 并行开发任务。先读 AGENTS.md、tasks/frontier.md 共享契约和对应设计文档。在独立 Orca 子工作树中实现，主控已授权所列的模块目录。只在本地分支提交，包含 .gd.uid、资源 .import，不改其他模块、不推送、不接触真实玩家存档、不加入音频。禁止占位实现和伪造验证。按项目静态类型 GDScript 和中文界面风格。独立用本地 Godot 4.8 --headless --path game --import，再用 --headless --path game --script ../tests/你的目录/测试.gd 验证退出码及 ERROR，使用隔离测试数据。不得依赖其他工作树尚未合入的代码，接口处用测试夹具。自主处理范围内常规决策。报告接口、测试证据、已知缺口和本地提交哈希。主控负责场景接入、战役流程、存档、控制器、最终整合、联调及导出。

## 共用约定

- 基线为 M2 与本轮共用契约。里程碑见 [路线图](../docs/roadmap.md)。现有 M1 试炼和演武场保留，战役进度不得写入试炼。完成一个模块后由主控交叉验证。
- 地图以 game/core/contracts/frontier.gd 的数组和坐标为准，20×15 格，每格 32 像素。第 2 章提前断桥时仅将上桥 (8,4)、(9,4) 都变成 r，保留下桥。第三章 CART 至 DEPOT，第四章守 CITADEL。画面基准 1280×720，地图区域位置、缩放由主控计算。
- 单位键与 Trial.roster 一致。正式角色整数 ID 1–34，临时盟友 41–99，敌军 101 以上，各图不重号。字段 level、xp、rank、mag、res、flying、durability、max_durability，后两者为整数。缺省无耐久字段的旧单位须兼容。新角色构造 make.call(id:int,pos:Vector2i) -> Dictionary，hero_06–hero_34 精灵按 ID 补零。武器 kind 取 sword、lance、axe、bow、fist、magic、staff、dragon。专用字段用精确键名，特技常驻字段集中在 unit.arts，战斗临时字段在 unit.battle。无第三方引用或对象进入存档。
- 所有选择和进度使用纯值 flags，角色加入时设 flags["joined_%02d" % id] = true。已故与明确拒绝使用 dead_07、refused_07 等。是否允许补救还要检查队伍，禁止重复加入。第 3 章独立视角，薇洛妮卡临时领队 ID 21，暂不加入当代军团。主控保管当代名册并在切回时恢复。军团数据使用 Company.members（整数 ID 到单位字典）、Company.camp（含 gold、ap、order、inventory 等）、Company.choices。第 3 章后据点整备补救诺埃尔并加入莉蒂亚，第四章尚未入队时提供最后应征。关卡模块须能在无据点夹具下独立验证。
- 主控接管 game/campaign、game/scenes、game/ui、game/ai、game/memory、game/assets/pixel_art.gd、game/battle、tools/dev.py 与整包。主控以事件实际 source/target 查找交战双方和援手，结算只运行一次。旧档缺失数据以兼容缺省值迁入。不得仅凭模块单测宣布可玩版本完成。

## frontier-story

实现第 2、3、4 章可玩剧情和战局事件，交付 game/content/frontier/operations.gd、同目录辅助文件和 tests/operations/。读 story、encounters、recruitment、battle 及共享地图。每关有独立敌军配置、战术目标、引子、结尾与地标事件，能实际赢、输并覆盖补救。第二章在桥头选择提前断桥或坚持营救，有随回合推进的难民、可观察的护送结果和信望影响，埃里克主线入队、访问难民队招诺埃尔、与亚修对话。第三章由薇洛妮卡带临时队伍护送可受威胁的粮车，记录 Q224 各选择，粮车受损按剧情保留后果。第四章奥菲莉娅、赫克托入队，保住据点完整八轮，分批增援，漏招诺埃尔者最后应征，包含维克托的政治选择和后果。玩家队伍来自传入的 party 与 make，按可用部署位挑选，留守者由主控保管。不改主控、地图库或其他模块。

入口静态 chapter(index:int, party:Array, flags:Dictionary, make:Callable) -> Dictionary，返回与 Chapters.chapter 同名键，并有 brief:String（16 字内常驻目标）、location:String、lead:int。静态 event(index:int, phase:String, actor:Dictionary, army:Array, flags:Dictionary, turn:int, make:Callable, answer:String="") -> Dictionary。phase 取 action（各单位行动结束），round（敌军全部行动完），choice（回复），enter（首次开场）。结果须含 result（空串、victory 或 defeat）、message:String、choices:Array（每项 {id:String,text:String,impact:String}，无则空）。choice 参数 answer 为 id，必须能依据 flags 从存档恢复。可原地改当前 army 和 flags，招募及增援直接追加，不能在重入或读档时重复。静态 markers(index:int,flags:Dictionary) -> Dictionary，rows(index:int,flags:Dictionary) -> Array，enemy_goal(index:int,u:Dictionary,flags:Dictionary,turn:int) -> Vector2i，无指定攻击点返回 (-1,-1)。用静态地标和事件表现车队，不新增第三阵营。测试用已有 Trial 数据造 make 适配，不依赖其他工人的产物。报告补救与跨章 flags 字段及可达的胜败操作路线。

## frontier-skills

实现 M3–M4 的战技、被动特技和协同攻击规则，交付 game/skills/arts.gd 与同目录辅助模块、game/core/combat/combat.gd、tests/arts/。读 skills、support、personal-skills、encounters Q275 及 battle。按实际机制做 60–80 个有名称、条件、描述和确切效果的不同特技，列明可在第 2 章使用的首批 30–40 个。不要以数值等级变体凑数。以可实际选择装备、可验证效果为准。至少包括罗兰与艾琳娜初始 B 协攻，攻击后反击前、援手真实射程、生存与次数、费用与关闭，主动战技不得误追击，法术走魔攻魔防。复用同一推演与执行规则，禁止预览写入和消费 RNG。原有 Combat.preview/resolve 老签名和 M1 试炼无特技时保持兼容，战役扩展通过 Arts 接入。主控负责显示和写入伤害。

Arts 静态接口 prepare(army:Array,chapter:int) -> void 初次进入战斗及新招募时幂等配置；reset_phase(army:Array,team:int) -> void；options(u:Dictionary,chapter:int) -> Array 返回可查看的全部选项 {id:String,name:String,description:String,active:bool,equipped:bool,reason:String}，reason 为空才可切换；toggle(u:Dictionary,id:String,chapter:int) -> String；actions(u:Dictionary) -> Array 返回已装主动战技 {id,name,description,reason}。preview(a:Dictionary,d:Dictionary,rows:Array,army:Array,art_id:String="",assist:bool=true) -> Dictionary 保持原 attacker/defender 字段，增加 note:String 说明费用、协攻及效果，非法返回 {}。resolve(a:Dictionary,d:Dictionary,rows:Array,army:Array,rng:RandomNumberGenerator,art_id:String="",assist:bool=true) -> Array，输出既有战斗事件格式，援手使用真实 source ID 和 assist=true。commit(army:Array,events:Array) -> void 在实际 HP 扣除后一次性应用费用、协攻计数与状态。约定战技选择在普通武器射程内，额外射程需另提供 range_for(u:Dictionary,art_id:String) -> Vector2i。文档说明主动技、治疗、移动距离等额外输入和状态字段。独立验证预测执行一致、可重放、反击前协攻、多段中断、资源与每项已实现效果。

## frontier-camp

实现 M4 可交互章间整备、据点与世界地图，预铺 M5。只写 game/camp/ 与 tests/camp/。依据 docs/camp.md、recruitment、GDD，交付有原创像素风地图、可导航节点、编队、物资、训练、商店、修理、锻造和纪事的实际操作页。按章节限制设施，第四章后可在据点和地图间往返，有可使用的训练或委托和可见的后续主线入口。整备点同一周期不重复发，金币库存与升级真实生效，禁止负余额和重复领奖。第 3 章后回到当代军团，加入莉蒂亚，漏招诺埃尔者可在难民营补救。商店先覆盖当前战役常用物资，支持后续扩容。界面避免展示未实现或假装可点的操作。

入口 game/camp/hub.gd extends Control，主控把它作为独占模态层挂到根节点，主控禁用旧 HUD 和输入。实例 open(cleared:int, members:Dictionary, camp:Dictionary, flags:Dictionary, make:Callable) -> void；members 用 int ID 索引，直接修改传入的数据。发出 signal command(key:String,unit_id:int)，key 为 depart（去下一关）、save（存储）、skills（所选成员特技）、menu（退回菜单）。第四章通关仍允许访问已开放据点，未整合第 5 章时不要伪造开战，用可设置的 var last_playable := 4。恢复页面不得重发奖励。键鼠、通用手柄按 ui/navigation.gd 的 A/B 确认返回、方向键和左摇杆，必须在不可见时停止处理。用 camp.order 存部署 ID 顺序。对应 Ui 提供独立状态测试、视口模拟输入和 Compatibility 窗口截图核验。报告资源字段、事件与界面接入方式。

## frontier-cast

建立正式军团的 34 人单一数据源、出场模板及成长，交付 game/progression/ 下代码与数据、tests/company_roster/，可加 tools/roster/ 离线校验脚本。核对 docs/roster、stats、progression、equipment、encounters 的职业、名册、个人增长与上限修正。入口 game/progression/roster.gd 静态 make(id:int, pos:Vector2i) -> Dictionary，合法 ID 1–34 返回每次独立的 Trial 单位结构并增加 level、xp、rank、mag、res、flying、durability、max_durability，非法 ID 返回 {}。保留前五人原有武器、字段与 sprite，其他 sprite 用 hero_06 至 hero_34，武器 kind 取 sword、lance、axe、bow、fist、magic、staff、dragon，魔法以 magic=true 标记，杖角色另有可战斗的备用手段。静态 profile(id:int) -> Dictionary 返回可供档案展示的名册信息与成长，明确记录未定参数。不要改地图、作画或改 UI。

扩展 growth.gd 使所有正式 ID 按原规则 prepare/award/carry，保留新章位置、关卡设定与复活策略。兼容已有存档，不向临时角色发永久成长。跨关时保留当代角色已有永久数据、自选技能及预设、耐久、个人进度，清除战斗内瞬时状态。不能把临时效果和行动次数带到下一场。前 5 人既有测试必须仍通过。对照文档逐人核验并测试高阶、空升、满级、确定性及旧档兼容。

## frontier-art

制作第 2–4 章三张原创像素战场及其战斗特写背景、可扩展角色动作图集。限 game/assets/frontier/、tools/art/frontier/、tests/frontier_art/。使用 core/contracts/frontier.gd 的精确行列、地标和阻挡。第 2 章断桥在水边营救，需有完整桥和炸断横桥两种状态，第 3 章北境雪地运粮路，第 4 章旗帜要塞。图层遮挡、明暗和地标可辨，复核 1280×720 实际渲染截图。角色优先 ID 06、07、08、09、21、31、32，按名册外形、职业、武器和坐骑制作不同形象，扩展至 06–34。避免仅换色，须可区分。允许复用本项目已有原创绘图函数，禁止改动其源文件或现有资产。生成资源需可复现，含 .import 和 .uid。

入口 game/assets/frontier/atlas.gd 静态 field(rows:Array) -> Texture2D 未匹配返回 null；backdrop(index:int) -> Texture2D 提供 640×360 侧视交战背景，人物脚底约在 y=276，未匹配返回 null；draw_actor(canvas:CanvasItem,unit:Dictionary,center:Vector2,pose:String,phase:float) -> bool 识别 hero_06 至 hero_34，未识别返回 false，契约与 pixel_art.gd 相同，四种姿势可在战场和特写中使用。按队伍朝向正确绘制。以地图关键格、断桥差异、图集全帧和视觉截图证明覆盖。报告可用 ID 与实际制作限制。

## 主控集成检查

第一章结束可进入第二章，验证上桥断裂后仍能从下桥疏散及两条剧情选择。检查援手先于反击且不会重复扣费。存读与回溯须恢复地图、军团和选择。验证第 3 章临时视角不会污染当代主力，切回后可补招一次。第 4 章需守满八轮且失败可回溯。节点地图与据点可消费、编队、退出并重进，同一周期不重发。通过键鼠及模拟手柄回归和 Windows 整包实际运行，另记录真机验证缺口。
