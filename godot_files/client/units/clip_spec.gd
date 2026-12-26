class_name ClipSpec
extends Resource
## How one semantic action plays a model's clip: which clip, which section of it, at what speed, and the
## timing points event playback uses. Pure data (client visuals), tuned per unit in its UnitVisualDef.

## The clip's name in the model's AnimationPlayer (as imported from the .glb).
@export var clip: StringName
## Playback speed (> 0). The played span is (end - from) / speed.
@export var speed: float = 1.0
@export var from_seconds: float = 0.0
## Section end in clip time; -1 = the clip's end. Clamped to the clip.
@export var to_seconds: float = -1.0
@export var loop: bool = false
## Fraction of the played span at which the action "lands" (an attack's hit, a projectile's release).
@export_range(0.0, 1.0) var impact: float = 0.5
## Fraction of the played span that event playback waits for before the next event plays. Only actions that
## hold up playback use it (death); attacks and casts move on at `impact`, hit reactions don't wait.
@export_range(0.0, 1.0) var wait: float = 1.0
## Melee only. The clip's strikes, in order: the figure steps so that each one touches the target (MeleeLunge), and the
## last one is the impact (`impact` is not used). Empty = unknown: the figure bumps the target at `impact`.
@export var strikes: Array[StrikeMark] = []
## Melee only. Fractions of the played span at which the figure starts its step toward the target and starts stepping
## back (lunge_in < the first strike, the last strike <= lunge_out). -1 = no window: it steps in just before the first
## strike and back right after the last.
@export_range(-1.0, 1.0) var lunge_in: float = -1.0
@export_range(-1.0, 1.0) var lunge_out: float = -1.0
## Melee only. The step toward the target (board metres) the clip's footwork is made for: its feet walk that far while the
## board moves the figure. See UnitVisualDef.attack_steps.
@export var step: float = 0.0


func end_seconds(clip_length: float) -> float:
	return clip_length if to_seconds < 0.0 else minf(to_seconds, clip_length)


## Fraction of the played span at which the action lands: the last strike's, else `impact`.
func impact_share() -> float:
	return impact if strikes.is_empty() else strikes[-1].at


## Seconds the section takes to play at `speed`.
func played_seconds(clip_length: float) -> float:
	return maxf(end_seconds(clip_length) - from_seconds, 0.0) / speed
