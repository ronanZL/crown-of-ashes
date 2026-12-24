# Windows 开发环境

[首页](../README.md) · [工程计划](TDD.md)

## M1.2 白榆河渡口

主菜单「演武场」可任选一种武器，自动播放一次普通命中和一次暴击。返回后可重复观看。按 Esc / B 或点击「跳过」提前结束。试映使用独立样例，拳套目前只在此展示。实战看到的是实际判定，进入交战和退出时才发生地图转场。设置的「减少镜头晃动」可关掉地图推近和震屏。

双击「启动游戏.bat」或解压 Windows 包并运行 CrownOfAshes.exe。在菜单中点「开始游戏」。设置可切换战斗特写或地图演出、动画速度和威胁范围，设置只在此次运行中生效。旧程序请关闭后从 dev 工作区重启。

- 蓝方三人先行动，选人后鼠标悬停蓝格看路径，点击移动。点射程内敌人查看双方伤害与反击，确认攻击或待机结束行动。右键、Esc 和「取消」在确认前可逐步回退。
- 已行动的单位变灰。全部行动后自动进入敌方阶段。手动结束回合会提示确认，尚未确认的移动将撤销。动画过程中操作锁定，敌军向渡口推进。
- 艾德里安阵亡即失败。全灭红方六人即获胜。结算可重试或返回菜单。离开战斗不保存进度，无正式战役、技能成长、回溯或音频。

### 键盘和手柄对照表

| 操作 | 键盘 | 通用手柄 |
| --- | --- | --- |
| 移动光标、浏览选项 | 方向键或 WASD | 十字键或左摇杆 |
| 选择、确认 | Enter | A |
| 逐层返回 | Esc | B |
| 定位未行动队友 | 空格 | LB 上一人、RB 下一人 |
| 切换棋盘和侧栏 | Tab | Start |
| 待机 | X | X |
| 切换威胁范围 | T | Y |
| 结束回合 | E 后选择确认 | Start 后选结束回合并确认 |
| 跳过当前交战 | Esc 或 Enter | B 或 A |

键盘快速体验第一场交战。从主菜单按 Enter，空格两次定位艾琳娜，Enter 选中，向右两格按 Enter 移动。移动结束后再向右一格按 Enter 预览，再按 Enter 攻击。交战中也可以点击右下角「跳过」。特写沿用地图像素角色与动作，当前统一使用渡口背景。手柄按通用逻辑键位标注，自动测试使用模拟输入事件。Android 触控、实体手柄及双屏的真机验收见[移植计划](TDD.md)。

## 日常入口

双击仓库根目录相应批处理。路径相对脚本定位，不需要手动添加 PATH。

| 入口 | 功能 |
| --- | --- |
| 启动游戏.bat | 用本地引擎运行当前源码 |
| 启动编辑器.bat | 打开 game/project.godot |
| 运行自动化测试.bat | 美术工具、Godot 导入、战斗、地图、界面、图集、回合、鼠标全流程、键盘和模拟手柄测试，最后打包并运行 |
| 打包Windows版本.bat | 导入、读写验证、导出 Release 并自动执行上路攻击和一轮敌方行动，退出并输出路径 |
| 启动Blender.bat、启动Krita.bat、启动LibreSprite.bat | 启动对应美术软件 |
| 准备开发环境.bat | 按锁定版本安装或补齐缺失的工具 |

运行发布包时双击 builds/windows/CrownOfAshes.exe。复制给其他目录时务必同时保留同名 .pck 文件。单文件嵌入模式在本机复测时偶发临时文件无法打开，故采用分离导出。当前为未签名的本地试玩包。

## 版本与位置

默认工具目录为 D:\develop\game-tools，可在运行脚本前用 COA_TOOLS 环境变量指定另一目录。所有工具均使用压缩包版，未改系统 PATH。Godot 用 _sc_ 自包含编辑器配置。美术程序可按自身默认行为保存用户配置。

| 工具 | 固定版本 | 校验或来源 |
| --- | --- | --- |
| Godot Standard | 4.8.stable.official.6b1d9928d | godotengine/godot 4.8-stable 发布包 |
| Godot Export Templates | 4.8.stable | 完整包校验后只提取 Windows x86_64 Debug、Release 及控制台程序 |
| Blender | 4.5.18 LTS | 南京大学镜像，SHA-256 对照两处镜像的 Blender 校验文件 |
| Krita | 5.3.5 | 北外 KDE 镜像，按 KDE 发布校验值检查 |
| LibreSprite | 1.3 | LibreSprite/LibreSprite v1.3 发布包 |

安装脚本 [tools/setup.py](../tools/setup.py) 保存 URL、SHA-256、版本路径。downloads/ 缓存位于仓库外，复用前检查完整性。安装标记只表示曾成功解压，若本地程序损坏可移走对应安装标记再运行。完整模板包约 1.35 GB。ImageGen 是会话能力，无本地安装。Android SDK 留到移植阶段。

## 在另一台 Windows x64 电脑恢复

1. 准备 Python 3.11 或更高版本与 curl.exe，确认 python 指向真实解释器。开发协作另需 Git 和 Git LFS。当前机器使用 Python 3.12.8。脚本不依赖 pip 包。
2. 在 Git 仓库运行 git lfs install --local，已有自定义钩子时先检查兼容性。大型 .blend、.kra、.aseprite 源文件由 .gitattributes 管理。仓库为 worktree 时 LFS 钩子可能与其他工作树共用。
3. 双击「准备开发环境」，或运行 python tools/setup.py。只恢复引擎及模板可运行 python tools/setup.py godot templates。
4. 在有图形桌面和中文字体的环境执行 python tools/dev.py test。需要兼容 OpenGL 3.3 的驱动。使用系统微软雅黑、黑体或 Noto Sans CJK SC，当前未捆绑字体。
5. 测试日志在 builds/logs/。Windows 导出启动后会生成用户目录 %APPDATA%\Godot\app_userdata\Crown of Ashes\smoke.png。脚本只删除本次写入的测试存档。打包前关闭正在运行的旧版 exe。

## 已验证范围

Windows 10 专业版 x64，i5-13400，约 32 GB 内存，Intel UHD Graphics 730。Godot Compatibility 使用 OpenGL 3.3。验证内容包括中文字符、临时配置读写、导出后的实际渲染和 Blender CPU 正交透明图。tests/integration/play_trial.gd 通过视口鼠标事件在真实主场景走通胜败、设置、撤销、确认、输入锁、重试和返回。固定种子用例均在第三回合结算，正常试玩随机。当前不含正式存档系统、性能基准、战役重放或 Android 测试。

编辑 game/core/contracts/trial.gd 的地图布局后用 python tools/art/paint.py 重新烘焙，再导入工程。新增角色形象须同步扩展图集、映射及测试。
