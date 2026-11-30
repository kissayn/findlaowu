class_name RSLevels
extends RefCounted

## outro：本关通关后播放的结尾剧情（scene 对应 outro.gd 里的程序化插画）。
## stamp_item：本关需要收集的道具类型（room_tile.gd 负责画出对应小图标）。
static func all() -> Array:
	return [
		{
			"title": "听见叫声", "id": "call", "act": 1, "chapter": "下井", "tag": "认识移动",
			"win_title": "跟着爪印下去了。", "win_note": "井盖在身后合上，叫声还留在耳朵里。",
			"intro": "喵呜——\n叫声就在附近。",
			"note": "点击带箭头的房间，把它搬进空位。口对齐了，再点一次就能钻过去。",
			"ports": [6, 3, 10, 12, 5, 3, 3, 9],
			"cells": [1, 2, 3, 4, 0, 5, 6, -1, 7], "player": 4, "goal": 7, "stamps": [], "optimal": 2,
			"outro": [
				{"image":"res://assets/outro/level1.png","scene":"manhole","lines":["井盖下面，一串小猫爪印往黑暗里延伸。","主人跟了上去。"]},
			],
		},
		{
			"title": "先挪窝", "id": "move", "act": 1, "chapter": "下井", "tag": "站位与顺序",
			"win_title": "铃声从更深处传来。", "win_note": "老吴就在这层管道的某处，再往里走。",
			"intro": "想搬脚下的管子，\n得先站到别处去。",
			"note": "试着先向下走。你站着的房间搬不动，换个落脚点会多出选择。",
			"ports": [5, 15, 10, 10, 9, 7, 9, 7],
			"cells": [6, 2, -1, 0, 4, 5, 1, 7, 3], "player": 3, "goal": 7, "stamps": [], "optimal": 10,
			"outro": [
				{"image":"res://assets/outro/level3.png","scene":"bell_far","lines":["远处传来一声很轻的铃铛响，又没了。","主人加快脚步。"]},
			],
		},
		{
			"title": "湿爪印", "id": "bell", "act": 1, "chapter": "循声", "tag": "第一处踪迹",
			"win_title": "铃铛收进了口袋。", "win_note": "绳扣磨断了——它已经走了很久。",
			"intro": "最短的路，\n不经过爪印的方向。",
			"note": "先去有标记的房间捡起老吴的铃铛，再去深处。线索跟着房间一起移动。",
			"ports": [3, 3, 5, 15, 7, 6, 13, 11],
			"cells": [6, 1, 4, 3, 5, 2, -1, 7, 0], "player": 8, "goal": 7, "stamps": [5], "optimal": 12,
			"stamp_item": "bell",
			"outro": [
				{"image":"res://assets/outro/level4.png","scene":"bell_pick","lines":["格子上躺着老吴的铃铛，绳扣磨断了。","主人捡起来揣好，继续往前。"]},
			],
		},
		{
			"title": "好远的一声喵", "id": "far", "act": 1, "chapter": "循声", "tag": "为后来铺路",
			"win_title": "一撮猫毛，一点线索。", "win_note": "急停的爪印说明：它也听见了你。",
			"intro": "叫声从很远的地方，\n传了过来。",
			"note": "看清每个管口的方向。你可能得先挪开深处，才能把有标记的房间递过来。",
			"ports": [9, 10, 9, 10, 15, 11, 9, 12],
			"cells": [6, 3, 0, 2, 7, 5, -1, 4, 1], "player": 2, "goal": 7, "stamps": [5], "optimal": 17,
			"stamp_item": "fur",
			"outro": [
				{"image":"res://assets/outro/level5.png","scene":"fur","lines":["一撮老吴的毛粘在格子上，旁边的爪印乱糟糟的，像急停过。","主人收好毛，顺着印子走。"]},
			],
		},
		{
			"title": "借道", "id": "detour", "act": 1, "chapter": "深处", "tag": "交换与回环",
			"win_title": "窄缝外面有光。", "win_note": "猫叫声近得让人心跳加快。",
			"intro": "借一间房落脚，\n让整片管道慢慢转身。",
			"note": "先拿近处那条踪迹，再安排另一处。每走一步，能搬的管子都会变。",
			"ports": [14, 11, 11, 9, 12, 9, 14, 9],
			"cells": [2, -1, 1, 7, 5, 0, 4, 3, 6], "player": 5, "goal": 7, "stamps": [5, 6], "optimal": 25,
			"stamp_items": ["strip", "collar"],
			"outro": [
				{"image":"res://assets/outro/level7.png","scene":"collar","lines":["项圈剩下的一截皮带卡在窄缝里，是从这里拽下来的。","前面有光，还有猫叫。主人挤了过去。"]},
			],
		},
		{
			"title": "最深处", "id": "deep", "act": 1, "chapter": "深处", "tag": "只差一步",
			"win_title": "灯下的影子窜走了。", "win_note": "它钻进了更深的泵房。水声从铁梯下面传上来。",
			"intro": "当所有管口相遇，\n喵声就成了隔壁。",
			"note": "先走到下面的房间，空出起点。慢慢搬，给两处踪迹和深处安排一次相遇。",
			"ports": [5, 3, 9, 9, 3, 9, 5, 10],
			"cells": [-1, 2, 1, 0, 7, 4, 3, 6, 5], "player": 3, "goal": 7, "stamps": [5, 6], "optimal": 27,
			"stamp_items": ["paw", "paw"],
			"outro": [
				{"scene":"light_ahead","lines":["拐过最后一道弯，灯下蹲着一团熟悉的影子。","“老吴！”它回头看了你一眼——然后窜进了更深的泵房。"]},
				{"scene":"descent","lines":["泵房中央有一道铁梯，往下是轰隆隆的水声。","爪印一路延伸到梯口，消失在黑暗里。","你握住扶手，往下爬。"]},
			],
		},
		{
			"title": "齿轮之间", "id": "pump1", "act": 2, "chapter": "泵房之下", "tag": "更大的棋盘",
			"win_title": "齿轮缝里一闪。", "win_note": "一团橘色的影子从泵房齿轮间窜了过去——是老吴，它跑进更深处了。",
			"intro": "铁梯尽头是巨大的泵房。\n房间在这里大了一整圈。",
			"note": "十六个房间、一格空位。搬法不变，但路更绕了——看清每个房间的管口再动手。",
			"width": 4,
			"ports": [15, 12, 15, 9, 13, 15, 11, 15, 15, 9, 15, 13, 15, 15, 1],
			"cells": [1, 2, 10, 3, 0, 5, -1, 7, 8, 6, 9, 11, 12, 4, 13, 14], "player": 14, "goal": 14, "stamps": [6], "ref": 15,
			"stamp_items": ["yarn"],
			"outro": [
				{"scene":"pump_hall","lines":["泵厅的齿轮缓缓转动，影子在管壁上一闪而过。","水声的方向，就是它去的方向。"]},
			],
		},
		{
			"title": "只进不出", "id": "valve1", "act": 2, "chapter": "泵房之下", "tag": "单向阀门",
			"win_title": "阀门后面有水声。", "win_note": "有些管道只进不出——顺着箭头走，别硬闯。",
			"intro": "管道上多了些箭头。\n进去的路和出来的路，不是同一条。",
			"note": "带箭头的门是单向阀：只进不出或只出不进。看清箭头方向，别把老吴的路堵死。",
			"width": 4,
			"ports": [15, 12, 15, 9, 13, 15, 11, 15, 15, 9, 15, 13, 15, 15, 1],
			"cells": [0, 1, 3, 7, 4, 5, 2, 11, 8, 9, 6, 14, 12, 13, 10, -1], "player": 14, "goal": 14, "stamps": [], "ref": 10,
			"valves": [{"room":14,"dir":0,"mode":"in"}],
			"outro": [
				{"scene":"valve_turn","lines":["一只巨大的阀门轮盘卡在管道上，箭头全部指向深处。","老吴的爪印绕着轮盘转了半圈，钻进了阀门的另一侧。"]},
			],
		},
		{
			"title": "锁着的缝", "id": "gate1", "act": 2, "chapter": "泵房之下", "tag": "道具开门",
			"win_title": "缝隙松动了。", "win_note": "老吴留下的东西，正好能填进这道缝里。",
			"intro": "深井的入口被东西堵住了。\n得先找到能把它打开的东西。",
			"note": "带锁的门需要老吴的遗物才能打开。先把有标记的房间递到手边，再去开锁。",
			"width": 4,
			"ports": [15, 9, 15, 13, 12, 15, 15, 9, 15, 15, 15, 12, 15, 13, 8],
			"cells": [1, -1, 10, 3, 0, 2, 5, 7, 8, 6, 9, 11, 12, 4, 13, 14], "player": 14, "goal": 14, "stamps": [2], "ref": 15,
			"stamp_items": ["bell"],
			"gates": [{"room":14,"dir":3,"need":"bell"}],
			"outro": [
				{"scene":"gate_slit","lines":["深井入口的窄缝卡着一个旧锁扣，形状和老吴的铃铛一模一样。","咔哒一声，缝开了。"]},
			],
		},
		{
			"title": "回声", "id": "echo", "act": 2, "chapter": "泵房之下", "tag": "昏暗视野",
			"win_title": "叫声在墙壁间打转。", "win_note": "灯照不到的地方，耳朵就是眼睛。",
			"intro": "这里的灯坏了几盏。\n只能看清脚边的几间房。",
			"note": "黑下来的房间还在原位，只是看不清。记住布局，或者搬着搬着就看见了。",
			"width": 4,
			"ports": [15, 15, 11, 15, 15, 13, 15, 15, 15, 15, 9, 15, 15, 15, 1],
			"cells": [4, 0, 1, 3, 8, 5, 2, 7, 12, -1, 6, 11, 9, 10, 13, 14], "player": 14, "goal": 14, "stamps": [9], "ref": 11,
			"stamp_items": ["fish"],
			"dim": true,
			"outro": [
				{"scene":"echo_waves","lines":["喵——一声，两声，回声从四面八方涌过来。","真假难辨，但有一声比刚才更近了。"]},
			],
		},
		{
			"title": "涨水", "id": "flood", "act": 2, "chapter": "泵房之下", "tag": "三重机关",
			"win_title": "水漫过管壁。", "win_note": "阀门、遗物、还有不断上涨的水——都得顾着。",
			"intro": "水声变得很近。\n这一层的泵，好像停了一半。",
			"note": "单向阀和锁着的缝同时出现。先规划路线，再动每一间房。",
			"width": 4,
			"ports": [9, 15, 12, 15, 15, 11, 15, 13, 15, 9, 15, 15, 12, 15, 8],
			"cells": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 14, 12, 13, 10, -1], "player": 14, "goal": 14, "stamps": [4, 9], "ref": 14,
			"stamp_items": ["fur", "collar"],
			"valves": [{"room":2,"dir":2,"mode":"in"},{"room":12,"dir":1,"mode":"in"}],
			"gates": [{"room":14,"dir":3,"need":"collar"}],
			"outro": [
				{"scene":"flood_rising","lines":["水漫过管壁，脚步声开始打滑。","老吴在管子上轻巧地跳了一下——它早就找到高处了。"]},
			],
		},
		{
			"title": "最深处·泵房", "id": "finale", "act": 2, "chapter": "泵房之下", "tag": "老吴就在里面",
			"win_title": "灯下，那团影子。", "win_note": "这一次，它没有跑。",
			"intro": "泵房的最深处。\n喵声近得像贴着耳朵。",
			"note": "所有机关都在这里了。慢慢来——它已经等了你一路。",
			"width": 4,
			"ports": [15, 12, 15, 13, 9, 15, 15, 11, 15, 15, 12, 15, 13, 15, 1],
			"cells": [4, 1, 2, -1, 8, 0, 7, 3, 9, 5, 6, 11, 10, 12, 13, 14], "player": 14, "goal": 14, "stamps": [1, 6, 11], "ref": 21,
			"stamp_items": ["yarn", "fish", "paw"],
			"valves": [{"room":4,"dir":0,"mode":"out"},{"room":8,"dir":2,"mode":"in"}],
			"gates": [{"room":13,"dir":0,"need":"paw"}],
			"outro": [
				{"scene":"light_ahead","lines":["拐过最后一道弯，检修灯下蹲着一团熟悉的影子。","老吴回头看了你一眼，尾巴慢慢摇了摇。"]},
				{"image":"res://assets/outro/level8.png","scene":"reunion","lines":["它扑进怀里的力气，一点也没少。","“找到你了，老吴。”"]},
			],
		},
	]
