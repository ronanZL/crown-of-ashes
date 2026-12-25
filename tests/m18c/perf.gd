extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var scene := Scene.instantiate()
    root.add_child(scene)
    await process_frame
    var game: Match = scene.session
    var hud := game.hud
    hud.choose("gallery")
    hud.choose("arena_defeat")
    for i in 15: await process_frame
    for size: int in game.arena.HEIGHTS:
        var before := Time.get_ticks_usec()
        hud.choose("arena_play")
        var load_ms := (Time.get_ticks_usec()-before)/1000.0
        var duel := game.duel
        var pixels := 0
        for texture: Texture2D in duel.prince.pages:
            pixels += texture.get_width()*texture.get_height()
        var times: Array[float] = []
        await RenderingServer.frame_post_draw
        var last := Time.get_ticks_usec()
        while duel.visible:
            await RenderingServer.frame_post_draw
            var now := Time.get_ticks_usec()
            times.append((now-last)/1000.0)
            last = now
        times.sort()
        print("model=%d load=%.2f ms rgba=%.2f MiB frames=%d p95=%.3f ms"%[
            size,load_ms,pixels/262144.0,times.size(),times[floori(0.95*times.size())]])
        hud.choose("arena_model")
    print("M18C_PERF_OK")
    quit()
