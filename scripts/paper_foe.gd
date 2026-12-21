extends Node2D

# Each drawing is centred at its own pivot. Textures are shared by all
# instances, including the paper texture padding.
static var sheets := {}
const INK := "201528"
const BONE := "eadbc1"
const GOLD := "d9ae65"
const COATS := {
	"runner":"bf2651", "skeleton":"368783", "bomber":"ac4129",
	"brute":"ad5333", "bulwark":"3f689c", "mortar":"82538e",
	"shaman":"357762", "elite":"922150", "colossus":"3b696c",
	"engine":"a55133", "keeper":"53479c", "architect":"972e49"
}
var kind: String
var boss := false
var goo := false
var parts := {}
var phase := 0.0
var pace := 0.0
var time := 0.0
var facing := 1.0
var recoil := 0.0
var anticipation := 0.0
var rush_amount := 0.0
var stride_rate := 0.0

static func path(d: String, color: String, width := 1.6) -> String:
	var seam := Color(color).darkened(0.25).to_html(false)
	return '<path fill="#%s" stroke="#%s" stroke-width="%s" d="%s"/>' % [color,seam,width*0.40,d]

static func dot(x: float,y: float,r: float,c: String) -> String:
	return '<circle cx="%s" cy="%s" r="%s" fill="#%s"/>' % [x,y,r,c]

