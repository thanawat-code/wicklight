class_name PixelArt
extends RefCounted
## All game sprites as character grids (one letter = one palette colour, "." = clear).
## Textures are built at runtime with a 1 px auto outline and cached, so the game ships no image files.
## Variants recolour a sprite by remapping palette letters (enemy colours, brazier flames).
## Modes: NORMAL, FLASH (white silhouette for hit flashes), GLOW (only emissive pixels: eyes, flames).

enum { NORMAL, FLASH, GLOW }

const PAL := {
	"k": "17121f",
	"b": "2b3f74", "c": "4466b0", "d": "1e2b52",
	"f": "f1e4c4",
	"y": "9a6a2f", "Y": "ffcf5a", "W": "fff4cf",
	"p": "6a4fe0", "P": "9b84ff", "q": "3d2a8f", "o": "ffe9a8",
	"t": "3fd6c3", "T": "a6fff2", "u": "188a80",
	"m": "b8336e", "M": "e0609a", "n": "6e1640", "h": "e8dcc8",
	"a": "e0a84f", "A": "ffd68a", "z": "8a5a1c",
	"r": "ff4d6d", "R": "ffb3c1",
	"g": "6b6f80", "G": "9a9fb3", "x": "3d404d",
	"w": "e9e6f5", "v": "a9a3c6",
	"l": "7a4a24", "L": "a86b35",
	"i": "3d2b6b", "I": "5e47a0", "j": "20163d",
	"s": "6b1d3a", "S": "9c3358", "X": "2a0b17",
	"e": "3c8a4a", "E": "6cc070",
	"B": "7ec8ff", "F": "c9ecff",
	"O": "ff9a4a", "V": "c8b6ff", "U": "efe2ff",
}
const EMISSIVE := "oYWrRTBU"

