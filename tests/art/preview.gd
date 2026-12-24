extends SceneTree

const Trial = preload("res://core/contracts/trial.gd")
const Art = preload("res://assets/pixel_art.gd")
var art := Art.new()
var board := Node2D.new()
var units: Array = Trial.roster()


func _initialize() -> void:
    assert(Art.FIELD.get_size() == Vector2(480, 384))
    assert(Art.ARMY.get_size() == Vector2(384, 288))
    var sprites: Dictionary = {}
    for unit: Dictionary in units:
        assert(Art.ROWS.has(unit.sprite))
        sprites[unit.sprite] = true
    assert(sprites.size() + 1 == Art.ROWS.size() and Art.ROWS.fist == 8)
    board.position = Vector2(32, 36)
    board.scale = Vector2.ONE * 1.6875
    board.draw.connect(_paint)
    root.add_child(board)
    _capture.call_deferred()


func _paint() -> void:
    art.draw_field(board, Trial.ROWS)
    for unit: Dictionary in units:
        art.draw_unit(board, unit, Vector2(unit.pos) * 32 + Vector2(16, 16), "idle", 0.0)
        var row: int = Art.ROWS[unit.sprite]
        if unit.id == 105:
            continue
        for i in 4:
            art.draw_unit(board, unit, Vector2(520 + 56*i, 24 + row*48),
                ["idle", "walk", "attack", "hurt"][i], [0.75, 0.0, 0.45, 0.2][i])


func _capture() -> void:
    if DisplayServer.get_name() == "headless":
        await process_frame
        await process_frame
        print("Loaded ", Art.ARMY.get_size(), " / ", Art.FIELD.get_size())
        quit()
        return
    await RenderingServer.frame_post_draw
    var path := ProjectSettings.globalize_path("user://ford-preview.png")
    var error := root.get_texture().get_image().save_png(path)
    print(path)
    quit(error)
