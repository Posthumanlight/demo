extends GutTest
## Playback of sim events, whatever family they belong to (battle, adventure map).


## An event of a family of its own.
class OtherEvent:
	extends SimEvent

	func event_type() -> StringName:
		return &"other"

	func version() -> int:
		return 7

	func _payload() -> Dictionary:
		return {"n": 1}


var _played: Array[StringName] = []


func before_each() -> void:
	_played.clear()


func _note(event: SimEvent) -> void:
	_played.append(event.event_type())


func test_plays_any_sim_event_in_order() -> void:
	var player := EventPlayer.new().register(&"other", _note).register(RoundEndedEvent.TYPE, _note)
	await player.play([OtherEvent.new(), RoundEndedEvent.new(1), OtherEvent.new()])
	assert_eq(_played, [&"other", RoundEndedEvent.TYPE, &"other"] as Array[StringName])


func test_unknown_events_are_skipped() -> void:
	var player := EventPlayer.new().register(&"other", _note)
	assert_false(player.has_handler(RoundEndedEvent.TYPE))
	await player.play([RoundEndedEvent.new(1), OtherEvent.new()])
	assert_eq(_played, [&"other"] as Array[StringName])


func test_every_family_writes_type_and_version() -> void:
	assert_eq(OtherEvent.new().to_dict(), {"n": 1, "type": "other", "v": 7})
	assert_eq(RoundEndedEvent.new(2).to_dict()["v"], BattleEvent.VERSION)
	assert_eq(EndTurnOrder.new(3).to_dict()["v"], BattleOrder.VERSION)
	assert_is(EndTurnOrder.new(3), SimOrder)
