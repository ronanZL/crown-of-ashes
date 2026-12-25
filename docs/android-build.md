# Android 本地调试包

## M17 交锋与演武场

[M17 调试包](../builds/CrownOfAshes-M17-debug.apk) 使用 `8a8c264`，沿用原调试包名与签名。启用 Presentation 桥，默认单屏。复核 615 个条目、249 个必需文件、七个新增游戏脚本和 v2/v3 签名，两项 APK 测试通过。验收边界与构建命令见 [M17 记录](m17.md)。真机触控、手柄与独立副屏待验。

## M16 战场与下屏

[本地调试包](../builds/CrownOfAshes-M16-debug.apk) 使用游戏提交 `6483a63`。保留既有包标识和内部调试名称以便覆盖测试，最低 API 24，目标 API 36。已启用 Presentation 桥，打包后复查 601 项内容、242 个必需文件、v2/v3 签名，两项 APK 测试通过。对外只复制 APK。构建目录含本机调试材料。

用 `python -X utf8 tools/android/build.py --bridge` 构建，复制生成的 APK 后执行 `python -X utf8 tools/android/build.py --bridge --verify builds/CrownOfAshes-M16-debug.apk`。新增[主场景联测](../tests/m16_mobile/campaign.gd)以模拟扳机、右摇杆和副屏触摸验证预测、实战战报和拔出。未连接 Android 真机，折叠、双屏输入、延迟与后台恢复还需实测。

## M14 手柄与双屏体验版

[M14 调试包](../builds/CrownOfAshes-M14-debug.apk) 使用游戏提交 `059fac4`，执行 `python -X utf8 tools/android/build.py --bridge`，沿用原包标识 `org.crownofashes.m11.debug`。复制后执行 `python -X utf8 tools/android/build.py --bridge --verify builds/CrownOfAshes-M14-debug.apk`。复核 537 个条目和 210 个必需文件，v2/v3 签名验证及两个打包测试通过。最低 API 24，目标 API 36。

默认单屏。仅在开启双屏、关闭分区模拟且系统提供独立副屏时启用原生投送。主屏会保留可操作的全套界面，直到副屏首次有效触摸。Android 下屏回读目标约每秒 15 帧，实际延迟、功耗、折叠铰链信息、热插拔及实体手柄需在设备验证。操作与桌面回归见 [M14](m14.md)。

## M13 战场体验版

[M13 调试包](../builds/CrownOfAshes-M13-debug.apk) 基于 `48c7e84`。执行 `python -X utf8 tools/android/build.py --bridge` 后单独复制生成的 APK 至 builds，保留原包标识。复制后用 `python -X utf8 tools/android/build.py --bridge --verify builds/CrownOfAshes-M13-debug.apk` 复核，523 个条目、203 个必需文件和 v2/v3 签名均通过。横竖屏、上下分区、独立下屏的主场景回归见 [M13 触控](../tests/m13_touch/README.md)。真机安装、物理输入、热插拔与原生副屏延迟仍待验证。

## M12 本地候选版

[调试包](../builds/CrownOfAshes-M12-debug.apk) 由 `0d72436` 使用 `--bridge` 构建。沿用包名 org.crownofashes.m11.debug，最低 API 24，目标 API 36。屏幕方向值为 13，允许横竖屏。v2/v3 验签通过，共核对 471 个条目与 177 个必需文件。构建后仅复制 APK，重命名为 CrownOfAshes-M12-debug.apk 并再次验签。主场景已接入移动端显示、改键和独立副屏桥。触控和热插拔使用模拟输入测试，真机验收尚未完成。

## 构建与校验

在 Windows x64 工作树根目录运行。需要 Python 3.11+、Git、curl.exe、现有 Godot Standard 4.8 编辑器及控制台程序、原始模板归档和 JDK。沿用 tools/setup.py 的 COA_TOOLS（默认 D:/develop/game-tools）及 downloads/templates-4.8.tpz 校验值。COA_JDK 默认 D:/develop/Java/jdk21。