static func drawing(id: String) -> Dictionary:
	if id in ["gear","executioner","warden","enemy_elite"]:
		var base: Dictionary = drawing({"gear":"mortar","executioner":"brute","warden":"keeper","enemy_elite":"bulwark"}[id])
		match id:
			"gear":
				base.hat+=dot(-13,-19,7,GOLD)+dot(-13,-19,4,INK)+dot(-13,-19,2,"82ebe1")
				base.hat+=path("M-12 -17 L-13 -23 L-7 -22 L-5 -28 H2 L4 -23 L10 -25 L13 -18Z",GOLD)+dot(0,-20,5,INK)+dot(0,-20,3,"66eaff")
				base.body+=path("M-10 2 L-5 0 L-2 7 L-10 9Z M10 2 L5 0 L2 7 L10 9Z","9e7654")+dot(0,5,3.8,"72bdc9")
				base.back+=path("M-13 8 L-23 6 L-22 0 L-29 -2 L-27 -9 L-21 -10 L-22 -16 L-14 -18 L-11 -12 L-5 -9Z","de8746")
			"executioner":
				base.gear=path("M-2 12 V-24 H2 V12Z","bc7b52")+path("M-3 -21 Q9 -17 13 -25 Q19 -14 12 -5 Q6 -13 -3 -12Z","cfb9ed")+path("M12 -19 Q15 -15 12 -10 L10 -13Z","ffffff",0)
				base.body+=path("M-7 0 L0 4 L7 0 L4 8 L0 11 L-4 8Z","9a455d")+path("M-2 3 L2 3 V9 H-2Z",GOLD,0)
				base.hat+=path("M-16 -12 L0 -27 L15 -12 L2 -15 L-2 -10 L-6 -15Z","95204b")
			"warden":
				base.hat=path("M-18 -9 L-22 -31 L-9 -20 L0 -30 L9 -20 L22 -31 L18 -9 L0 -14Z","802542")+path("M-14 -16 L0 -22 L14 -16 L0 -11Z",GOLD)+dot(0,-17,3,"ff4d47")
				base.body+=path("M-8 0 L-13 4 L-8 10 L0 6 L8 10 L13 4 L8 0Z","7b73a4")+dot(0,5,2,"be9bdb")
				base.gear=path("M-2 15 V-24 H2 V15Z",GOLD)+path("M-8 -16 L-5 -24 L1 -30 L8 -23 L9 -16 L0 -9Z","872459")+dot(1,-20,4,"fff5a2")
			"enemy_elite":
				base.body+=path("M-9 0 L0 5 L9 0 L6 8 L0 11 L-6 8Z","d4a25a")+path("M-2 3 L0 0 L2 3 L0 7Z","9e4251")
				base.hat+=path("M-16 -23 L-6 -17 L0 -27 L7 -18 L15 -23 L12 -12 H-12Z",GOLD)
				base.gear+=path("M-6 0 L0 -8 L6 0 L0 7Z","ff453a")
		return base
	var coat: String = COATS.get(id,"8053af")
	var eyes := "e86453"
	var trim := GOLD
	var hood := "M-17 1 Q-21 -10 -15 -19 Q-4 -28 10 -21 Q20 -16 18 0 L12 7 H-12Z"
	var mask := path("M-12 -8 Q0 -15 12 -8 L13 1 Q4 9 -10 3Z",INK)
	var hat := ""
	var gear := ""
	var back := path("M-10 -2 Q0 2 10 -2 L16 20 L5 17 L0 22 L-7 17 L-18 20Z",coat)+path("M-8 3 L-15 17 L-7 14Z","531c3b",0)
	var foot := path("M-4 -11 L4 -11 L5 -3 Q10 -3 10 3 L8 5 H-5Z","4c2b3c")+path("M-5 2 H9 L8 5 H-5Z","2d2130",0)+path("M-3 -5 H4 V-3 H-3Z",GOLD,0)
	var fist := path("M-5 -3 Q-4 -7 2 -6 Q7 -4 5 3 Q3 7 -3 5 L-6 2Z","704057")+path("M-3 -3 Q0 -5 3 -3 L2 -1 L-3 0Z","a66a69",0)+path("M-4 3 Q0 5 4 3 L3 4 L-3 5Z",GOLD,0)
	var crest := path("M-3 4 L0 1 L3 4 L0 8Z",GOLD,0)
	var shoulder_extra := ""
	match id:
		"slime","slimelet":
			var jelly := "M-20 1 Q-22 -4 -17 -7 Q-13 -23 2 -21 Q17 -20 18 -6 Q25 2 17 5 Q11 9 5 6 Q-2 10 -8 6 Q-18 10 -20 1Z"
			var blob := path(jelly,"714497" if id=="slime" else "37618e",2.0)
			blob += path("M-17 0 Q-14 -20 2 -19 Q14 -17 15 -7 Q11 2 -2 1 Q-8 4 -17 0Z","bf80e4" if id=="slime" else "61c4d6",0)
			blob += path("M-15 -8 Q-13 -17 -4 -16 Q-11 -13 -10 -7Z","e2bfdc" if id=="slime" else "b2e2dc",0)+path("M-18 1 Q-2 5 16 0 L14 5 Q6 8 0 5 Q-8 9 -18 1Z","65507b" if id=="slime" else "396782",0)
			blob += path("M-5 -4 L6 -2 L9 -4 Q4 6 -5 -4Z",INK,1)+path("M0 -3 L3 -3 L2 0Z",BONE,0)
			blob += path("M-12 -17 Q-9 -25 -3 -20 L1 -16 L4 -22 L12 -19 L8 -14 L0 -12Z","92529f" if id=="slime" else "47859b")
			blob += dot(-9,-14,2,"fff2de")+dot(-14,-10,1.3,"fff2de")+dot(12,-11,1.25,BONE)
			return {"head":blob,"eyes":dot(-4,-7,2.4,INK)+dot(8,-7,2.4,INK)+dot(-3,-8,.9,BONE)+dot(9,-8,.9,BONE)}
		"runner":
			hood="M-16 2 Q-22 -8 -17 -12 L-23 -25 Q-12 -23 -6 -18 Q0 -22 8 -19 L18 -25 L17 -11 Q23 -5 16 3 L4 8Z"
			hat=path("M-18 -19 L-10 -15 L-13 -12Z M11 -15 L15 -20 L14 -13Z","ff8879",0)
			mask+=path("M-4 0 L9 0 L7 5 L5 1 L1 5Z",BONE,1)
			gear=path("M-5 -1 L0 -13 L3 -15 L2 -3 L9 -13 L11 -11 L7 2Z",BONE,1.2)+path("M-4 -1 L7 2 L4 5 L-5 3Z","87515e")
			crest=path("M-5 3 L1 0 L0 4 L5 4 L-1 10 L0 6Z",GOLD,0)
			back=path("M-6 1 Q-17 5 -28 -1 L-22 6 L-31 10 Q-14 14 0 6Z","e33243")
		"skeleton":
			eyes="86d4bc"
			hood="M-16 -5 Q-20 -15 -9 -21 Q1 -25 12 -19 Q19 -14 17 -4 L12 1 L11 7 Q2 10 -6 7 L-7 1Z"
			coat=BONE
			mask=dot(-4,-7,5,INK)+dot(9,-7,4.6,INK)+path("M1 0 L3 -4 L5 0Z M0 6 V3 M5 6 V3",INK,1)
			hat=path("M-16 -12 Q-20 -23 -5 -24 Q10 -27 17 -16 L15 -12 Q5 -20 -16 -12Z","2fa29a")+path("M-10 -18 L-6 -23 L-5 -18 L-1 -16 L-7 -16Z",GOLD,0)
			gear=path("M-4 -17 Q18 0 -4 17 L-2 12 Q10 0 -2 -12Z","b57b4a")+path("M-4 -14 Q11 0 -4 14 L-2 10 Q7 0 -2 -10Z",GOLD,0)+path("M-4 -15 V15 M-9 0 H10 L6 -3 L12 0 L6 3",BONE,1.1)
			crest=path("M-6 2 Q0 0 6 2 L4 5 L-4 5Z M-5 6 Q0 4 5 6 L3 8 H-3Z",BONE,0)
		"bomber":
			hood="M-15 1 Q-24 -20 0 -21 Q21 -19 16 0 L10 5 H-10Z"
			coat="463047"
			hat=path("M-6 -19 L-6 -24 H5 V-19Z",GOLD)+path("M0 -24 Q3 -31 10 -27 L9 -25 Q4 -28 2 -23Z","e0a466",1)
			gear=dot(0,0,9,"352c3f")+path("M-7 -2 Q-7 -7 0 -7 Q-2 -2 -5 1Z","817087",0)+path("M-7 3 Q0 7 7 3 L5 6 Q0 9 -5 6Z","47334a",0)+path("M-3 -7 L-2 -11 L3 -10 L4 -7Z",GOLD)+dot(-2,-3,1.5,BONE)
			crest=path("M-4 6 L0 -1 L4 6Z",GOLD)+dot(0,4,.9,INK)
		"shaman":
			eyes="a7d991"
			hood="M-17 3 L-13 -15 L1 -26 L15 -13 L19 5 L6 2 L1 7Z"
			hat=path("M-12 -13 L-21 -19 L-20 -27 L-17 -21 L-12 -20 L-13 -26 L-8 -17Z M11 -13 L19 -23 L19 -17 L24 -21 L21 -15 L14 -10Z",BONE)
			gear=path("M-2 12 L-1 -12 H2 L2 12Z","ad7951")+path("M-6 -15 L0 -24 L7 -15 L0 -8Z","79cdb5")+path("M0 -24 L7 -15 L0 -8Z","448a99",0)+path("M-3 -16 L0 -21 L1 -16Z",BONE,0)
			crest=path("M-5 3 L0 -1 L5 3 L0 9Z","9ecba2",0)+dot(0,4,1.4,INK)
		"brute","colossus":
			hood="M-19 0 L-17 -15 L-9 -21 H9 L18 -14 L19 -1 L7 7 H-9Z"
			hat=path("M-15 -10 Q-25 -14 -21 -24 L-17 -18 L-10 -16Z M14 -10 L11 -17 L20 -23 Q22 -15 14 -10Z",BONE)
			mask+=path("M-11 0 L-7 -4 L-6 2 L6 3 L12 -5 L13 3 L4 7 H-7Z","dfa258")
			gear=path("M-2 12 L-3 -14 L2 -15 L3 12Z","a86043")+path("M-12 -17 L-8 -24 L9 -21 L12 -12 L-9 -10Z","85768a")+path("M-12 -17 L-9 -10 L-6 -13 L-9 -20Z","51465e",0)+path("M-7 -20 L8 -18 L7 -15 L-7 -17Z",GOLD,0)+dot(6,-14,1.8,"c5b7c5")
			crest=path("M-7 1 L0 3 L7 1 L5 6 L0 9 L-5 6Z",GOLD,0)
			shoulder_extra=path("M-14 1 Q-20 1 -21 7 L-16 11 L-8 7 L-6 2Z","bd7044")+path("M10 1 Q16 -1 19 5 L16 10 L9 8Z","bd7044")
			if id=="colossus":
				hat+=path("M-10 -16 L-6 -28 L0 -22 L6 -28 L10 -16 L1 -11Z",GOLD)
		"bulwark","elite","keeper":
			eyes="83cfe3" if id!="elite" else "dd5571"
			hat=path("M-16 -11 Q-6 -17 0 -13 L7 -22 L13 -13 L17 -11 L4 -8 L1 -1 L-3 -9Z",GOLD)
			hat+=path("M-12 -15 Q-16 -28 3 -25 L-2 -29 Q16 -28 8 -18 L0 -21Z","ee304d" if id!="keeper" else "aaabff")
			mask+=path("M-12 -2 L2 0 L14 -3 L10 4 L1 8 L-8 4Z","716589")
			gear=path("M-11 -10 L1 -14 L11 -10 L10 4 L0 14 L-10 5Z",GOLD)+path("M-8 -7 L0 -10 L8 -7 L7 3 L0 10 L-7 3Z",coat)+path("M0 -7 L4 0 L0 6 L-4 0Z",BONE,0)
			if id!="bulwark":
				gear=path("M-3 -4 L-3 -20 L1 -29 L5 -20 L3 -4Z","d7d4e5")+path("M1 -29 L5 -20 L3 -4 H0Z","82849e",0)+path("M-8 -8 L0 -5 L8 -8 L6 -2 L1 0 L-6 -2Z",GOLD)+path("M-1 0 H2 V7 H-1Z","5a3448")
				hat+=path("M-20 -22 L-10 -18 L-11 -24 L0 -17 L11 -25 L10 -19 L19 -24 L13 -13 L0 -10 L-13 -13Z",GOLD)
		"mortar","engine":
			hat=path("M-17 -10 L-17 -16 L-10 -17 L-9 -23 H6 L7 -18 L16 -15 L18 -10Z","d78542")
			mask=dot(-5,-6,6,INK)+dot(9,-6,6,INK)+dot(-5,-6,4,GOLD)+dot(9,-6,4,GOLD)
			gear=path("M-6 4 L-7 -7 L8 -17 L15 -7 L3 5Z","594558")+path("M4 -16 L10 -20 L19 -8 L13 -4Z",GOLD)+path("M-5 -3 L3 -10 L6 -6 L-1 0Z","907b93",0)+path("M10 -17 L16 -8 L13 -6 L7 -15Z","644b44",0)
			crest=dot(0,4,4,GOLD)+dot(0,4,2,INK)
			back=path("M-17 17 L-22 -11 H-13 L-11 1 L8 0 V19Z","996146")
			if id=="engine":
				back+=path("M-23 -12 L-25 -26 H-13 V-12Z M10 -14 V-25 H21 L19 -11Z","ba7542")
				hat+=dot(0,-17,6,INK)+dot(0,-17,4,"ff5522")
		"architect":
			eyes="76d9d4"
			hood="M-16 0 L-13 -23 L-5 -17 L2 -31 L10 -17 L17 -22 L16 1 L2 8Z"
			hat=path("M-11 -17 L1 -13 L12 -18 L1 -8Z M-2 -19 L2 -26 L5 -19 L2 -15Z",GOLD)
			gear=path("M-7 -4 L1 -18 L9 -4 L1 8Z","82d5d1")+path("M1 -18 L9 -4 L1 8Z","49899e",0)+path("M1 -13 L5 -4 L1 2 L-3 -4Z","413d6d")
			crest=path("M-5 4 L0 -1 L5 4 L0 9Z","8ed9ce")+dot(0,4,1.6,BONE)
	# Layered cutouts. Keep the lower face free for moving eyes and the weapon hand.
	match id:
		"runner":
			hat += path("M-20 -23 Q-5 -14 5 -19 L15 -23 L11 -16 L4 -13 L-2 -10 L-9 -15Z","78223a")
			hat += path("M-12 -17 L-3 -14 L-6 -12Z M6 -15 L13 -18 L9 -14Z","ffb468",0)
			back += path("M-4 3 Q-19 2 -32 -8 L-28 -1 L-34 2 Q-19 9 -5 7Z","d34a42")
		"skeleton":
			hat = path("M-18 -9 Q-21 -23 -6 -26 Q8 -29 18 -15 L12 -11 Q1 -19 -18 -9Z","24505b")
			hat += path("M-18 -14 Q-4 -21 15 -14 L16 -11 Q0 -16 -18 -10Z","46a293")
			hat += path("M-13 -13 Q-15 -28 -25 -29 Q-14 -31 -9 -24 L-12 -24 L-8 -21Z","c86452")
			hat += dot(-11,-15,2.4,GOLD)
			gear += path("M-4 -14 L-4 14 L-3 14 L-3 -14Z","f6e5bb",0)
		"bomber":
			hat += path("M-18 -8 L-19 -15 L-11 -17 L-8 -21 L8 -21 L12 -16 L18 -15 L18 -10 Q-1 -16 -18 -8Z","a44b32")
			hat += path("M-8 -16 L-6 -20 H-2 L-5 -16Z M0 -16 L2 -20 H6 L3 -16Z","ffd390",0)
			gear += path("M1 -10 Q8 -16 8 -20 L11 -14 L9 -10 L5 -8Z","ff733a")+dot(8,-13,2,"ffeb98")
		"shaman":
			hat += path("M-13 -16 L-6 -19 L0 -27 L7 -19 L14 -16 L8 -12 L0 -9 L-7 -13Z","27474b")
			hat += path("M0 -24 L5 -17 L0 -12 L-5 -17Z",GOLD)+dot(0,-17,2.3,"96ffcc")
			mask += path("M-2 -5 L3 -8 L6 -5 L1 7Z","e8d1a2")
		"brute":
			hat += path("M-18 -11 L-15 -21 L-6 -24 L7 -24 L16 -20 L18 -11 L1 -15Z","643e4a")
			hat += path("M-15 -14 L-14 -18 L0 -20 L14 -18 L16 -14 L1 -16Z","cb8654")
			for x in [-11,0,11]:
				hat += dot(x,-16,1.35,"ffe4aa")
		"bulwark","elite":
			hat += path("M-18 -9 L-16 -19 L-9 -15 L0 -20 L10 -15 L17 -20 L18 -10 L9 -13 L1 -9 L-9 -13Z","493855")
			hat += path("M-6 -15 L0 -21 L6 -15 L1 -9Z",GOLD)+dot(0,-15,2,coat)
			mask += path("M-5 0 L-4 4 L-2 5 L-2 1Z M0 1 V6 H2 V1Z M4 1 V5 L6 4 L7 0Z",INK,0)
		"mortar":
			hat += path("M-18 -12 L-19 -20 L-12 -23 L-5 -19 L5 -19 L11 -24 L18 -20 L17 -12Z","673747")
			hat += path("M-16 -15 L-11 -20 L-6 -15Z M8 -15 L12 -20 L16 -15Z","e49151")
			gear += dot(12,-12,4,INK)+dot(13,-13,1.75,"ff9059")
		"colossus":
			eyes = "94f1d8"
			hat = path("M-12 -12 Q-29 -12 -30 -32 L-23 -25 L-20 -30 L-18 -21 L-10 -19Z M11 -12 Q30 -13 29 -32 L23 -25 L20 -30 L18 -21 L10 -19Z","d4c398")
			hat += path("M-19 -11 L-15 -23 L-8 -21 L0 -33 L8 -21 L16 -23 L19 -11 L8 -15 L0 -9 L-9 -15Z","415262")
			hat += path("M-15 -17 L-7 -18 L0 -28 L8 -18 L15 -17 L0 -11Z",GOLD)+dot(0,-18,4,INK)+dot(0,-18,2.7,"83ffe4")
			gear = path("M-2 14 V-25 H2 V14Z","995644")+path("M-15 -14 L-14 -25 L-8 -31 L10 -30 L16 -25 L15 -13 L8 -10 L-9 -10Z","435565")
			gear += path("M-13 -24 L-8 -29 H10 L14 -24Z M-11 -14 H13 L8 -11 H-9Z","94a6aa")
			gear += path("M-2 -26 H2 V-23 H6 V-20 H2 V-15 H-2 V-20 H-6 V-23 H-2Z","95f8dc")
		"engine":
			back += path("M-27 4 L-30 -21 H-18 L-15 2Z M15 1 L18 -25 H29 L26 6Z","523646")
			back += path("M-31 -23 H-17 V-18 H-31Z M17 -27 H30 V-22 H17Z","da8446")
			hat = path("M-20 -10 V-17 L-13 -18 L-14 -23 L-7 -27 L-4 -23 L3 -23 L6 -29 L14 -25 L13 -19 L20 -17 V-10Z","b46738")
			hat += dot(0,-17,8,"492637")+dot(0,-17,6,"e59b56")+dot(0,-17,4,"ff5627")+dot(-1,-18,2,"fff2aa")
			mask += path("M-10 0 H12 L8 7 H-6Z","562837")+path("M-6 1 H-4 V5 H-6Z M-1 1 H1 V6 H-1Z M4 1 H6 V5 H4Z","ff9e43",0)
			gear += dot(11,-12,8,GOLD)+dot(11,-12,6,INK)+dot(11,-12,3,"ff502b")
		"keeper":
			eyes = "e9c2ff"
			hat = path("M-16 -10 Q-27 -20 -24 -34 L-16 -23 L-11 -29 L-6 -20 L0 -36 L6 -20 L12 -29 L16 -23 L24 -34 Q26 -21 16 -10 L8 -15 L0 -8 L-9 -15Z","b69ae4")
			hat += path("M-19 -23 L-7 -17 L0 -29 L7 -17 L19 -23 L14 -14 L0 -9 L-13 -14Z","533974")
			for x in [-12,0,12]:
				hat += dot(x,-17,3,GOLD)+dot(x,-17,1.8,"fff4ff")
			gear += path("M-3 -8 L-5 -22 L1 -35 L6 -22 L3 -8 L1 -12Z","ad79e5")+path("M1 -33 L1 -13 L-3 -22Z","ffeaff",0)
		"architect":
			eyes = "ff7655"
			hat = path("M-19 -9 L-23 -29 L-15 -22 L-11 -33 L-6 -20 L0 -36 L7 -20 L12 -33 L16 -21 L23 -29 L19 -9 L8 -14 L1 -9 L-9 -14Z","341f36")
			hat += path("M-17 -14 L-12 -23 L-11 -16 L-5 -15 L0 -29 L6 -15 L12 -16 L13 -23 L17 -14 L0 -10Z","ce7756")
			hat += path("M0 -25 L4 -17 L0 -12 L-4 -17Z","ff3d43")+dot(0,-17,1.6,"ffe2a2")
			gear = path("M-11 -6 L0 -23 L11 -6 L0 10Z",GOLD)+path("M-9 -6 L0 -20 L9 -6 L0 7Z","511b40")+path("M-6 -6 L0 -17 L6 -6 L0 4Z","ff3749")+path("M-4 -6 L0 -13 L0 0Z","ffd19b")
			back += path("M-12 -3 L-31 -18 L-26 8 L-20 4 L-18 17 L-9 10Z M12 -3 L31 -18 L26 8 L20 4 L18 17 L9 10Z","88223e")
	var dark := Color(coat).darkened(.25).to_html(false)
	var light := Color(coat).lightened(.15).to_html(false)
	var body := path("M-11 0 Q0 -4 11 0 L14 15 Q0 20 -14 15Z",coat)
	body += path("M-10 1 L-5 1 L-4 14 L-12 15Z M10 1 L5 1 L4 14 L12 15Z",dark,0)
	body += path("M-8 0 L0 5 L8 0 L4 7 L0 10 L-4 7Z",light,0)
	body += crest + path("M-13 12 Q0 15 13 12 L13 16 Q0 18 -13 16Z","3f293b",0)
	body += path("M-3 12 H3 V17 H-3Z",GOLD,0)+path("M-1 13 H1 V16 H-1Z","573241",0)
	body += shoulder_extra
	# Class silhouettes and armor accents. The large bosses are visibly broader
	# than the regular guards, with distinct paper armor and cape panels.
	match id:
		"runner":
			body += path("M-11 0 L-5 -2 L-1 5 L-7 8 L-13 4Z M11 0 L5 -2 L1 5 L7 8 L13 4Z","a94458")
		"skeleton":
			body += path("M-10 1 Q0 -3 10 1 L7 5 L-7 5Z","367e78")+path("M-5 6 H5 L3 8 H-3Z M-4 9 H4 L2 11 H-2Z",BONE,0)
		"bomber":
			body += path("M-10 1 L-6 -1 L8 12 L5 15Z","86574d")+dot(7,5,3.3,"b75c47")+dot(7,5,1.3,GOLD)
		"shaman":
			back += path("M-9 0 L-18 17 L-11 15 L-7 23 L0 19 L7 23 L14 16 L9 0Z","396556")
			body += path("M-7 0 L0 5 L7 0 L4 12 L0 16 L-4 12Z","83a27a")+path("M0 5 L3 9 L0 12 L-3 9Z","c5d5a5")
		"brute","colossus":
			body += path("M-12 0 Q-18 -1 -20 5 L-17 12 L-8 8 L-7 1Z M12 0 Q18 -1 20 5 L17 12 L8 8 L7 1Z","a56545")
			body += path("M-17 4 L-10 3 L-12 8 L-17 9Z M17 4 L10 3 L12 8 L17 9Z","cf9563",0)
			if id=="colossus":
				body += path("M-13 6 L-8 1 L0 6 L8 1 L13 6 L10 14 L0 18 L-10 14Z","784040")
				body += path("M-5 8 L0 5 L5 8 L3 14 L-3 14Z",GOLD)+dot(0,10,2,"ed7850")
				back += path("M-14 -2 L-25 16 L-12 15 L-6 25 L0 20 L6 25 L18 16 L14 -2Z","7c3040")
		"bulwark","elite","keeper":
			body += path("M-13 0 L-7 -2 L0 5 L7 -2 L13 0 L10 7 L0 12 L-10 7Z",light)
			body += path("M-4 5 L0 1 L4 5 L0 9Z",GOLD)
			if id=="keeper":
				back += path("M-14 -2 L-20 24 L-8 21 L0 28 L8 21 L20 24 L14 -2Z","494064")
				body += path("M-12 1 L-21 4 L-16 12 L-9 8Z M12 1 L21 4 L16 12 L9 8Z","8477aa")+path("M-19 4 L-13 3 L-12 7 L-17 8Z M19 4 L13 3 L12 7 L17 8Z",GOLD,0)
		"mortar","engine":
			body += path("M-10 1 H10 L13 13 L0 17 L-13 13Z","71515b")+dot(0,6,5,GOLD)+dot(0,6,3,"382e40")+dot(0,6,1.5,"d7784e")
			if id=="engine":
				body += path("M-12 0 L-21 2 L-18 13 L-10 10Z M12 0 L21 2 L18 13 L10 10Z","a66d44")
				body += dot(-16,6,2.4,"ddae62")+dot(16,6,2.4,"ddae62")
		"architect":
			back += path("M-12 -1 L-22 20 L-12 17 L0 28 L12 17 L22 20 L12 -1Z","492236")
			body += path("M-13 0 L-6 0 L0 6 L6 0 L13 0 L10 13 L0 20 L-10 13Z","9f4054")
			body += path("M0 3 L5 8 L0 15 L-5 8Z",GOLD)+path("M0 5 L3 8 L0 12 L-3 8Z","ff6357")
	var face := path(hood,coat,1.2)+path("M-15 -9 Q-13 -21 1 -21 Q-8 -15 -10 -8Z",light,0)
	face += path("M-16 -6 Q-9 5 0 4 Q10 5 16 -5 L12 3 L4 7 L-9 5Z",dark,0)
	face += mask
	# Mask and eyes share a single pivot, and the helmet/hood ornament is a separate cutout.
	var gaze := ""
	if id=="skeleton":
		gaze = dot(-4,-7,3.0,eyes)+dot(9,-7,2.7,eyes)+dot(-3,-8,1.0,BONE)+dot(10,-8,.9,BONE)
	elif id in ["mortar","engine"]:
		gaze = dot(-5,-6,2.5,"be543c")+dot(9,-6,2.5,"be543c")+dot(-4,-7,.9,BONE)+dot(10,-7,.9,BONE)
	else:
		gaze = path("M-10 -10 Q-6 -12 -1 -8 Q1 -2 -5 -1 Q-11 -3 -10 -10Z M5 -8 Q10 -12 14 -10 Q15 -3 9 -1 Q4 -2 5 -8Z",eyes,0)
		gaze += dot(-5,-5,2.0,INK)+dot(9,-5,2.0,INK)+dot(-4,-7,1.15,BONE)+dot(10,-7,1.15,BONE)
		gaze += path("M-11 -11 L-9 -12 L0 -9 L-1 -7Z M5 -9 L14 -12 L15 -11 L6 -7Z",INK,0)
	if id=="bomber":
		hat+=path("M10 -32 L12 -28 L17 -27 L12 -25 L10 -21 L8 -26 L4 -28 L9 -29Z",GOLD,0)
	body += path("M-12 0 L-4 3 L0 7 L5 3 L12 0 L9 6 L0 10 L-9 6Z","562237")
	body += path("M-9 4 L0 8 L9 4 L0 10Z",GOLD,0)+dot(0,8,2.1,INK)+dot(0,8,1.2,eyes)
	var arm := path("M0 -3.2 Q5 -4.5 12 -3 H15 V3 H0Z",dark,1.0)+path("M2 -2 Q6 -3 9 -2 L9 -1 H2Z",light,0)
	return {"back":back,"body":body,"boot":foot,"head":face,"hat":hat,"eyes":gaze,"fist":fist,"gear":gear,"arm":arm}

