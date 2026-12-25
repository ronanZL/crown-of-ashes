extends SceneTree

# 定帧录制，使用主场景的人物画廊，禁用音频与真实存档。
const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
var frames := 0


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var scene := Scene.instantiate()
    root.add_child(scene)
    await process_frame
    var game: Match = scene.session
    var h := game.hud
    var duel := game.duel
    h.choose("folio")
    var film := "--film" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
    if film:
        DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://film"))
    for entry: Array in [[1,1],[1,0],[4,5],[4,2],[2,3],[3,4],[5,0]]:
        h.folio.hero = entry[0]
        h.folio.scene = entry[1]
        h.choose("folio_play")
        duel.set_process(false)
        var events := hash(duel.records)
        var count := ceili(duel.ending*60)+7
        for i in count:
            duel._process(1.0/60)
            if film:
                await RenderingServer.frame_post_draw
                if root.get_texture().get_image().save_png("user://film/%04d.png"%frames)!=OK:
                    quit(1)
                    return
            frames += 1
        if not duel.visible or hash(duel.records)!=events:
            quit(1)
            return
        duel.skip()
    print("M18_REEL_OK frames=",frames)
    quit()
