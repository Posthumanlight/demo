class_name UnitEventAnimations
extends RefCounted
## Wires the unit event animations to a BattleEventPlayer. Animating a new event type = one EventAnimation
## subclass + one line in `_all`. (ExtraTurnGrantedEvent has no animation: the HUD's turn list shows it.)
## `vfx` picks and plays the attack and ability effects; null = the shipped visuals (BattleVfx.create_default).


static func register(player: BattleEventPlayer, stage: UnitsView, vfx: BattleVfx = null) -> void:
	var effects := vfx if vfx != null else BattleVfx.create_default(stage)
	for animation: EventAnimation in _all(stage, effects):
		# The lambda keeps the animation alive (a bare method Callable doesn't hold a RefCounted).
		player.register(animation.event_type(), func(event: BattleEvent) -> void: await animation.play(event))
	player.group_with(AbilityHitGrouping.new(effects))


static func _all(stage: UnitsView, vfx: BattleVfx) -> Array[EventAnimation]:
	return [
		MoveAnimation.new(stage),
		AttackAnimation.new(stage, vfx),
		DamageAnimation.new(stage),
		HealthAnimation.new(stage),
		DeathAnimation.new(stage),
		ReviveAnimation.new(stage),
		AbilityAnimation.new(stage, vfx),
		RedeployAnimation.new(stage),
	]
