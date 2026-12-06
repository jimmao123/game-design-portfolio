extends Node3D
## 敌人占位的“调查”文字：静态人偶暂时没有 AI，靠一句描述告诉玩家它的状态。

var text := ""


func get_prompt(_p) -> String:
	return "E:调查 · 人影"


func interact(_p) -> void:
	Game.msg(text)
