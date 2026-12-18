class_name UnitEventAnimations
extends RefCounted
## Wires the unit event animations to a BattleEventPlayer. Animating a new event type = one EventAnimation
## subclass + one line in `_all`. (ExtraTurnGrantedEvent has no animation: the HUD's turn list shows it.)


static func register(player: BattleEventPlayer, stage: UnitsView) -> void:
	for animation: EventAnimation in _all(stage):
		# The lambda keeps the animation alive (a bare method Callable doesn't hold a RefCounted).
		player.register(animation.event_type(), func(event: BattleEvent) -> void: await animation.play(event))


static func _all(stage: UnitsView) -> Array[EventAnimation]:
	return [
		MoveAnimation.new(stage),
		AttackAnimation.new(stage),
		DamageAnimation.new(stage),
		HealthAnimation.new(stage),
		DeathAnimation.new(stage),
		ReviveAnimation.new(stage),
		AbilityAnimation.new(stage),
		RedeployAnimation.new(stage),
	]
