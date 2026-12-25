extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
var frames := 0


func _initialize() -> void:
    run.call_deferred()


func record() -> void:
    await RenderingServer.frame_post_draw
    if root.get_texture().get_image().save_png("user://reel/%04d.png"%frames)!=OK:
        quit(1)
    frames += 1


func run() -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://reel"))
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    var game: Match = main.session
    var duel := game.duel
    game.hud.choose("gallery")
    game.hud.choose("arena_defeat")
    for entry: Array in [[1,0,1],[9,0,2],[2,1,0],[3,2,1],[4,3,6]]:
        game.arena.actor = entry[0]
        game.arena.weapon = entry[1]
        game.arena.finish_index = entry[2]
        game.hud.choose("arena_play")
        duel.set_process(false)
        for i in 24:
            duel.elapsed = -0.4+i/60.0
            duel.queue_redraw()
            await record()
        duel.elapsed = 0
        for i in ceili(duel.ending*60)+9:
            duel._process(1.0/60)
            await record()
        duel.skip()
    for i in 155: await record()
    game.celebration.skip()
    await process_frame
    await process_frame
    print("B18_REEL_OK ",frames)
    quit()
