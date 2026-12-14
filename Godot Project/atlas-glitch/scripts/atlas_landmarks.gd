extends RefCounted
## World-space anchors from the assembled v1.0.2 rooms. IDs belong to the
## daily journal. The three working hourglasses keep their original controls.
## Movable resident pieces, including the cup on the bar, are tracked separately.
const ROOMS := [
	[
		# TidalPorcelain010 includes two plates. This is the actual foam surface.
		{"id":"lagoon_latte", "title":"潮汐拿铁", "verb":"暖一暖手", "point":Vector3(-3.755, 0.705, -1.79), "span":0.17, "kind":4, "line":"奶泡里的浪花还没散。"},
		{"id":"medusa_lamp", "title":"水母吊灯", "verb":"点亮", "point":Vector3(-3.56, 2.52, -2.06), "span":0.76, "kind":1, "line":"杯沿映出一圈粉色的光。"},
		{"id":"reef", "title":"珊瑚苗圃", "verb":"照料", "point":Vector3(-2.64, 1.03, -3.32), "span":0.55, "kind":3, "line":"最细的枝尖冒出了新芽。"},
		{"id":"reading_pearl", "title":"珍珠阅读灯", "verb":"点亮", "point":Vector3(-3.94, 1.23, 2.17), "span":0.4, "kind":0, "line":"暖光落在了书脊上。"},
		{"id":"sea_atlas", "title":"海图集", "verb":"找航线", "point":Vector3(-3.77, 1.11, 3.25), "span":0.36, "kind":8, "line":"沿着星光，能找到回家的航线。"},
		{"id":"jelly_jar", "title":"水母标本瓶", "verb":"轻敲瓶身", "point":Vector3(3.956, 0.966, 0.094), "span":0.25, "kind":5, "line":"小水母吐出了一串气泡。"},
		{"id":"shell_shelf", "title":"贝壳壁灯", "verb":"唤醒", "point":Vector3(4.08, 2.86, -1.712), "span":0.4, "kind":1, "line":"贝壳里透出一点晨光。"},
		{"id":"sea_window", "title":"观海窗", "verb":"轻敲玻璃", "point":Vector3(0.28, 1.55, -4.24), "span":0.7, "kind":6, "line":"窗外的水纹一圈圈荡开了。"},
	],
	[
		{"id":"record", "title":"黑胶唱机", "verb":"落针", "point":Vector3(4.194, 0.568, 3.401), "span":0.32, "kind":7, "line":"唱针碰到了一段熟悉的旋律。"},
		{"id":"astrolabe", "title":"星盘挂钟", "verb":"拨动星盘", "point":Vector3(4.39, 1.135, 3.105), "span":0.54, "kind":8, "line":"两颗星又在这里相遇了。"},
		{"id":"coffee", "title":"复古咖啡机", "verb":"煮咖啡", "point":Vector3(-0.871, 1.076, 3.904), "span":0.24, "kind":4, "line":"最后一滴咖啡落进了壶里。"},
		{"id":"kettle", "title":"小水壶", "verb":"烧水", "point":Vector3(-0.42, 1.052, 3.935), "span":0.28, "kind":4, "line":"壶嘴冒出一缕白汽。"},
		{"id":"toast", "title":"烤面包机", "verb":"烤一片", "point":Vector3(0.0, 1.005, 3.935), "span":0.29, "kind":0, "line":"叮，刚好烤成了金黄色。"},
		{"id":"orbit_dial", "title":"舷壁星轨", "verb":"追踪轨道", "point":Vector3(4.39, 2.83, -1.45), "span":0.76, "kind":8, "line":"一颗卫星从光环边缘掠过。"},
		{"id":"aurora", "title":"极光舷窗", "verb":"寻找星座", "point":Vector3(-2.64, 1.73, -4.32), "span":0.67, "kind":8, "line":"舷窗外亮起了三颗小星星。"},
	],
	[
		{"id":"tea_cup", "title":"树下茶杯", "verb":"抿一口", "point":Vector3(0.30, 0.48, -1.15), "span":0.14, "kind":4, "line":"茶还是温的，有一点花香。"},
		{"id":"teapot", "title":"花园茶壶", "verb":"续一壶茶", "point":Vector3(0.07, 0.532, -1.25), "span":0.22, "kind":4, "line":"壶里的茶叶舒展开了。"},
		{"id":"rain_drop", "title":"窗边雨露", "verb":"听雨", "point":Vector3(3.0, 2.27, -2.7), "span":0.42, "kind":6, "line":"一滴雨里藏着一整片云。"},
		{"id":"desk_lamp", "title":"花瓣台灯", "verb":"点亮", "point":Vector3(2.0, 1.03, -1.55), "span":0.4, "kind":0, "line":"桌上开出了一朵光做的花。"},
		{"id":"desk_book", "title":"桌上手记", "verb":"翻一页", "point":Vector3(2.7, 0.835, -1.55), "span":0.31, "kind":3, "line":"两页纸间夹着一片嫩叶。"},
		{"id":"wind_chime", "title":"记忆风铃", "verb":"轻摇", "point":Vector3(1.41, 3.18, -2.685), "span":0.49, "kind":7, "line":"风停了，铃声还在。"},
		{"id":"petal_seed", "title":"花瓣种子", "verb":"浇水", "point":Vector3(-3.8, 0.425, 2.6), "span":0.51, "kind":3, "line":"种子冒出了第一片叶子。"},
		{"id":"cloud", "title":"云朵伙伴", "verb":"打招呼", "point":Vector3(0.55, 1.85, -2.5), "span":0.54, "kind":6, "line":"云朵轻轻抖落了几滴雨。"},
	],
]

## Footprints are clear for a standing 1.72 m capsule. The raised sea deck
## reaches y = 0.027. Markers sit above its surface, not the floor collider.
const DUST := [
	[
		{"title":"舱室中央", "point":Vector3(0.5, 0.04, 0.0)},
		{"title":"珍藏柜前", "point":Vector3(-2.25, 0.04, 2.25)},
		{"title":"观海窗前", "point":Vector3(1.25, 0.04, -2.25)},
	],
	[
		{"title":"驾驶舱外", "point":Vector3(0.5, 0.02, 0.25)},
		{"title":"观星展台前", "point":Vector3(-1.75, 0.02, -2.25)},
		{"title":"唱片柜前", "point":Vector3(2.75, 0.02, 2.75)},
	],
	[
		{"title":"茶垫旁", "point":Vector3(0.75, 0.02, 0.25)},
		{"title":"花床脚下", "point":Vector3(-2.25, 0.02, 2.75)},
		{"title":"书桌椅后", "point":Vector3(2.75, 0.02, 1.25)},
	],
]
