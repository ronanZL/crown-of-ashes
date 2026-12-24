@tool
extends EditorPlugin


func _enter_tree() -> void:
    build.call_deferred()


func build() -> void:
    var fs: EditorFileSystem = EditorInterface.get_resource_filesystem()
    while fs.is_scanning():
        await get_tree().process_frame
    var platform := EditorExportPlatformAndroid.new()
    var preset: EditorExportPreset = platform.create_preset()
    preset.set("gradle_build/use_gradle_build", false)
    preset.set("package/unique_name", "org.crownofashes.m11.debug")
    preset.set("package/name", "灰烬王冠·测试")
    preset.set("package/signed", false)
    preset.set("architectures/armeabi-v7a", false)
    preset.set("architectures/arm64-v8a", true)
    preset.set("architectures/x86", false)
    preset.set("architectures/x86_64", true)
    var path: String = OS.get_cmdline_user_args()[0]
    ProjectSettings.clear("editor_plugins/enabled")
    var result: Error = platform.export_project(preset, true, path, 0)
    if result == OK:
        print("ANDROID_EXPORT_OK")
    else:
        push_error(error_string(result))
    get_tree().quit(result)
