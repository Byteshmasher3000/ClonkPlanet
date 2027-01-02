extends RefCounted

const P = preload("res://buildings/build_manager.gd").BuildingType
const INK := "#12212e"
const GOLD := "#ffbf50"
const RED := "#ed6343"
const BLUE := "#65c8de"
const STEEL := "#9eb5c6"
const PALE := "#fff1bd"
const OAK := "#b87545"
const GREEN := "#75c69d"
static var cache := {}

static func path(d: String, color: String, stroke := 1.6) -> String:
	return '<path d="%s" fill="%s" stroke-width="%s"/>' % [d,color,stroke]

static func dot(x: int,y: int,r: int,color: String) -> String:
	return '<circle cx="%d" cy="%d" r="%d" fill="%s"/>' % [x,y,r,color]

static func gear(x: int,y: int,r: int) -> String:
	var s := ""
	for i in 12:
		s += '<path transform="rotate(%d %d %d)" fill="%s" d="M%d %dh5l-1 -5 -5 5Z" stroke-width="1"/>' % [i*30,x,y,PALE,x-2,y-r+1]
	return s+dot(x,y,r,STEEL)+dot(x,y,3,GOLD)

static func house(roof: String) -> String:
	return path("M7 21H41V42H7Z",OAK)+path("M10 22H38V39H10Z",PALE)+path("M2 23L24 5 46 23H39L24 13 9 23Z",roof)+path("M11 38H37M16 20V40M32 20V40","none")

static func wheel(x: int,y: int) -> String:
	return dot(x,y,6,INK)+dot(x,y,4,STEEL)+dot(x,y,2,GOLD)

static func belt() -> String:
	return path("M9 26H39A7 7 0 0 1 39 40H9A7 7 0 0 1 9 26Z",STEEL)+wheel(10,33)+wheel(24,33)+wheel(38,33)

static func crate(x: int,y: int) -> String:
	return '<g transform="translate(%d %d)">' % [x,y]+path("M0 0H15V15H0Z",GOLD)+path("M2 2L13 13M13 2L2 13","none")+"</g>"

static func flame() -> String:
	return path("M24 37Q8 33 17 20L20 24 24 10Q38 26 31 34Z",RED)+path("M24 37Q16 34 24 24Q33 34 24 37",GOLD,0)

static func rotor() -> String:
	var s := ""
	for i in 4:
		s += '<g transform="rotate(%d 24 20)">' % (i*90)+path("M24 20L15 5 21 3 26 16Z",PALE)+"</g>"
	return s+dot(24,20,4,GOLD)

