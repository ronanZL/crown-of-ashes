extends "campaign.gd"

class BrokenBook extends TestBook:
    func save_slot(slot: String, state: Dictionary) -> Error:
        if slot=="archive":
            last_error = "测试写入失败"
            return ERR_CANT_CREATE
        return super.save_slot(slot,state)


func run() -> void:
    boot()
    await process_frame
    await process_frame
    var file := folder.path_join("prefs.cfg")
    game.sound.configure(game,file)
    check(game.sound.players.music.playing,"标题配乐")
    game.hud.choose("settings")
    game.hud.choose("remap")
    check(main.remap.visible,"按键设置")
    main.remap.back()
    check(not main.remap.visible and game.hud.settings,"返回设置")
    game.hud.choose("audio")
    for n in 2:
        game.hud.choose("volume_master")
    check(game.sound.levels.master==0 and not game.sound.players.music.playing,"静音")
    game.hud.choose("back")
    game.hud.choose("reduced")
    boot()
    await process_frame
    game.sound.configure(game,file)
    check(game.sound.levels.master==0 and game.duel.reduced,"重启后保留设置")
    game.sound.cycle("master")
    check(game.sound.players.music.playing,"恢复声音")
    game.showcase("axe")
    game.duel.set_process(false)
    game.duel._process(game.duel.beats[0].contact-0.01)
    check(game.sound.index==0,"接触前不播放")
    game.duel._process(0.02)
    check(game.sound.players.fx1.playing,"接触时播放")
    game.duel._process(0.01)
    check(game.sound.index==1,"停顿期间不重复")
    game.duel.skip()
    check(not game.sound.players.fx1.playing,"跳过停播")
    game.begin_chapter(0)
    game.action("skip_lines")
    check(game.sound.track=="march" and game.sound.players.ambient.playing,"战场配乐与环境")
    for frame in 50:
        await process_frame
    check(game.sound.players.music.stream==game.sound.TRACKS.march,"切换战斗曲目")
    var book := game.campaign.book
    var old := game.snapshot()
    old.legacy = {"points":3}
    check(book.save_slot("archive",old)==OK,"保留原有进度")
    var broken := BrokenBook.new()
    broken.dir = folder
    game.campaign.book = broken
    game.start_cycle({"legacy":{"points":0},"bonuses":{"xp_percent":125}})
    check(game.mode=="choice" and book.read_archive()==old,"扣费失败保留旧记录")
    if "--mobile" in OS.get_cmdline_user_args():
        check(main.display!=null and main.display.game==game,"移动主场景")
        main.display.configure({"external":Vector2i(1280,720)})
        check(main.display.layout=="single","默认忽略外屏")
        main.preferences_file = folder.path_join("screens.cfg")
        game.hud.choose("screen_dual")
        await process_frame
        check(main.display.layout=="external","独立双屏")
        main.display.configure()
        check(main.display.layout=="single","拔出副屏")
        game.hud.choose("screen_swap")
        await process_frame
        check(main.display.swapped,"交换画面")
        game.hud.choose("screen_dual")
        await process_frame
        check(main.display.force_single,"手动单屏")
        game.hud.choose("screen_simulation")
        await process_frame
        check(main.display.layout=="fold","强制上下分区")
    game.action("answer_return")
    for player: AudioStreamPlayer in game.sound.players.values():
        player.stop()
        player.stream = null
    # Dummy 音频线程仍按实时时间回收播放实例。
    for i in 12:
        OS.delay_msec(35)
        await process_frame
    finish_suite("RELEASE_CONTROLS_OK")
