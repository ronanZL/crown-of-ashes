extends "../integration/campaign.gd"

var done := false


func strike(a: Dictionary, b: Dictionary, hit: Dictionary) -> void:
    await game.present_exchange(a,b,[hit])
    done = true


func run() -> void:
    for choice in ["normal","skip","level","disabled"]:
        boot()
        await process_frame
        button("campaign")
        button("skip_lines")
        var prince: Dictionary = game.army[0]
        var foe: Dictionary = game.army[3]
        prince.xp = 99 if choice=="level" else 0
        foe.pos = Vector2i(7,2)
        foe.hp = 1
        game.mode = "busy"
        game.instant = false
        game.cinematic = true
        game.fast = false
        game.duel.show_victory = choice!="disabled"
        game.duel.encounter.take(0,prince,foe)
        var hit := {"source":prince.id,"target":foe.id,"hit":true,"crit":false,"damage":1}
        var original := hash(hit)
        done = false
        strike(prince,foe,hit)
        var concurrent := false
        var reward := false
        for frame in 490:
            await process_frame
            if choice=="skip" and frame==10: game.duel.skip()
            if game.celebration.visible:
                reward = true
                if game.duel.visible:
                    check(game.duel.hp_before(0,game.duel.units[1])==1,"播放快照")
                    concurrent = true
                if game.celebration._elapsed>=game.celebration._finish+game.celebration.GUARD: pad(JOY_BUTTON_A)
            if done: break
        check(done and reward and not game.duel.visible and not game.celebration.visible,"演出完成 "+choice)
        check(concurrent==(choice=="normal"),"经验重叠 "+choice)
        check(foe.hp==0 and prince.xp>0 and hash(hit)==original,"只结算一次 "+choice)
        check(prince.level==(2 if choice=="level" else 1),"等级 "+choice)
    finish_suite("M18B_OVERLAP_OK")
