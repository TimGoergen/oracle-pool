class_name StageCampaign
extends Resource

## Ordered collection of Arcade Campaign stages loaded from campaign_stages.tres.

@export var stages: Array[StageData] = []


func get_stage_count() -> int:
	return stages.size()


func get_stage(index: int) -> StageData:
	if stages.is_empty():
		return null
	return stages[clampi(index, 0, stages.size() - 1)]