const SPRITES := {
	# ---------------------------------------------------------------- characters
	"keeper": [
		"....dddd......",
		"...dbbbbd.....",
		"..dbcbbbbd....",
		"..dbcffffd....",
		"..dbfkffkf....",
		"..dbffffff....",
		"..ddbffffd..y.",
		".dbbcbbbbbd.y.",
		".dbcbbbbbbdyYy",
		".dbcbbbbbfdYWY",
		".dbcbbbbbbdyYy",
		".dbbbbbbbbd.y.",
		"..dbbbbbbd....",
		"..ddb..bdd....",
		"..kk....kk....",
	],
	"shade": [
		"....pppppp....",
		"..ppPPPppppp..",
		".ppPPpppppppq.",
		".pPpoopppoopq.",
		"ppppoopppoopqq",
		"pppppppppppqqq",
		"ppppppkkpppqqq",
		"pppppppppppqqq",
		".pppppppppqqq.",
		".ppppppppqqqq.",
		"..pppqqpppqq..",
		"..ppq..ppq.q..",
		"...p....p.....",
	],
	"wisp": [
		".....T......",
		"....TT......",
		"...TtT...T..",
		"...ttt..tT..",
		"..tttTt.tt..",
		"..ttTTttttt.",
		".tttTTTttttu",
		".ttokTTokttu",
		".tttTTTtttuu",
		".ttttttttuuu",
		"..ttttttuuu.",
		"...tttuuu...",
	],
	"brute": [
		"..h..........h..",
		"..hh........hh..",
		"...hmmmmmmmmh...",
		"..mmMMmmmmmmmm..",
		".mMMmmmmmmmmmmn.",
		".mMmmrkmmkrmmnn.",
		".mmmmmmmmmmmmnn.",
		".mmmmhkhkhkmmnn.",
		"mmMmmmmmmmmmmnnn",
		"mMmmmmmmmmmmnnnn",
		"mmmmmmmmmmmnnnnn",
		".mmmm.mmmm.nnnn.",
		".mmm..mmm...nnn.",
		".nnn..nnn...nnn.",
	],
	"stalker": [
		".....aaaaa......",
		"...aaAAaaaaa....",
		"..aAAaaaaaaaz...",
		".aAaaarorraazz..",
		".aaaaarrraaazzz.",
		".aaaaaaaaaazzzz.",
		"..aaazhzhzzzz...",
		"...aaa.aa.zzz...",
		"..aa..aa..zz.z..",
		".aa..aa....zz.z.",
		".a..aa......z..z",
		"a..aa........z.z",
	],
	"snuffer": [
		"....g..g....",
		"...gGggGg...",
		"..gGGgggggg.",
		".gGggggggggx",
		".ggoogggoogx",
		".ggoogggoogx",
		"gggggggggggx",
		"gggggkkggggx",
		"ggggggggggxx",
		".gggggggggx.",
		"..ggxggxggx.",
		"...g..g..x..",
	],
	"warden": [
		".......jjjjjj.......",
		"......jIjIjIjj......",
		".....jIjrrrrjIj.....",
		".....jjrRRRRrjj.....",
		".....jIrRRRRrIj.....",
		".....jjjrrrrjjj.....",
		"......jjjjjjjj......",
		"...jjiiiIIIIiiijj...",
		"..jiiIIIIIIIIIiiij..",
		".jiiIIiiiiiiiiIIiij.",
		".jiIIiiijjjjiiiIIij.",
		"jiiIiiijrrrrjiiiIiij",
		"jiIIiiijrRRrjiiiIIij",
		"jiIiiiijrrrrjiiiiIij",
		".jiiiiiijjjjiiiiiij.",
		".jIjiiiiiiiiiiiijIj.",
		".jIj.jiiiiiiiij.jIj.",
		".jjj.jiiijjiiij.jjj.",
		".....jiij..jiij.....",
		".....jiij..jiij.....",
		"....jjiij..jiijj....",
		"....jjjjj..jjjjj....",
	],
	"wren": [
		"....eeee......",
		"...eEEEEe.....",
		"..eEeeeeEe....",
		"..eEffffEe....",
		"..efkffkfe....",
		"..eeffffee....",
		"...effffe.....",
		"..eLeeeeeLe...",
		".eELeeeeeLEe..",
		".eEeeeeeeeEe..",
		".ffeeeeeeeff..",
		"..eeeeeeeee...",
		"..ee....ee....",
		"..ll....ll....",
		"..kk....kk....",
	],
	"bram": [
		"...xxxxxx.....",
		"..xxxxxxxx....",
		"..xffffffx....",
		"..fkffffkf....",
		"..ffffffff....",
		"..ffhhhhff....",
		"..fhhhhhhf....",
		".LLhhhhhhLL...",
		"fLLLLLLLLLLf..",
		"fLlllllllLLf..",
		"fLllllllllLf..",
		".Lllllllllll..",
		".LLLLLLLLLLL..",
		"..xxx..xxx....",
		"..kkk..kkk....",
	],
	"smith": [
		"...xxxxx....",
		"..xxxxxxx...",
		"..xffffffx..",
		"..fkffkff...",
		"..ffffffff..",
		"...fxxxxf...",
		"..LLLLLLLL..",
		".fLllllllLf.",
		".fLllllllLf.",
		"..Lllllllll.",
		"..LLLLLLLL..",
		"..xx...xx...",
	],
	"healer": [
		"....eeee....",
		"...eEEEee...",
		"..eEffffee..",
		"..efkffkfe..",
		"..eeffffee..",
		".eeEeeeeeee.",
		".eEeeeeeeeee",
		".eEeeewweeee",
		".eeeeewweeee",
		"..eeeeeeeee.",
		"..eeeeeeeee.",
		"...kk...kk..",
	],
	"house": [
		"........SSSS........",
		"......SSSSSSSS......",
		"....SSSSSSSSSSSS....",
		"..SSSSSSSSSSSSSSSS..",
		"SSSSSSSSSSSSSSSSSSSS",
		"ssssssssssssssssssss",
		".llllllllllllllllll.",
		".lLLLLLLLLLLLLLLLLl.",
		".lLYYYLLLLLLLLYYYLl.",
		".lLYWYLLLLLLLLYWYLl.",
		".lLYYYLLLyyLLLYYYLl.",
		".lLLLLLLLyyLLLLLLLl.",
		".lLLLLLLyyyyLLLLLLl.",
		".lllllllyyyylllllll.",
	],
	"moth": [
		"vw......wv",
		"wwww..wwww",
		"wvwwkkwwvw",
		"wwwwkkwwww",
		".wwwkkwww.",
		"..wv..vw..",
	],
	# ---------------------------------------------------------------- world objects
	"brazier": [
		".....Y........",
		".....YY..Y....",
		"....YWY.YY....",
		"...YWWYYWY....",
		"...YWWWWWYY...",
		"..gGGGGGGGGg..",
		"..gGgggggggx..",
		"...gggggggx...",
		"....xgggxx....",
		".....xggx.....",
		".....xggx.....",
		"....xxggxx....",
		"...gggggggx...",
	],
	"brazier_off": [
		"..gGGGGGGGGg..",
		"..gGgggggggx..",
		"...gggggggx...",
		"....xgggxx....",
		".....xggx.....",
		".....xggx.....",
		"....xxggxx....",
		"...gggggggx...",
	],
	"chest": [
		"..LLLLLLLL..",
		".LllllllllL.",
		"LllllllllllL",
		"yyyyyYYyyyyy",
		"lllllYYlllll",
		"llllllllllll",
		"lLlllllllLll",
		"llllllllllll",
	],
	"flask": [
		"..ll..",
		"..yy..",
		"..yy..",
		".gGGg.",
		"gGYYGg",
		"gYWYYg",
		"gYYYYg",
		".gYYg.",
		"..gg..",
	],
	"shard": [
		"..T..",
		".TTt.",
		"TTttu",
		".ttu.",
		"..u..",
	],
	"food": [
		"....e.",
		"...e..",
		".rrrr.",
		"rRrrrr",
		"rRrrrr",
		"rrrrrr",
		".rrrr.",
	],
	# ---------------------------------------------------------------- item icons
	"icon_bolt": [
		".......YW",
		"......YWY",
		".....YWY.",
		"....YWY..",
		"...YWY...",
		"..YWY....",
		".yYY.....",
		"yyy......",
		"yy.......",
	],
	"icon_aura": [
		"...O..O...",
		"....OO....",
		"O.OOOOOO.O",
		".OOYYYYOO.",
		".OYYWWYYO.",
		"OOYWWWWYOO",
		"OOYWWWWYOO",
		".OYYWWYYO.",
		".OOYYYYOO.",
		"O.OOOOOO.O",
		"....OO....",
		"...O..O...",
	],
	"icon_lightning": [
		"....VVVV",
		"...VUUV.",
		"..VUUV..",
		".VUUUVVV",
		"VVVUUUV.",
		"...VUV..",
		"..VUV...",
		".VV.....",
	],
	"icon_crescent": [
		"...wwww...",
		".wwFFFFw..",
		"wwFF....w.",
		"wFF.......",
		"wFF.......",
		"wFF.......",
		"wwFF....w.",
		".wwFFFFw..",
		"...wwww...",
	],
	"icon_might": [
		"....Y....",
		"...YWY...",
		".rrrYrrr.",
		"rRRrrrrrr",
		"rRrrrrrrr",
		"rrrrrrrrr",
		".rrrrrrr.",
		"..rrrrr..",
		"...rrr...",
		"....r....",
	],
	"icon_heart": [
		".MMM.MMM.",
		"MRRMMMMMM",
		"MRMMMMMMM",
		"MMMMMMMMM",
		".MMMMMMM.",
		"..MMMMM..",
		"...MMM...",
		"....M....",
	],
	"icon_area": [
		"..OOOOO..",
		".O.....O.",
		"O..YYY..O",
		"O.Y...Y.O",
		"O.Y.W.Y.O",
		"O.Y...Y.O",
		"O..YYY..O",
		".O.....O.",
		"..OOOOO..",
	],
	"icon_wick": [
		"...Y...",
		"..YWY..",
		"..YWY..",
		"...k...",
		".wwwww.",
		".wvwww.",
		".wvwww.",
		".wvwww.",
		".wwwww.",
		"vvvvvvv",
	],
	"icon_twin": [
		".Y...Y.",
		"YWY.YWY",
		".k...k.",
		"www.www",
		"wvw.wvw",
		"wvw.wvw",
		"www.www",
		"vvv.vvv",
	],
	"icon_boot": [
		"..llll..",
		"..lLll..",
		"..llll..",
		"..llll..",
		".lllll..",
		"llllllll",
		"lLLLLLLl",
		"xxxxxxxx",
	],
	"icon_magnet": [
		"rr....rr",
		"rr....rr",
		"GG....GG",
		"gG....gG",
		"gG....gG",
		".gG..gG.",
		"..gggg..",
	],
	"icon_mend": [
		"...EE...",
		"...EE...",
		".EEEEEE.",
		".EEEEEE.",
		"...EE...",
		"...EE...",
	],
}

