extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    var game: Match = main.session
    var folder := ProjectSettings.globalize_path("user://d18reel")
    DirAccess.make_dir_recursive_absolute(folder)
    var frame := 0
    game.hud.choose("gallery")
    await create_timer(0.35).timeout
    var victories := "--victories" in OS.get_cmdline_user_args()
    var keys := ["arena_defeat","arena_critical","arena_follow","arena_follow","arena_follow"]
    var index := 0
    if victories:
        keys.fill("arena_defeat")
    for key: String in keys:
        game.hud.choose(key)
        game.hud.choose("arena_play")
        if victories:
            var expected: String = ["cool","critical","boss","tired","somber"][index]
            if game.duel.victory!=expected:
                push_error("胜姿顺序错误 "+expected)
                quit(1)
                return
            print(expected," ",frame)
            index += 1
        while game.duel.visible:
            await RenderingServer.frame_post_draw
            if root.get_texture().get_image().save_png(folder+"/%04d.png"%frame)!=OK:
                quit(1)
                return
            frame += 1
            await process_frame
    print("M18D_REEL_OK ",frame)
    quit()
