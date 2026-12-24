extends RefCounted

# 当场看过的对白只影响演出，回溯、重试、读档后可重新观看。
const FIRST := {
    1:"我握得住这把剑。罗兰，把南门留给我。",
    2:"殿下，看他的肩。出手之前，他会先在那里露出破绽。",
    3:"侧门那边还有人。我来断后，你们先走！",
}
const CAPTAIN := {
    1:"村口只有这一条路。想走，就先过我的斧头！",
    5:"修院的大门关上了。你还能把谁带出去？",
    6:"这座堡垒，连死人的口供都替你备好了。",
    8:"别碰那块碑。你不知道上面刻的是谁的名字。",
    12:"替我问问王都，雪线外的孩子，该吃什么？",
    13:"一把火就能抹掉的名字，也配做证人？",
    19:"最后一次。告诉我，谁来承担代价？",
}
const ANSWER := {
    1:"我听见了。现在，听一听城外的人怎么说。",
    2:"我认得这一招。当年，教你的人也教过我。",
    3:"你说完了？那就看好我的枪尖。",
}
var seen := {}


func take(chapter: int, friend: Dictionary, foe: Dictionary) -> Array:
    if chapter<0:
        return []
    var former: bool = foe.get("former_ally",false)
    var boss: bool = foe.get("rank","")=="boss"
    if former or boss:
        var key := "foe_%d"%foe.id
        if seen.has(key):
            return []
        seen[key] = true
        var challenge: String = CAPTAIN.get(chapter,"我守在这里，等的就是这一刻。")
        var response: String = ANSWER.get(friend.id,"我会记住你的名字。")
        if former:
            challenge = "还记得那晚守营吗？那时我把背后交给了你。"
            response = "记得。放下武器，我们一起回去。"
        elif chapter==19 and friend.id==1:
            response = "我已经做了选择。这一剑，由我自己来挥。"
        return [[foe.name,challenge],[friend.name,response]]
    if chapter==0 and FIRST.has(friend.id) and not seen.has(friend.id):
        seen[friend.id] = true
        return [[friend.name,FIRST[friend.id]]]
    return []
