class_name TurnFeedEntry
extends RefCounted
## One icon of the turn feed (docs/design/combat-ui.md §5): an actor still to act this round, as plain data
## (TurnFeedModel builds them; ActorIcon draws one).

var actor_id: int
var side: int
## "Assassin x10  #3" or "[Cmd] Field Commander  #7" (TurnFeedModel.describe_actor).
var label: String
## Two letters for the placeholder portrait (TurnFeedModel.initials_of).
var initials: String
## Creatures in the stack; 0 for a commander.
var count: int
var is_commander: bool
## True for the active actor's own entry (the first one), not for its extra turns still to come.
var is_active: bool
