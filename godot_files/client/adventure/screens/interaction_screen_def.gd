class_name InteractionScreenDef
extends Resource
## One window on the adventure map (docs/ui/match-screen.md §4): client/adventure/screens/defs/<id>.tres. Without a scene it is
## a placeholder with a title and a text; a real screen (city, market…) replaces it by naming its scene.

## What OpenScreenEffect.screen asks for.
@export var id: StringName
## Title and text may use the words of InteractionContext.words in braces, e.g. "{hero}".
@export var title: String
@export_multiline var text: String
@export var close_text := "Close"
## Its root must be an InteractionScreen.
@export var scene: PackedScene
