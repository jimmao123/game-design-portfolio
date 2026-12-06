# -*- coding: utf-8 -*-
"""盲测命令行：向正在运行的白盒发一个动作，等它执行完，打印屏幕信息和截图路径。

用法：python agent_play.py <测试目录> <动作> [参数]
  turn <度>          向右转为正、向左转为负，例如 turn 90 / turn -45
  look <度>          把视线俯仰设到这个角度（绝对值，不是累加）：0 平视，正数抬头，负数低头（-70 ~ 70）
  move <方向> <米>   forward / back / left / right，例如 move forward 3（遇到障碍会停）
  crouch on|off      蹲下 / 站起
  interact           对准星前的东西按 E（开门、拾取、阅读、按按钮……）
  close              关闭正在显示的文字窗口
  code <数字>        密码拨盘打开时输入密码
  wait <秒>          原地等待
  map                打开 / 收起地图（读到过的图才有内容）
  menu               打开 / 收起 Tab 菜单（目标、背包）
  observe            不动，只看一眼
"""
import json, os, sys, time

if len(sys.argv) < 3:
    print(__doc__)
    sys.exit(1)
d = sys.argv[1]
act = sys.argv[2]
arg = " ".join(sys.argv[3:])
obs_p = os.path.join(d, "obs.json")


def read_obs():
    for _ in range(20):
        try:
            with open(obs_p, encoding="utf-8") as f:
                return json.load(f)
        except Exception:
            time.sleep(0.1)
    return None


cur = read_obs()
nid = (cur["id"] if cur else 0) + 1
tmp = os.path.join(d, "cmd.tmp")
with open(tmp, "w", encoding="utf-8") as f:
    json.dump({"id": nid, "act": act, "arg": arg}, f, ensure_ascii=False)
for _try in range(30):
    try:
        os.replace(tmp, os.path.join(d, "cmd.json"))
        break
    except PermissionError:
        time.sleep(0.2)
t0 = time.time()
while time.time() - t0 < 120:
    o = read_obs()
    if o and o.get("id") == nid:
        s = o["screen"]
        out = [f"第 {nid} 步  结果：{o['result']}",
               f"位置：{s['location']}",
               f"{s['objective']}",
               f"{s['inventory']}",
               f"准星提示：{s['crosshair_prompt'] or '（无）'}"]
        if s["new_messages"]:
            out.append("新消息：" + " / ".join(s["new_messages"]))
        if s["popup_text"]:
            out.append("文字窗口：\n" + s["popup_text"])
        if s["code_dial_open"]:
            out.append("密码拨盘已打开（用 code <数字> 输入）")
        out.append(f"截图：{o['screenshot']}")
        sys.stdout.buffer.write(("\n".join(out) + "\n").encode("utf-8"))
        sys.exit(0)
    time.sleep(0.15)
print("游戏没有响应（120 秒超时）")
sys.exit(2)