```powershell
python tools/android/build.py --bridge
python tools/android/build.py --bridge --verify D:/develop/game-tools/android/CrownOfAshes-M11-debug.apk
python tests/android_build/test_apk.py
```

- 输出为 COA_TOOLS/android/CrownOfAshes-M11-debug.apk。成功后替换上次产物并清理临时目录。失败时查看首行目录中的分步日志。不要在仓库内设置工具目录。
- 首次签名下载 [Google Maven apksig 8.13.2](https://dl.google.com/dl/android/maven2/com/android/tools/build/apksig/8.13.2/apksig-8.13.2.pom)（Apache 2.0），脚本核对固定 SHA-256。离线时可预放同名 apksig-8.13.2.jar。JDK keytool 创建本机调试密钥，随机口令通过子进程环境传入。m11-debug.p12 和 m11-debug.secret 同目录保存，只用于调试，妥善保护，禁止提交或分享整个目录。单独验签需要原密钥和口令。
- 复制 Git 跟踪的 game 工作区文件（包括已跟踪的本地修改，排除原导出预设）、编辑器和 android_debug.apk 到新目录。用 _sc_、子进程应用数据目录及独立项目名隔离编辑器与存档。先无头导入、运行 controls.gd 和 --smoke，再由临时编辑器插件通过 [EditorExportPlatform](https://docs.godotengine.org/en/4.8/classes/class_editorexportplatform.html) 在内存创建 [Android 预设](https://docs.godotengine.org/en/4.8/classes/class_editorexportplatformandroid.html)，使用预编译模板直接导出。各步检查退出码、ERROR 和成功标记。
- [AOSP apksig](https://android.googlesource.com/platform/tools/apksig/+/refs/heads/main/README.md) 完成签名和验证。检查 v2、签名证书、二进制清单包名及屏幕方向、ZIP CRC、启动场景及脚本、两种 ABI 的引擎库、导入与重映射目标。独立测试还会向副本追加文件并确认拒签，以及检查损坏的资源引用。使用内部清单解析接口，升级库需复测。
- 此流程仅生成本地 APK，无需安装 SDK 或接受新协议。若改用常规编辑器 SDK 流程或 Gradle/AAB，请由使用者按 [Godot 4.8 官方说明](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html) 自行审阅许可并准备 platform-tools、build-tools 36.1.0、Android 36、最新命令行工具、NDK 29.0.14206865、CMake 3.22.1。官方推荐 JDK 17，本机用 21。

## M11 早期构建记录

基于游戏提交 6254a38，两次干净构建均通过，证书相同，APK 字节哈希不同。实测包名 org.crownofashes.m11.debug，显示名灰烬王冠·测试，使用测试图标。清单最低 API 24、目标 API 36、横屏值 0，arm64-v8a 和 x86_64，v2/v3 验签通过。已检查 356 个条目中的 120 个必需文件。无需连接设备。

保留 1280×720、canvas_items 和 Compatibility。启用触摸模拟鼠标，关闭反向模拟。保留现有 Joypad 输入，不额外映射，避免重复指令。桌面无头手柄模拟无法覆盖 Android 输入分发。中文依赖系统字体回退，部分界面只列出 Windows 字体。未嵌入字体，须在非中文系统检查缺字、裁切与字重，必要时统一配置有明确再分发许可的中文字体。

未安装或启动到设备。按 TDD Q302–303 另验离线首启、触控单独完成胜败与重试、实体按键、USB 和蓝牙手柄断连、焦点与前后台恢复、安全区、折叠与独立双屏切换。大屏横屏实际行为也需实测。发布签名、商店交付不在本脚本范围内。

## 可选独立副屏

正式入口见 [start.gd](../game/scenes/start.gd)。桥接脚本与 Display 同级，共用一个战局。下方为独立接入示例，已有入口无需重复注册。

```gdscript
const MobileDisplay = preload("res://mobile/display.gd")
const AndroidBridge = preload("res://mobile/android_bridge.gd")

func enable_mobile() -> void:
    get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    get_tree().quit_on_go_back = false
    Input.emulate_mouse_from_touch = false
    var display := MobileDisplay.new()
    add_child(display)
    display.attach(session)
    var bridge := AndroidBridge.new()
    add_child(bridge)
    bridge.attach(display)
```

使用以下命令生成和检查带桥接的调试包。默认不加 `--bridge` 时不下载桥接工具、不加载 Java 类，`attach` 返回 false，Display 仍可独立运行。

```powershell
python tools/android/build.py --bridge
python tools/android/build.py --bridge --verify D:/develop/game-tools/android/CrownOfAshes-M11-debug.apk
```

开启后仅在临时项目写入 `coa/presentation=true`。首次构建从 Maven Central 下载 [Robolectric android-all API 24](https://repo.maven.apache.org/maven2/org/robolectric/android-all/7.0.0_r1-robolectric-0/)，从 Google Maven 下载 [R8 8.13.25](https://dl.google.com/dl/android/maven2/com/android/tools/r8/8.13.25/r8-8.13.25.pom)。两个 JAR 都按 build.py 中固定的 SHA-256 校验，缓存于 COA_TOOLS/android，可离线预放。前者只提供编译类路径，后者提供 D8。只将本项目 Java 生成的下一编号 classesN.dex 追加到未签名 APK，沿用原签名步骤。无需 SDK、Gradle、额外权限或许可代签。

### 行为与边界

- 通过 Godot JavaClassWrapper 和 AndroidRuntime 获取当前 Activity。Android UI 线程监听 DisplayManager，选择第一个可用且不同于宿主的 PRESENTATION 显示器，创建[原生 Presentation](https://developer.android.com/reference/android/app/Presentation)。窗口不抢键盘焦点。没有合适的显示器、显示器被移除或窗口创建失败时沿用本机布局。镜像模式、仅厂商私有接口的副屏和折叠铰链识别不在此桥范围。
- 副屏等比居中，按同一矩形反算触点，黑边按下无效。默认主屏保留完整操作，收到副屏首次有效按下时切到双触控并转发该次点击。系统必须把 MotionEvent 路由到副屏。若触控中途失效，用 `display.set_layout(true)` 退回单屏，`display.set_layout(false, true)` 恢复并交换地图与面板。当前没有选择多个外屏的 UI。可通过 `bridge.attach(display, options)` 传入固定的基础布局快照，动态折叠信息需另行集成。
- Godot 在 frame_post_draw 回读 1280×720 RGBA8，约每 66 毫秒最多提交一帧，UI 队列最多挂起一帧。触控每个游戏帧独立读取，按窗口序号和显示布局代号隔离。取消和队列溢出中止手势。布局代号不区分同布局内的战局变化，副屏存在视觉延迟。需上机评估 GPU 同步、内存带宽、色彩、功耗和快速连按。

### 独立复现

```powershell
$godot = "D:/develop/game-tools/godot-4.8/Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path game --import
& $godot --headless --path game --script ../tests/android_bridge/check.gd --quit-after 300
python tests/android_bridge/test_package.py
```

检查退出码 0、无 ERROR 且对应输出 ANDROID_BRIDGE_OK 与 BRIDGE_APK_OK。前者在桌面向真实 Display 注入模拟队列，检查单屏、首次点击、旧代号、多指缩放、取消、断开与重连。后者临时导出，检查 Java 编译、DEX、启动资源、项目开关和签名，自动清理测试包，不覆盖主控 APK。两者都无法验证设备上的 Java 调用、窗口可见性和系统触控分发。

真机待验。无外屏启动并操作，再接入支持扩展模式的显示器，确认副屏显示操作区。先用主屏独立操作，再触摸下屏、交换布局、双指缩放。预测中按住下屏拔线，核对主屏仍在原步骤且没有执行攻击。重接、切后台再恢复，检查窗口数量、系统遮挡、手柄焦点和是否重复结算。
