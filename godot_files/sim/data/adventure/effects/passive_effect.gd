class_name PassiveEffect
extends MapObjectEffect
## Works for the object's owner all the time.


## Resource id -> amount the owner gets every day end.
func daily_income() -> Dictionary[StringName, int]:
	return {}


## By how many percent the owner's daily income from this territory's objects grows.
func income_bonus_pct() -> int:
	return 0