static func bake_source(id: String) -> Dictionary:
	var sources := drawing(id)
	var output := {}
	for key in sources:
		if str(sources[key]).is_empty():
			continue
		var pixels := Image.new()
		pixels.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="320" height="320" viewBox="-40 -40 80 80"><g stroke-linejoin="round" stroke-linecap="round">'+sources[key]+'</g></svg>')
		var bounds := pixels.get_used_rect().grow(15)
		var pic := pixels.get_region(bounds)
		pic.generate_mipmaps()
		output[key] = [ImageTexture.create_from_image(pic),(Vector2(bounds.position)+Vector2(bounds.size)*.5-Vector2.ONE*160)/4]
	return output

static func bake(id: String) -> Dictionary:
	if sheets.has(id):
		return sheets[id]
	var output := {}
	var data: Dictionary = preload("res://scripts/paper_foe_atlas.gd").REGIONS.get(id, {})
	for key in data:
		var region: Array = data[key]
		var texture := AtlasTexture.new()
		texture.atlas = preload("res://art/paper_foe_atlas.png")
		texture.region = Rect2(float(region[0]),float(region[1]),float(region[2]),float(region[3]))
		texture.filter_clip = true
		output[key] = [texture,Vector2(float(region[4]),float(region[5]))]
	sheets[id] = output
	return output