## Night Mother: left half, mirrored when built.
const MOTHER_HALF := [
	"SS...........",
	"sSS..........",
	"ssSSS.....X..",
	"sssSSSS...XX.",
	"ssrsSSSS..XXX",
	"ssRrssSSS.XXr",
	"sssrssSSSsXXR",
	"ssssssSSSsXXX",
	".sssssSSsSXXX",
	"..ssssSSsSXXs",
	"...sssSsSSXXs",
	"..sssSssSSXX.",
	".sssSSsss.XX.",
	"ssSS.......X.",
	"sS...........",
]

## Colour variants: per sprite, a list of letter -> hex remaps (the first is the original).
const VARIANTS := {
	"shade": [{}, {"p": "3f6fe0", "P": "7fa8ff", "q": "23408f"}, {"p": "c0405f", "P": "f07a95", "q": "6a1a33"}],
	"wisp": [{}, {"t": "6fe05a", "T": "c8ffb0", "u": "2f8a28"}, {"t": "e05ac8", "T": "ffb0f0", "u": "8a287a"}],
	"brute": [{}, {"m": "b8642f", "M": "e0904f", "n": "5e2c10"}, {"m": "4f8a3a", "M": "7cc060", "n": "23441a"}],
	"stalker": [{}, {"a": "b8b8c8", "A": "e8e8f5", "z": "5a5a6e"}, {"a": "d0503a", "A": "f08a70", "z": "6e1e10"}],
	"snuffer": [{}, {"g": "6e5a4a", "G": "9a8370", "x": "33281f"}, {"g": "3e4a6e", "G": "6a78a0", "x": "1a2033"}],
	# houses: roof colour x (lit, dark windows); index = roof * 2 + (1 if dark)
	"house": [
		{}, {"Y": "2a2236", "W": "3a3046"},
		{"S": "4f8a3a", "s": "2f5a22"}, {"S": "4f8a3a", "s": "2f5a22", "Y": "2a2236", "W": "3a3046"},
		{"S": "b8862f", "s": "7a5418"}, {"S": "b8862f", "s": "7a5418", "Y": "2a2236", "W": "3a3046"},
		{"S": "5a5ab0", "s": "34346e"}, {"S": "5a5ab0", "s": "34346e", "Y": "2a2236", "W": "3a3046"},
		{"S": "2f8a8a", "s": "1a5454"}, {"S": "2f8a8a", "s": "1a5454", "Y": "2a2236", "W": "3a3046"},
	],
	# brazier flames, in Braziers.FIRES order: ember, verdant, frost, blaze, moon
	"brazier": [{}, {"Y": "5fe08a", "W": "d8ffe4"}, {"Y": "6fb8ff", "W": "dff0ff"},
		{"Y": "ff5a4a", "W": "ffd2c8"}, {"Y": "b98cff", "W": "efe2ff"}],
}

