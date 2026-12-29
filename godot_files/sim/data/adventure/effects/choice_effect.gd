class_name ChoiceEffect
extends OpenScreenEffect
## Offers several effects, of which the player takes one (docs/strategic design/items-and-map-sites.md §4). Opens its window; the
## choice is an order of its own (ChooseOrder), and the object is used up only then.

@export var options: Array[VisitEffect] = []


func describe() -> String:
	return "Choice: %s" % " or ".join(options.map(func(option: VisitEffect) -> String: return option.what()))


func uses_up() -> bool:
	return false


func validate(resource_ids: Array[StringName]) -> PackedStringArray:
	var errors := super(resource_ids)
	if options.size() < 2:
		errors.append("a choice needs at least 2 options")
	for option in options:
		if option == null:
			errors.append("empty option")
		elif option.window(null) != &"":
			errors.append("an option can't open a window")
		else:
			errors.append_array(option.validate(resource_ids))
	return errors
