extends "campaign.gd"

# Godot Movie Maker，30 帧每秒。沿用测试存档，不读写玩家设置。
func hold(frames: int) -> void:
    for i in frames:
        await process_frame


func run() -> void:
    boot()
    await process_frame
    button("campaign")
    button("skip_lines")
    game.rng.seed = 47
    game.campaign.seed_value = 47
    move(1,Maps.CIVILIAN)
    move(2,Vector2i(7,7))
    game.sound.levels.music = 0
    game.sound.configure(game,"")
    game.instant = false
    await hold(24)
    tap(game.army[0].pos)
    await hold(23)
    for point in [Vector2i(6,1),Vector2i(7,2),Vector2i(7,3),Vector2i(7,4),Vector2i(7,5),Vector2i(7,6)]:
        game.hover(point)
        await hold(7)
    tap(Vector2i(7,6))
    await hold(42)
    check(game.mode=="moved","落脚")
    button("weapons")
    await hold(36)
    button("answer_return")
    await hold(12)
    button("wait")
    for i in 1200:
        await process_frame
        if game.mode=="idle" or failed:
            break
    check(game.turn==2 and game.mode=="idle","完整敌方回合")
    await hold(24)
    game.sound.active = false
    for player: AudioStreamPlayer in game.sound.players.values():
        player.stop()
        player.stream = null
    await hold(12)
    finish_suite("M13_TAKE_OK")
