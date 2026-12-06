extends Node
## 全局状态（自动加载为 Game）：背包、三路供电、守点计时、消息。

signal message(text: String)
signal power_changed(which: String)
signal inventory_changed
signal state_changed

const HOLD_SECONDS := 90.0
const POWER_NAME := {"west": "西翼", "east": "东翼", "b1": "地下"}

var inventory: Array = ["手枪"]
var power := {"west": false, "east": false, "b1": false}
var flags := {}
var noise_count := 0
var ui_open := false
var nav_dirty := false   # 门开关 / 机关移动后，自动测试要重新烘导航
var hold_time_left := -1.0
var won := false
var lift_here := false
var autotest := false
var fuzz := false
var shots_dir := ""
var report_path := ""
var agent_dir := ""
var checkpoint := ""
var log_lines: Array = []
var player = null
var hud = null
var level = null


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--autotest":
			autotest = true
		elif a == "--fuzz":
			fuzz = true
		elif a.begins_with("--shots="):
			shots_dir = a.substr(8)
		elif a.begins_with("--checkpoint="):
			checkpoint = a.substr(13)
		elif a.begins_with("--agent="):
			agent_dir = a.substr(8)
		elif a.begins_with("--report="):
			report_path = a.substr(9)


func has_item(n) -> bool:
	return n != null and inventory.has(n)


func add_item(n: String) -> void:
	flags["got_" + n] = true
	# 同名弹药合并："手枪弹 ×10" + "手枪弹 ×10" = "手枪弹 ×20"
	if " ×" in n:
		var base := n.get_slice(" ×", 0)
		for i in inventory.size():
			var it: String = inventory[i]
			if it.begins_with(base + " ×"):
				inventory[i] = "%s ×%d" % [base, int(it.get_slice(" ×", 1)) + int(n.get_slice(" ×", 1))]
				inventory_changed.emit()
				msg("获得：" + n)
				return
	if n.begins_with("腰包"):
		flags["pouch"] = int(flags.get("pouch", 0)) + 1
		inventory_changed.emit()
		msg("获得：腰包。能多带两样东西了。")
		return
	inventory.append(n)
	inventory_changed.emit()
	msg("获得：" + n)


func msg(t: String) -> void:
	log_lines.append(t)
	print("[MSG] ", t)
	message.emit(t)


func set_power(w: String) -> void:
	if power[w]:
		return
	power[w] = true
	power_changed.emit(w)
	state_changed.emit()


func power_count() -> int:
	var n := 0
	for k in power:
		if power[k]:
			n += 1
	return n


func noise(src: String) -> void:
	noise_count += 1
	print("[NOISE] ", src)


func start_hold() -> void:
	hold_time_left = HOLD_SECONDS
	state_changed.emit()


func objective() -> String:
	if won:
		return "通关：乘货梯离开了博物馆"
	if lift_here:
		return "目标：货梯到了，走进去"
	if hold_time_left > 0.0:
		return "守住卸货平台：还剩 %d 秒" % int(ceil(hold_time_left))
	if power_count() < 3:
		var left: Array = []
		var told: bool = flags.get("read_guide_map", false) or flags.get("seen_panel", false) or power_count() > 0   # 没读到之前只知道是哪三路
		for k in [["west", "西翼二层·鸟类馆", "西翼"], ["east", "东翼二层·修复室", "东翼"], ["b1", "地下·发电机房", "地下"]]:
			if not power.get(k[0], false):
				left.append(k[1] if told else k[2])
		var memo := ""
		# 读过的文件里记下的下一步（像 RE 的文件栏，写进 Tab 菜单的目标里）
		if power.east and not power.b1 and (flags.get("read_restore_log", false) or flags.get("read_gen_sign", false) or has_item("启动钥匙")):
			var need: Array = []
			if not has_item("金卡") and flags.get("read_restore_log", false):
				need.append("金卡（西翼二层档案室）")
			if not has_item("启动钥匙") and flags.get("read_gen_sign", false):
				need.append("启动钥匙（馆长办公室）")
			if not has_item("柴油") and flags.get("read_gen_sign", false):
				need.append("柴油（地下藏品库房）")
			memo = "\n笔记：" + ("还缺 " + "、".join(PackedStringArray(need)) if need.size() > 0 else ("启动钥匙到手，发电机那边还缺什么得下去看看" if has_item("启动钥匙") else "发电机那边什么情况还不清楚，得下去看看") if not (has_item("启动钥匙") and has_item("柴油")) else "东西齐了，去地下的洗消间（出楼梯往东，走廊北墙的金卡门）")
		elif not power.west and flags.get("read_guide_map", false):
			memo = "\n导览图：鸟类馆在西翼二层"
		elif power.west and not power.east and flags.get("read_guide_map", false):
			memo = "\n导览图：修复室在东翼二层"
		if not power.east and flags.get("need_保险丝", false):
			memo = "\n借条：" + ("保险丝拿到了，回修复室装上" if has_item("保险丝") else "东翼配电箱的保险丝在演讲厅投影机那里")
		if flags.get("need_蓝卡", false) and not has_item("蓝卡") and not flags.get("got_蓝卡", false):
			memo += "
蓝卡：读卡器上印着船锚，和船头牌子上的一样"
		return "目标：恢复三路供电（%d/3）\n还没恢复：%s%s" % [power_count(), "、".join(left), memo]
	return "目标：去卸货平台，启动出口货梯（洗消间再往前，货运通道过去）"


func _process(delta: float) -> void:
	if lift_here and not won and player:
		var pp: Vector3 = player.global_position
		if pp.y < -2.0 and pp.x > 44.5 and pp.x < 47.5 and pp.z > 24.5:
			won = true
			msg("货梯门关上了。")
			state_changed.emit()
	if hold_time_left > 0.0:
		hold_time_left -= delta
		if hold_time_left <= 0.0:
			hold_time_left = 0.0
			lift_here = true   # 货梯到了：要自己走进去才算逃出
		state_changed.emit()
