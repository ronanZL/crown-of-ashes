extends Node

const OPTIONS := "user://preferences-v1.cfg"
const TRACKS := {
    "siege":preload("res://assets/sound/siege.wav"),
    "lance":preload("res://assets/sound/lance.wav"),
    "block":preload("res://assets/sound/block.wav"),
    "hide":preload("res://assets/sound/hide.wav"),
    "rise":preload("res://assets/sound/rise.wav"),
    "promote":preload("res://assets/sound/promote.wav"),
    "stone":preload("res://assets/sound/stone.wav"),
    "wood":preload("res://assets/sound/wood.wav"),
    "grass":preload("res://assets/sound/grass.wav"),
    "armor":preload("res://assets/sound/armor.wav"),
    "equip":preload("res://assets/sound/equip.wav"),
    "cursor":preload("res://assets/sound/cursor.wav"),
    "dismiss":preload("res://assets/sound/dismiss.wav"),
    "reward":preload("res://assets/sound/reward.wav"),
    "warning":preload("res://assets/sound/warning.wav"),
    "wing":preload("res://assets/sound/wing.wav"),
    "hoof":preload("res://assets/sound/hoof.wav"),
    "splash":preload("res://assets/sound/splash.wav"),
    "snort":preload("res://assets/sound/snort.wav"),
    "fire":preload("res://assets/sound/fire.wav"),
    "ending_a":preload("res://assets/sound/ending_a.wav"),
    "ending_b":preload("res://assets/sound/ending_b.wav"),
    "ending_c":preload("res://assets/sound/ending_c.wav"),
    "ending_s":preload("res://assets/sound/ending_s.wav"),
    "embers":preload("res://assets/sound/embers.wav"),
    "march":preload("res://assets/sound/march.wav"),
    "river":preload("res://assets/sound/river.wav"),
    "sword":preload("res://assets/sound/sword.wav"),
    "axe":preload("res://assets/sound/axe.wav"),
    "fist":preload("res://assets/sound/fist.wav"),
    "bow":preload("res://assets/sound/bow.wav"),
    "blast":preload("res://assets/sound/blast.wav"),
    "button":preload("res://assets/sound/button.wav"),
    "glint":preload("res://assets/sound/glint.wav")
}
const LABEL := {"master":"总音量","music":"音乐","ambient":"环境","effects":"音效"}
var levels := {"master":80,"music":60,"ambient":40,"effects":80}
var closing := false
var path := ""
var active := false
var players := {}
var index := 0
var fade: Tween
var track := ""
var clash := false
var duck: Tween
var strikes := 0
var session: Node


func configure(game: Node, file: String = OPTIONS) -> void:
    session = game
    path = file
    var config := ConfigFile.new()
    if file!="" and config.load(file)==OK:
        for key: String in levels:
            var volume: Variant = config.get_value("volume",key,levels[key])
            if volume is int:
                levels[key] = clampi(volume,0,100)
        for key: String in ["fast","cinematic","threat","teaching","show_bars","tactical","auto_next"]:
            var value: Variant = config.get_value("play",key,game.get(key))
            if value is bool:
                game.set(key,value)
        game.duel.show_victory = config.get_value("play","show_victory",true)==true
        game.duel.reduced = config.get_value("play","reduced",false)==true
    for channel: String in ["music","ambient","ui","fx0","fx1","fx2","fx3"]:
        var player := AudioStreamPlayer.new()
        add_child(player)
        players[channel] = player
    active = true
    apply()
    game.refresh()


func save() -> void:
    if path=="":
        return
    var config := ConfigFile.new()
    for key: String in levels:
        config.set_value("volume",key,levels[key])
    for key: String in ["fast","cinematic","threat","teaching","show_bars","tactical","auto_next"]:
        config.set_value("play",key,session.get(key))
    config.set_value("play","show_victory",session.duel.show_victory)
    config.set_value("play","reduced",session.duel.reduced)
    if config.save(path)!=OK:
        push_warning("设置未能写入磁盘。")


func apply() -> void:
    if duck and duck.is_valid():
        duck.kill()
    if fade and fade.is_valid():
        fade.kill()
    for channel: String in players:
        var bus := channel if channel in ["ambient","music"] else "effects"
        var volume: float = levels.master*levels[bus]/10000.0
        players[channel].volume_db = linear_to_db(volume) if volume>0 else -100.0
        if volume==0:
            players[channel].stop()
    if active:
        scene(session.mode,session.campaign.at_camp)


func cycle(key: String) -> void:
    if key in levels:
        levels[key] = (levels[key]+20)%120
        apply()
        save()


