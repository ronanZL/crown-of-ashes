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
    for key: String in ["arena_defeat","arena_critical","arena_follow","arena_follow","arena_follow"]:
        game.hud.choose(key)
        game.hud.choose("arena_play")
        while game.duel.visible:
            await RenderingServer.frame_post_draw
            if root.get_texture().get_image().save_png(folder+"/%04d.png"%frame)!=OK:
                quit(1)
                return
            frame += 1
            await process_frame
    print("M18D_REEL_OK ",frame)
    quit()
