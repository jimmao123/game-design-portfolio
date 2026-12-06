# Unity flattened JSON -> UE JSON (adds English labels, since UE TextRender has no CJK font by default)
import json, sys
src, dst = sys.argv[1], sys.argv[2]
d = json.load(open(src, encoding='utf-8'))
LOCK = {'接头插件': 'Joint Plug', '接头插件Joint Plug': 'Joint Plug', '两个接头插件': '2x Joint Plug',
        '单向:另一侧解锁': 'One-way (unlock from other side)', '腕带Lv1': 'Wristband Lv1', '腕带Lv2': 'Wristband Lv2',
        '腕带Lv3': 'Wristband Lv3', '三块石英(月/日/星)': '3 Quartz (Moon/Sun/Star)', '东翼钥匙卡': 'East Wing Keycard',
        '西翼钥匙卡': 'West Wing Keycard', '红宝石': 'Ruby', '食品储藏室钥匙(厨师掉落)': 'Pantry Key (Chef drop)',
        '扳手': 'Wrench', '天使钥匙(Cherub Key)': 'Cherub Key', '画后拉杆(机关门)': 'Lever behind painting'}
MK = {'elevator': lambda m: 'Elevator -> ' + m['toFloor'] if m['toFloor'] else "Victor's Elevator",
      'ladder': lambda m: 'Ladder up to 3F Attic Storage', 'save': lambda m: 'Save / Item Box',
      'spawn': lambda m: 'Grace start', 'column': lambda m: ''}
miss = set()
for x in d['doors']:
    x['lockEn'] = LOCK.get(x['lock'], x['lock'])
    if x['lock'] and x['lock'] not in LOCK: miss.add(x['lock'])
for m in d['markers']:
    m['labelEn'] = MK.get(m['type'], lambda m: m['type'])(m)
json.dump(d, open(dst, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
print('rooms', len(d['rooms']), 'walls', len(d['walls']), 'doors', len(d['doors']), 'missing lock names', miss)
