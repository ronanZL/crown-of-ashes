# M11 Android 本地调试包

在 Windows x64 工作树根目录运行。需要 Python 3.11+、Git、curl.exe、现有 Godot Standard 4.8 编辑器及控制台程序、原始模板归档和 JDK。沿用 tools/setup.py 的 COA_TOOLS（默认 D:/develop/game-tools）及 downloads/templates-4.8.tpz 校验值。COA_JDK 默认 D:/develop/Java/jdk21。

```powershell
python tools/android/build.py
python tools/android/build.py --verify D:/develop/game-tools/android/CrownOfAshes-M11-debug.apk
python tests/android_build/test_apk.py
```

- 输出为 COA_TOOLS/android/CrownOfAshes-M11-debug.apk。成功后替换上次产物并清理临时目录。失败时查看首行目录中的分步日志。不要在仓库内设置工具目录。
- 首次签名下载 [Google Maven apksig 8.13.2](https://dl.google.com/dl/android/maven2/com/android/tools/build/apksig/8.13.2/apksig-8.13.2.pom)（Apache 2.0），脚本核对固定 SHA-256。离线时可预放同名 apksig-8.13.2.jar。JDK keytool 创建本机调试密钥，随机口令通过子进程环境传入。m11-debug.p12 和 m11-debug.secret 同目录保存，只用于调试，妥善保护，禁止提交或分享整个目录。单独验签需要原密钥和口令。
- 复制 Git 跟踪的 game 工作区文件（包括已跟踪的本地修改，排除原导出预设）、编辑器和 android_debug.apk 到新目录。用 _sc_、子进程应用数据目录及独立项目名隔离编辑器与存档。先无头导入、运行 controls.gd 和 --smoke，再由临时编辑器插件通过 [EditorExportPlatform](https://docs.godotengine.org/en/4.8/classes/class_editorexportplatform.html) 在内存创建 [Android 预设](https://docs.godotengine.org/en/4.8/classes/class_editorexportplatformandroid.html)，使用预编译模板直接导出。各步检查退出码、ERROR 和成功标记。
- [AOSP apksig](https://android.googlesource.com/platform/tools/apksig/+/refs/heads/main/README.md) 完成签名和验证。检查 v2、签名证书、二进制清单包名及横屏、ZIP CRC、启动场景及脚本、两种 ABI 的引擎库、导入与重映射目标。独立测试还会向副本追加文件并确认拒签，以及检查损坏的资源引用。使用内部清单解析接口，升级库需复测。
- 此流程仅生成本地 APK，无需安装 SDK 或接受新协议。若改用常规编辑器 SDK 流程或 Gradle/AAB，请由使用者按 [Godot 4.8 官方说明](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html) 自行审阅许可并准备 platform-tools、build-tools 36.1.0、Android 36、最新命令行工具、NDK 29.0.14206865、CMake 3.22.1。官方推荐 JDK 17，本机用 21。

## 验证边界

基于游戏提交 6254a38，两次干净构建均通过，证书相同，APK 字节哈希不同。实测包名 org.crownofashes.m11.debug，显示名灰烬王冠·测试，使用测试图标。清单最低 API 24、目标 API 36、横屏值 0，arm64-v8a 和 x86_64，v2/v3 验签通过。已检查 356 个条目中的 120 个必需文件。无需连接设备。

保留 1280×720、canvas_items 和 Compatibility。启用触摸模拟鼠标，关闭反向模拟。保留现有 Joypad 输入，不额外映射，避免重复指令。桌面无头手柄模拟无法覆盖 Android 输入分发。中文依赖系统字体回退，部分界面只列出 Windows 字体。未嵌入字体，须在非中文系统检查缺字、裁切与字重，必要时统一配置有明确再分发许可的中文字体。

未安装或启动到设备。按 TDD Q302–303 另验离线首启、触控单独完成胜败与重试、实体按键、USB 和蓝牙手柄断连、焦点与前后台恢复、安全区、折叠与独立双屏切换。大屏横屏实际行为也需实测。发布签名、商店交付和双屏实现不在本脚本范围内。