static func art(id: int) -> String:
	if id == P.SCHUETTGUTLAGER:
		return house(STEEL)+path("M5 40L16 23L24 32L32 20L43 40Z",GOLD)
	if id >= P.RATHAUS:
		var tint = [GOLD,BLUE,RED,OAK,STEEL,RED,BLUE,GREEN,BLUE,STEEL,GOLD,GREEN][id-P.RATHAUS]
		var symbol = ["M10 24H38M14 25V39M24 25V39M34 25V39","M12 25L24 29L36 25V37L24 41L12 37Z","M24 21V40M15 30H33","M15 21V39M20 21V29H11V21M32 21V39","M14 25H20M28 25H34M14 33H20M28 33H34","M23 39Q9 33 23 19Q38 33 23 39Z","M15 24H33V33L24 40L15 33Z","M9 27L24 20L39 27L24 34Z","M24 20Q7 39 24 39Q41 39 24 20Z","M10 26H24V36H38","M11 28H37M16 28V39H32V28","M24 39V29M14 30L24 20L34 30Z"][id-P.RATHAUS]
		return house(tint)+'<path d="%s" fill="none" stroke="%s" stroke-width="3"/>' % [symbol,INK]
	match id:
		P.LAGERHAUS: return house(RED)+crate(7,28)+crate(25,27)+crate(16,12)
		P.WERKSTATT: return house(BLUE)+path("M11 37L30 14 35 18 16 41Z",OAK)+path("M20 14L26 7 41 20 35 27Z",STEEL)
		P.STALL: return house(RED)+dot(24,30,9,INK)+dot(21,29,5,PALE)+dot(28,32,4,PALE)
		P.HUEHNERSTALL: return house(GOLD)+dot(24,30,9,INK)+dot(24,31,5,PALE)
		P.FISCHEREI: return house(BLUE)+dot(24,30,9,INK)+path("M16 30L23 25L32 30L23 35Z",BLUE)
		P.IMKEREI: return house(OAK)+dot(24,30,9,INK)+path("M18 28L24 24L30 28V33L24 36L18 33Z",GOLD)
		P.GERBEREI: return house(STEEL)+dot(24,30,9,INK)+path("M18 24H30L27 30L30 36H18L21 30Z",OAK)
		P.WEBEREI: return house(PALE)+dot(24,30,9,INK)+path("M18 25H30V35H18Z",BLUE)
		P.GEWAECHSHAUS: return house(GREEN)+dot(24,30,9,INK)+path("M18 24Q32 24 24 36Z",GREEN)
		P.KUECHE: return path("M4 22H44L38 42H10Z",OAK)+path("M1 18H47V24H1ZM19 12H29V18H19Z",STEEL)+path("M21 25H27V30H32V35H27V40H21V35H16V30H21Z",PALE)+dot(13,10,5,GREEN)+dot(33,7,4,GREEN)
		P.LABOR: return path("M16 4H32V9H29V20L44 40V44H4V40L19 20V9H16Z",PALE)+path("M15 30H33L40 41H8Z",GREEN)+dot(21,26,2,BLUE)+dot(26,35,3,PALE)
		P.ELEKTRONIK: return path("M4 5H44V43H4Z",GREEN)+path("M13 13H35V35H13Z",INK)+path("M18 18H30V30H18Z",GOLD)+dot(9,10,2,PALE)+dot(39,38,2,PALE)
		P.TIEFBOHRER: return path("M4 43L17 4H31L44 43H36L26 10H22L12 43Z",STEEL)+path("M20 14H28V34L24 45L20 34Z",GOLD)+gear(24,16,8)
		P.RAFFINERIE: return path("M6 42V7H16V42M23 42V16H33V42M38 42V5H43V42Z",STEEL)+path("M4 13H18V17H4ZM4 24H18V28H4ZM21 22H35V26H21ZM2 38H46V44H2Z",GOLD)+path("M28 25Q15 41 28 41Q41 41 28 25Z",INK)
		P.GENERATOR: return path("M4 12H41V39H4ZM1 39H46V44H1Z",STEEL)+gear(16,25,9)+path("M32 5L22 25H30L26 40L42 18H34L40 5Z",GOLD)
		P.OFEN: return path("M15 5H33L34 16 42 27V43H6V27L14 16Z",OAK)+path("M12 4H36V10H12ZM7 20H41V25H7ZM4 37H44V43H4Z",STEEL)+dot(24,29,11,INK)+flame()
		P.SAEGEWERK: return gear(27,20,13)+path("M5 28H40V40H5Z",OAK)+dot(8,34,7,GOLD)+dot(8,34,3,OAK)+path("M17 32H37M22 36H40","none")
		P.SCHMIEDE: return path("M2 23H45L39 31H30L29 37 37 39V43H12V39L19 37V31H12Z",STEEL)+path("M12 20L33 5 36 9 16 24Z",OAK)+path("M19 6L27 2 38 16 30 21Z",GOLD)+path("M3 11L11 15M10 5L14 12","none").replace('fill="none"','stroke="#ffac46" fill="none"')
		P.MUSEUM: return path("M3 17L24 4 45 17ZM5 38H43V43H5ZM9 18H15V38H9ZM33 18H39V38H33Z",PALE)+path("M16 26L21 20H28L32 26 24 36Z",BLUE)+dot(24,12,3,GOLD)
		P.HANDEL: return house(GREEN)+path("M4 13H44V25H4Z",RED)+path("M10 13H16V25H10ZM22 13H28V25H22ZM34 13H40V25H34Z",PALE)+dot(24,34,9,GOLD)+dot(24,34,4,PALE)
		P.WINDRAD: return path("M13 44L18 17H30L35 44Z",OAK)+path("M11 30H37V33H11Z",GOLD)+rotor()+path("M25 32L19 39H24L22 45L30 37H25Z",GOLD,1)
		P.WASSERKRAFT: return dot(23,21,17,OAK)+path("M23 5V38M6 21H40M11 9L35 33M11 33L35 9","none",3)+dot(23,21,5,GOLD)+path("M2 33Q9 28 17 33T32 33T46 33V42H2Z",BLUE)
		P.KOHLEKRAFTWERK: return path("M6 36L9 5H17L20 36M25 35L27 10H35L38 35Z",RED)+path("M3 26L17 19V26L31 19V26L44 20V43H3Z",STEEL)+path("M26 18L15 34H23L21 44 34 28H26L31 18Z",GOLD)
		P.STROMMAST: return path("M20 43V7H28V43ZM3 14H45V20H3ZM7 26H41V31H7Z",OAK)+dot(8,10,4,BLUE)+dot(40,10,4,BLUE)+path("M24 19L16 32H23L21 41 33 27H26L29 19Z",GOLD)
		P.WASSERTANK,P.LAVATANK,P.OELTANK:
			var c := [BLUE,RED,"#75678c"][id-P.WASSERTANK] as String
			return path("M10 10Q24 1 38 10V39Q24 47 10 39Z",c)+path("M7 9H41V14H7ZM7 35H41V40H7Z",STEEL)+path("M24 16Q10 32 24 33Q38 32 24 16Z",GOLD if id==P.LAVATANK else PALE)
		P.VERTEILER: return path("M3 15H45V29H31V44H17V29H3ZM2 12H8V32H2ZM40 12H46V32H40Z",STEEL)+dot(24,21,10,RED)+dot(24,21,4,GOLD)
		P.WOHNHAUS: return house(RED)+path("M18 42V25H30V42Z",OAK)+dot(26,34,2,GOLD)
		P.HOF: return house(GREEN)+path("M13 42V23H35V42Z",RED)+path("M15 24L33 41M33 24L15 41","none",2)
		P.FELD:
			var stalks := path("M2 38L42 33 46 42 6 46Z",OAK)
			for i in 3:
				stalks += '<g transform="translate(%d %d)">' % [i*13+2,4 if i!=1 else 0]+path("M9 39V28Q0 25 2 18L8 21Q1 17 3 10L8 14 10 4 14 14 18 10Q20 17 13 21L19 18Q19 27 11 28V39Z",GOLD,1)+"</g>"
			return stalks
		P.MUEHLE: return path("M8 43L16 14H32L40 43Z",PALE)+path("M11 16L24 3 37 16ZM20 44V32H28V44Z",RED)+rotor()
		P.BACKSTUBE: return house(RED)+path("M6 36Q2 19 24 19T42 36Q22 45 6 36Z",GOLD)+path("M14 21L18 29M22 19L26 27M30 20L34 28","none",2)
		P.WACHTURM: return path("M9 43L14 20H8V5H16V11H21V5H27V11H32V5H40V20H34L39 43Z",STEEL)+path("M21 43V30H27V43ZM10 18H38V22H10Z",INK)+dot(24,17,3,GOLD)
		P.MAUER: return path("M4 9H44V41H4Z",STEEL)+path("M4 19H44M4 30H44M17 9V19M33 9V19M11 19V30M27 19V30M17 30V41M33 30V41","none",2)
		P.FALLE: return path("M4 39L10 9 16 39 24 5 32 39 38 9 44 39Z",STEEL)+path("M2 35H46V43H2Z",OAK)
		P.BAND: return belt()+crate(5,10)+crate(26,10)
		P.SORTIERER: return belt()+path("M5 5H43L30 20V26H18V20Z",GOLD)+dot(17,12,4,RED)+dot(31,12,4,BLUE)
		P.LADESTATION: return belt()+path("M5 26V4H42V10H12V26Z",GOLD)+crate(22,10)
		P.AUFZUG: return path("M5 44V7H43V44H37V13H11V44Z",OAK)+gear(24,11,6)+path("M24 17V24M14 25H34V42H14Z",STEEL)+path("M19 25V41M24 25V41M29 25V41","none")
		P.WINDE: return path("M5 41V6H42V12H12V41Z",OAK)+wheel(34,11)+path("M34 14V30C49 35 31 47 28 35","none",3).replace('fill="none"','stroke="#cce4ee" fill="none"')
		P.STOLLEN: return path("M5 44L9 9H39L43 44H35L32 15H16L13 44ZM4 5H44V13H4Z",OAK)+path("M24 12V21M18 21H30V35H18Z",GOLD)+dot(24,28,4,PALE)
		P.SCHIENE: return path("M10 9H38V15H10ZM6 21H42V28H6ZM2 35H46V42H2Z",OAK)+path("M6 45L15 4H19L12 45ZM42 45L33 4H29L36 45Z",STEEL)
		P.BOOT: return path("M3 30H45L37 41H12ZM23 30V4L5 26H23M27 8L42 26H27Z",PALE)+path("M3 31H45L41 37H7Z",RED)
		P.MOTORLORE: return path("M3 13H45L39 34H9Z",STEEL)+wheel(13,38)+wheel(35,38)+path("M25 5L14 23H23L20 32 34 16H26L30 5Z",GOLD)
		P.BAGGER,P.RADLADER,P.BOHRER:
			var base := path("M3 32V14H19L25 22H31V33Z",GOLD)+path("M7 17H16L20 23H7Z",BLUE)+wheel(10,36)+wheel(26,36)
			if id == P.BAGGER: return base+path("M17 24L29 3 43 12V27H37V16L31 12 23 27ZM34 26H46V35H30Z",GOLD)
			if id == P.RADLADER: return base+path("M25 25L35 30 44 18V39H34L25 30Z",OAK)
			return base+path("M28 11L46 24 28 36ZM33 15V33M38 19V30",STEEL)
		P.DAMPFLOK: return path("M3 32V10H20V18H31V6H40V18H43V34H3Z",GREEN)+path("M6 13H16V22H6ZM29 5H42V11H29Z",GOLD)+wheel(10,36)+wheel(24,36)+wheel(38,36)
		P.LUFTSCHIFF: return path("M5 20L1 8 15 13Q41 3 46 20Q42 35 15 27L2 32ZM14 27L18 39H32L35 27Z",GOLD)+path("M6 20Q29 13 46 20Q28 27 6 20Z",RED)
		P.BALLON: return path("M18 34C-17 -5 65 -5 30 34ZM17 36H31V43H17Z",RED)+path("M22 34Q8 5 24 4Q40 5 26 34Z",PALE)
		P.UBOOT: return path("M19 18V6H31V12H26V18Q46 17 46 30Q44 42 11 37L3 42V16L11 21Z",GOLD)+dot(19,28,5,BLUE)+dot(33,28,5,BLUE)
		P.DYNAMIT,P.FERNLADUNG:
			var charge := path("M5 15H33V42H5ZM14 15V42M24 15V42",RED)+path("M4 22H34V28H4Z",PALE)+path("M19 15Q16 1 33 9","none",2).replace('fill="none"','stroke="#ffcd60" fill="none"')
			return charge+(dot(35,9,5,GOLD) if id==P.DYNAMIT else path("M28 22H45V44H28ZM36 22V6",STEEL)+dot(36,31,5,RED))
		P.SPRINKLER: return path("M19 40V24H29V40ZM11 39H37V44H11ZM14 22H34V28H14Z",STEEL)+path("M23 21Q8 -4 3 21Q9 5 23 21M25 21Q41 -4 45 21Q39 5 25 21",BLUE,0)+dot(8,26,3,BLUE)+dot(40,26,3,BLUE)
	return ""

static func texture(id: int) -> Texture2D:
	if not cache.has(id):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" stroke="#12212e" stroke-width="1.6" stroke-linejoin="round">'+art(id)+'</svg>'
		var image := Image.new()
		if image.load_svg_from_string(svg) != OK:
			push_error("Ungültiges Bauplanbild %d" % id)
			return null
		cache[id] = ImageTexture.create_from_image(image)
	return cache[id]
