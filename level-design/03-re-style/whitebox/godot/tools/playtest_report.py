# -*- coding: utf-8 -*-
"""汇总盲测日志：python tools/playtest_report.py _playtest/t1 _playtest/t2 ...
输出每个测试者的里程碑（拿到东西、恢复供电）、每个房间花的步数、撞墙和交互失败次数、最长无进展段。"""
import json, os, sys, collections

for d in sys.argv[1:]:
    p = os.path.join(d, "log.jsonl")
    if not os.path.exists(p):
        continue
    rows = [json.loads(l) for l in open(p, encoding="utf-8") if l.strip()]
    rows = [r for r in rows if r["id"] > 0]
    out = [f"=== {os.path.basename(d)}：{len(rows)} 步，游戏内 {rows[-1]['t'] if rows else 0:.0f} 秒 ==="]
    room_steps = collections.Counter()
    blocked = fail_int = 0
    last_inv, last_pow = 0, 0
    last_prog = 0
    longest = (0, 0, "")
    for r in rows:
        room_steps[f"{r['floor']} {r['room'] or '?'}"] += 1
        if "被挡住" in r["result"]:
            blocked += 1
        if r["act"] == "interact" and "没有能交互" in r["result"]:
            fail_int += 1
        prog = r["inv"] != last_inv or r["power"] != last_pow
        for m in r["msgs"]:
            if m.startswith("获得") or "供电恢复" in m or "打开" in m or "解锁" in m or "撬掉" in m:
                prog = True
        if prog:
            gap = r["id"] - last_prog
            if gap > longest[0]:
                longest = (gap, last_prog, f"{r['floor']} {r['room']}")
            last_prog = r["id"]
            out.append(f"  第 {r['id']:3d} 步 [{r['floor']} {r['room']}] " + " / ".join(r["msgs"])[:120])
        last_inv, last_pow = r["inv"], r["power"]
    tail = rows[-1]["id"] - last_prog if rows else 0
    out.append(f"  撞墙/被挡 {blocked} 次，对空交互 {fail_int} 次；最长无进展 {max(longest[0], tail)} 步"
               + (f"（结尾 {tail} 步无进展，停在 {rows[-1]['floor']} {rows[-1]['room']}）" if tail >= longest[0] else
                  f"（第 {longest[1]}~{longest[1] + longest[0]} 步，到 {longest[2]} 才有进展）"))
    out.append("  各区域步数：" + "，".join(f"{k} {v}" for k, v in room_steps.most_common(12)))
    out.append(f"  最终：供电 {rows[-1]['power'] if rows else 0}/3，背包 {rows[-1]['inv'] if rows else 0} 件，通关 {rows[-1]['won'] if rows else False}")
    sys.stdout.buffer.write(("\n".join(out) + "\n\n").encode("utf-8"))
