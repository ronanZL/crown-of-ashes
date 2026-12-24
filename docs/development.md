# Windows 开发环境

[首页](../README.md) · [工程计划](TDD.md)

当前工程提供启动画面和环境测试。没有战斗玩法。窗口显示「灰烬王冠」与中文提示，Esc 退出。

## 日常入口

双击仓库根目录相应批处理。路径相对脚本定位，不需要手动添加 PATH。

| 入口 | 功能 |
| --- | --- |
| 启动游戏.bat | 用本地引擎运行当前源码 |
| 启动编辑器.bat | 打开 game/project.godot |
| 运行自动化测试.bat | Blender 透明渲染、LibreSprite 版本、Krita 导出、Godot 导入与无窗口测试、Windows 打包及显卡启动测试 |
| 打包Windows版本.bat | 导入、读写验证、导出 Release 并自动运行一帧，退出并输出路径 |
| 启动Blender.bat、启动Krita.bat、启动LibreSprite.bat | 启动对应美术软件 |
| 准备开发环境.bat | 按锁定版本安装或补齐缺失的工具 |

运行发布包时双击 builds/windows/CrownOfAshes.exe。复制给其他目录时务必同时保留同名 .pck 文件。单文件嵌入模式在本机复测时偶发临时文件无法打开，故采用分离导出。当前包仅供开发验证，未签名。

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

Windows 10 专业版 x64，i5-13400，约 32 GB 内存，Intel UHD Graphics 730。Godot Compatibility 使用 OpenGL 3.3。验证内容包括中文字符、临时配置读写、导出后的实际渲染和 Blender CPU 正交透明图。当前不含正式存档系统、性能基准、战役重放或 Android 测试。