func piece(key: String, alias := "") -> void:
	var pair: Array = sheets[kind][key]
	var item := Sprite2D.new()
	item.texture = pair[0]
	item.offset = pair[1]*4
	item.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	item.scale = Vector2.ONE*.25
	add_child(item)
	parts[alias if alias else key] = item

func design_id(cfg: Dictionary, large: bool) -> String:
	var kind_id := str(cfg.get("type", "slime"))
	if large or kind_id == "gatekeeper":
		var file := str(cfg.get("sprite", "boss_colossus.svg")).get_file().get_basename()
		return file.trim_prefix("boss_" if large else "miniboss_")
	return kind_id


func build(parent_sprite: Sprite2D, id: String, large := false) -> void:
	kind=id
	boss=large
	goo=id in ["slime","slimelet"]
	parent_sprite.add_child(self)
	time = float(get_instance_id()%100)/17.0
	bake(id)
	if not goo:
		for key in ["back","boot","arm","body","head","hat","eyes","fist","gear","fist"]:
			if not sheets[kind].has(key):
				continue
			piece(key,"grip" if key=="fist" and parts.has("fist") else "")
			if key=="boot":
				piece("boot","front")
			elif key=="arm":
				piece("arm","left_arm")
	else:
		piece("head")
		piece("eyes")
	# Keep combat and codex silhouettes identical. The hitbox stays on the parent.
	if large:
		match kind:
			"colossus":
				parts.body.scale = Vector2(.31, .26)
				parts.gear.scale = Vector2.ONE * .30
			"engine":
				parts.back.scale = Vector2(.34, .27)
				parts.body.scale = Vector2(.32, .25)
				parts.gear.scale = Vector2.ONE * .30
			"keeper":
				parts.back.scale = Vector2(.29, .33)
				parts.gear.scale = Vector2(.23, .32)
			"architect":
				parts.back.scale = Vector2(.32, .29)
	animate(0,Vector2.ZERO,false,0,0,false)