static var _cache := {}


static func variant_count(name: String) -> int:
	return VARIANTS[name].size() if VARIANTS.has(name) else 1


static func has(name: String) -> bool:
	return SPRITES.has(name) or name == "mother"


## Cached texture of a sprite (1 px outline included).
static func tex(name: String, variant := 0, mode := NORMAL) -> ImageTexture:
	var key := "%s/%d/%d" % [name, variant, mode]
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(image(name, variant, mode))
	return _cache[key]


static func rows(name: String) -> Array:
	if name == "mother":
		var out := []
		for r in MOTHER_HALF:
			out.append(r + r.reverse())
		return out
	return SPRITES[name]


static func image(name: String, variant := 0, mode := NORMAL) -> Image:
	var grid := rows(name)
	var remap: Dictionary = VARIANTS[name][variant] if VARIANTS.has(name) else {}
	var w := 0
	for r in grid:
		w = maxi(w, r.length())
	var h := grid.size()
	var img := Image.create(w + 2, h + 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var solid := Image.create(w + 2, h + 2, false, Image.FORMAT_L8)
	solid.fill(Color.BLACK)
	for y in h:
		var r: String = grid[y]
		for x in r.length():
			var ch := r[x]
			if ch == ".":
				continue
			solid.set_pixel(x + 1, y + 1, Color.WHITE)
			var c := Color(remap.get(ch, PAL[ch]))
			match mode:
				FLASH:
					c = Color(1, 1, 1, 1) if ch != "k" else Color(0.75, 0.75, 0.8, 1)
				GLOW:
					if not EMISSIVE.contains(ch):
						continue
			img.set_pixel(x + 1, y + 1, c)
	if mode == GLOW:
		return img
	var outline := Color(PAL["k"]) if mode == NORMAL else Color(1, 1, 1, 1)
	for y in img.get_height():
		for x in img.get_width():
			if solid.get_pixel(x, y).r > 0.5:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() \
						and solid.get_pixelv(q).r > 0.5:
					img.set_pixel(x, y, outline)
					break
	return img


## Draw a sprite centred at `at`, `scale` screen px per sprite px. flip mirrors it horizontally.
static func draw(c: CanvasItem, name: String, at: Vector2, scale: float, variant := 0, mode := NORMAL,
		flip := false, modulate := Color.WHITE) -> void:
	var t := tex(name, variant, mode)
	var size := Vector2(t.get_width(), t.get_height()) * scale
	var r := Rect2(at - size * 0.5, size)
	if flip:
		# a negative width mirrors the texture but Godot still treats position as the left edge
		r.size.x = -size.x
	c.draw_texture_rect(t, r, false, modulate)
