class_name RSLevels
extends RefCounted

## outro：本关通关后播放的结尾剧情（scene 对应 outro.gd 里的程序化插画）。
## stamp_item：本关需要收集的道具类型（room_tile.gd 负责画出对应小图标）。
static func all() -> Array:
	return [
		{
			"title": "听见叫声", "chapter": "下井", "tag": "认识移动",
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
			"title": "一格空位", "chapter": "下井", "tag": "整理空间",
			"win_title": "岔路就在前面。", "win_note": "爪印比刚才更急，你的脚步也是。",
			"intro": "一格空位，\n就是所有的路。",
			"note": "先整理右边的管子，让你站的房间有口可走。深处的方向也可以搬。",
			"ports": [11, 3, 9, 13, 5, 15, 14, 15],
			"cells": [0, -1, 1, 7, 4, 3, 5, 2, 6], "player": 0, "goal": 7, "stamps": [], "optimal": 8,
			"outro": [
				{"image":"res://assets/outro/level2.png","scene":"fork","lines":["岔路口，爪印往右边去了，步子比刚才急。","主人拐进右边。"]},
			],
		},
		{
			"title": "先挪窝", "chapter": "下井", "tag": "站位与顺序",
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
			"title": "湿爪印", "chapter": "循声", "tag": "第一处踪迹",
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
			"title": "好远的一声喵", "chapter": "循声", "tag": "为后来铺路",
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
			"title": "又是爪印", "chapter": "循声", "tag": "两处踪迹",
			"win_title": "半根猫条，还带着咬痕。", "win_note": "它跑得不远。再快一点。",
			"intro": "两处踪迹，\n一张会变的地图。",
			"note": "两处标记不分先后。先想好在哪落脚，再调换周围的管子。",
			"ports": [3, 11, 3, 14, 3, 11, 6, 7],
			"cells": [6, 7, -1, 2, 4, 1, 3, 5, 0], "player": 8, "goal": 7, "stamps": [5, 6], "optimal": 19,
			"stamp_item": "strip",
			"outro": [
				{"image":"res://assets/outro/level6.png","scene":"strip","lines":["咬开的半根猫条躺在格子上，老吴没吃完就跑了。","主人捡起来，继续往前。"]},
			],
		},
		{
			"title": "借道", "chapter": "深处", "tag": "交换与回环",
			"win_title": "窄缝外面有光。", "win_note": "猫叫声近得让人心跳加快。",
			"intro": "借一间房落脚，\n让整片管道慢慢转身。",
			"note": "先拿近处那条踪迹，再安排另一处。每走一步，能搬的管子都会变。",
			"ports": [14, 11, 11, 9, 12, 9, 14, 9],
			"cells": [2, -1, 1, 7, 5, 0, 4, 3, 6], "player": 5, "goal": 7, "stamps": [5, 6], "optimal": 25,
			"stamp_item": "collar",
			"outro": [
				{"image":"res://assets/outro/level7.png","scene":"collar","lines":["项圈剩下的一截皮带卡在窄缝里，是从这里拽下来的。","前面有光，还有猫叫。主人挤了过去。"]},
			],
		},
		{
			"title": "最深处", "chapter": "深处", "tag": "老吴就在里面",
			"win_title": "找到你了，老吴。", "win_note": "铃铛没了，爪子全是泥。它扑进怀里的力气，一点也没少。",
			"intro": "当所有管口相遇，\n喵声就成了隔壁。",
			"note": "先走到下面的房间，空出起点。慢慢搬，给两处踪迹和深处安排一次相遇。",
			"ports": [5, 3, 9, 9, 3, 9, 5, 10],
			"cells": [-1, 2, 1, 0, 7, 4, 3, 6, 5], "player": 3, "goal": 7, "stamps": [5, 6], "optimal": 27,
			"stamp_item": "paw",
			"outro": [
				{"scene":"light_ahead","lines":["拐过最后一道弯，灯下蹲着一团熟悉的影子。","老吴愣了一下，随即“喵”地一声扑过来。"]},
				{"image":"res://assets/outro/level8.png","scene":"reunion","lines":["主人把它抱进怀里，铃铛没了，爪子全是泥。","“找到你了，老吴。”"]},
			],
		},
	]