func animate(dt: float, movement: Vector2, left: bool, attack: float, wind: float, rush: bool) -> void:
	time += dt
	var size_factor := 2.0 if boss else 1.0
	var blend := 1.0 - exp(-dt * 13.0) if dt > 0 else 1.0
	facing = lerpf(facing, -1.0 if left else 1.0, blend)
	scale = Vector2.ONE * size_factor
	pace = lerpf(pace, clampf(movement.length()/40.0,0,1), blend)
	var direction := -1.0 if movement.x < -5 else 1.0
	stride_rate = lerpf(stride_rate, minf(14.0, movement.length()/(6.8*size_factor))*direction, blend)
	phase = fposmod(phase+dt*stride_rate,TAU)
	var swing := sin(phase)*pace
	var hop := cos(phase*2)*pace
	var breath := sin(time*2.7)
	recoil = lerpf(recoil, pow(sin(clampf(attack,0,1)*PI),1.2), 1.0-exp(-dt*26.0) if dt>0 else 1.0)
	anticipation = lerpf(anticipation, clampf(wind,0,1), blend)
	rush_amount = lerpf(rush_amount, float(rush), blend)
	var hit := recoil
	var tilt := facing * (hit * .10 - anticipation * .10 + rush_amount * .13)
	var head: Sprite2D = parts.head
	if goo:
		var jump := pow(maxf(0,sin(phase)),2.0)*pace
		var squash := .09*pace*cos(phase*2)+.025*breath-.12*hit
		head.position=Vector2(facing * 3 * hit,13-jump*8+squash*4)
		head.scale=Vector2(1+squash,1-squash)*.25
		head.rotation=tilt
	else:
		var bob := .85*hop+breath*.45+1.4*anticipation
		for i in 2:
			var foot: Sprite2D = parts.boot if i==0 else parts.front
			var side := 1.0 if i==0 else -1.0
			var cycle := fposmod(phase/TAU+i*.5,1.0)
			var air := maxf(0.0,(cycle-.5)*2.0)
			var reach := cos(cycle*TAU)
			foot.position = Vector2(side*lerpf(6.6,4.0,pace)+reach*pace*7.0,20.0-pow(sin(air*PI),2.0)*pace*5.0)
			foot.rotation = -reach*pace*.22 + sin(air*PI)*pace*.10
			foot.flip_h = i==1
		parts.body.position=Vector2(0,bob)
		parts.body.rotation=tilt
		parts.back.position=Vector2(-1,bob-1)
		parts.back.rotation=facing*.12*pace+.035*sin(time*4)+tilt
		head.position=Vector2(facing * 1.2 + tilt*7,-2+bob-.35*hop)
		head.rotation=.025*swing+.45*tilt
		parts.fist.position=Vector2(-12+swing*3,10+bob-absf(swing)*2)
		var hand_target := Vector2(14+3*hit,10+bob-swing)
		var gear_angle := .12+.045*swing
		match kind:
			"skeleton":
				parts.fist.position.x += hit*10
				hand_target.x -= hit*5
			"mortar","engine","gear":
				hand_target += Vector2(-3,2)*hit
				gear_angle -= hit*.26
			"shaman","architect":
				hand_target += Vector2(4,breath-hit*7)
				gear_angle += hit*.30
			"bulwark","bomber","enemy_elite":
				hand_target.y -= hit*3
			_:
				if kind in ["brute","colossus","keeper","elite","executioner","warden"]:
					hand_target.x += (10 if kind=="colossus" else 5)+3*anticipation
					gear_angle += .23
				gear_angle += 1.0*hit-.30*anticipation
				hand_target.y -= anticipation*6
		parts.gear.position = hand_target
		parts.gear.rotation = gear_angle
		parts.grip.position = hand_target
		parts.grip.rotation = gear_angle*.4
		parts.grip.scale = Vector2.ONE*.20
		parts.grip.visible = kind not in ["bulwark","enemy_elite","bomber","architect","mortar","engine","gear"]
		# Both arms pivot from the torso to their hands, keeping the joints covered.
		attach_arm(parts.arm,Vector2(7,6).rotated(tilt)+parts.body.position,hand_target)
		attach_arm(parts.left_arm,Vector2(-7,6).rotated(tilt)+parts.body.position,parts.fist.position)
		if parts.has("hat"):
			parts.hat.transform = head.transform
	var blink := smoothstep(.0,.11,absf(fmod(time,3.55)-1.75))
	parts.eyes.transform = head.transform
	parts.eyes.scale.y *= .12+.88*blink
	parts.eyes.position += Vector2(facing * 1.7,-5*(1-blink))