func loop(channel: String, name: String) -> void:
    var player: AudioStreamPlayer = players[channel]
    if levels.master==0 or levels[channel]==0:
        return
    if channel=="music" and fade and fade.is_valid():
        return
    if player.playing and player.stream==TRACKS[name]:
        return
    var stream: AudioStreamWAV = TRACKS[name]
    stream.loop_end = roundi(stream.get_length()*stream.mix_rate)
    stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
    if channel=="music" and player.playing:
        if fade and fade.is_valid():
            fade.kill()
        fade = create_tween()
        fade.tween_property(player,"volume_db",-52.0,0.22)
        fade.tween_callback(switch_track.bind(name))
    else:
        player.stream = stream
        player.play()


func switch_track(name: String) -> void:
    if levels.master==0 or levels.music==0:
        return
    var player: AudioStreamPlayer = players.music
    var stream: AudioStreamWAV = TRACKS[track if track!="" else name]
    stream.loop_end = roundi(stream.get_length()*stream.mix_rate)
    stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
    player.stream = stream
    player.play()
    fade = create_tween()
    fade.tween_property(player,"volume_db",linear_to_db(levels.master*levels.music/10000.0),0.36)
    fade.finished.connect(func() -> void:
        fade = null
        if players.music.playing and players.music.stream!=TRACKS[track]:
            loop("music",track))


func scene(mode: String, camp: bool) -> void:
    if not active:
        return
    if mode not in ["slots","choice","busy"]:
        track = "embers" if camp or mode in ["menu","ending","victory","defeat","dialogue"] else "march"
    if track=="march" and (clash or session.campaign.chapter in [15,19]):
        track = "siege"
    if session.campaign.chapter==19 and mode in ["ending","victory"] and session.campaign.route() in ["A","B","C","S"]:
        track = "ending_"+session.campaign.route().to_lower()
    loop("music",track if track!="" else "embers")
    if track in ["march","siege"] and session.campaign.chapter in [0,1,2,3,4,9,11,13,17,19]:
        loop("ambient","fire" if session.campaign.chapter in [0,1,13,19] else "river")
    else:
        players.ambient.stop()


func footstep(unit: Dictionary, cell: Vector2i) -> void:
    if not active or session.instant:
        return
    var tile: String = session.rows[cell.y][cell.x]
    if unit.get("flying",false):
        cue("wing")
    elif tile=="r":
        cue("splash")
    elif unit.get("mounted",false):
        cue("hoof")
    elif unit.get("armored",false):
        cue("armor")
    elif tile=="b":
        cue("wood")
    elif session.campaign.chapter in [0,5,7,13,15,16] or tile=="=":
        cue("stone")
    else:
        cue("grass")


func hush() -> void:
    if levels.ambient==0 or levels.master==0 or not players.ambient.playing:
        return
    if duck and duck.is_valid():
        duck.kill()
    var db := linear_to_db(levels.master*levels.ambient/10000.0)
    duck = create_tween()
    duck.tween_property(players.ambient,"volume_db",db-14.0,0.07)
    duck.tween_interval(0.52)
    duck.tween_property(players.ambient,"volume_db",db,0.38)


func impact_layer(weapon: String, armor: bool, blocked: bool) -> void:
    if weapon in ["sword","lance","axe","fist","bow"]:
        cue("block" if blocked or armor else "hide")


func growth_chime(step: int) -> void:
    cue("cursor" if step<0 else "reward",false,1.0+0.065*clampi(step,0,8))


func cue(kind: String, critical := false, pitch := 1.0) -> void:
    if not active or levels.master==0 or levels.effects==0:
        return
    if kind=="glint":
        hush()
    var name: String = {"magic":"blast","dragon":"blast","staff":"rise"}.get(kind,kind)
    if not TRACKS.has(name):
        return
    index = (index+1)%4
    var player: AudioStreamPlayer = players["ui" if kind=="button" else "fx%d"%index]
    player.stream = TRACKS[name]
    var scale := 1.0
    if name in ["sword","lance","fist","axe","bow","hide","block","stone","grass","wood","hoof","armor"]:
        strikes += 1
        scale = [1.0,0.953,1.035,0.986,1.054][strikes%5]
    player.pitch_scale = pitch*scale*(0.89 if critical else 1.0)
    player.volume_db = linear_to_db(levels.master*levels.effects/10000.0) - (7.0 if name in ["hide","block"] else 0.0)
    player.play()
    if critical and name!="blast":
        cue("blast")


func silence_hits() -> void:
    for channel: String in players:
        if channel.begins_with("fx"):
            players[channel].stop()


func shutdown() -> void:
    if closing:
        return
    closing = true
    active = false
    if fade and fade.is_valid():
        fade.kill()
    for player: AudioStreamPlayer in players.values():
        player.stop()
        player.stream = null
    # 给音频线程留出缓冲区回收时间，连按关闭只处理一次。
    if not players.is_empty():
        var deadline := Time.get_ticks_msec()+250
        while Time.get_ticks_msec()<deadline:
            await get_tree().process_frame
    get_tree().quit()


func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_RESUMED]:
        for player: AudioStreamPlayer in players.values():
            player.stream_paused = what == NOTIFICATION_APPLICATION_PAUSED
