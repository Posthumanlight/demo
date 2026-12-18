class_name OrderPhase
extends RefCounted
## Which phase of a battle an order type belongs to (BattleOrderHandler.phase, docs/design/deployment.md).
## BattleEngine accepts battle orders only once round 1 has started, and deployment orders only while a side deploys.

const BATTLE := &"battle"
const DEPLOYMENT := &"deployment"