func attach_arm(arm: Sprite2D, shoulder: Vector2, hand: Vector2) -> void:
	var reach := hand-shoulder
	arm.position = shoulder
	arm.rotation = reach.angle()
	arm.scale = Vector2(maxf(.04,reach.length()/60.0),.25)

# Transfer only the artwork. The actor can immediately leave combat.
func fall(container: Node) -> void:
	var old_tint: Color = get_parent().modulate
	reparent(container,true)
	modulate *= old_tint
	var duration := .92 if boss else .65
	var tween := create_tween().set_parallel()
	tween.tween_property(self,"modulate:a",0.0,duration*.40).set_delay(duration*.60).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	var i := 0
	for key in parts:
		var part: Sprite2D = parts[key]
		if not part.visible:
			continue
		var drift := Vector2(-10+float(i%5)*5,-8-i%3*3) if not goo else Vector2(0,-3)
		var origin := part.position
		var start := part.rotation
		var start_scale := part.scale
		tween.tween_method(_tumble.bind(part,origin,drift,start,start_scale),0.0,1.0,duration)
		i+=1
	tween.chain().tween_callback(queue_free)

func _tumble(t: float, part: Sprite2D, origin: Vector2, drift: Vector2, start: float, start_scale: Vector2) -> void:
	var peel := smoothstep(.08,.58,t)
	var settle := smoothstep(.36,1.0,t)
	part.position = origin+drift*peel+Vector2.DOWN*(9 if goo else 26)*settle
	part.rotation = start+drift.x*.055*peel
	part.scale = start_scale*Vector2(1.0+sin(t*PI)*.2 if goo else 1.0-.12*settle, maxf(.02,1.0-settle))
