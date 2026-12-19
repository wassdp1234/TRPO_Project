class_name HeroAppearance
extends RefCounted

const COLORS := ["e4d7cf", "c4c6cf", "c0a99b", "8f929d", "9e8178", "d2b7c8"]
const EYES := ["Алые", "Золотые", "Ледяные", "Чёрные"]
const EYE_COLORS := ["d74a4b", "d9ae64", "9cc9d7", "362731"]
const HAIRSTYLES := ["Зачёс назад", "Длинные", "Рваная чёлка", "Короткие"]
const HAIR_COLORS := ["211e27", "60413d", "d5d0c7", "813d43"]
const HAIR_NAMES := ["Чёрные", "Каштановые", "Серебряные", "Бордовые"]

const ARMOR := {
	"knight": ["Кираса алой гвардии", "Кровавый клинок", "67707f"],
	"ranger": ["Плащ ночного дозора", "Лунный лук", "465c63"],
	"scavenger": ["Кожаный плащ тени", "Гравированный кинжал", "57434d"],
	"ascetic": ["Мантия кровавого мага", "Сгусток крови", "79414c"],
	"bellringer": ["Одеяние склепа", "Погребальный колокол", "60546c"],
}

static func layers(class_id: String, appearance: Dictionary) -> Dictionary:
	var skin: String = COLORS[clampi(int(appearance.get("color", 0)), 0, COLORS.size() - 1)]
	var eyes: String = EYE_COLORS[clampi(int(appearance.get("eyes", 0)), 0, EYES.size() - 1)]
	var hair_color: String = HAIR_COLORS[clampi(int(appearance.get("hair_color", 0)), 0, HAIR_COLORS.size() - 1)]
	var hair_style := clampi(int(appearance.get("hair", 0)), 0, HAIRSTYLES.size() - 1)
	var armor: String = ARMOR.get(class_id, ARMOR.knight)[2]
	var hair_back := ""
	var hair := ""
	match hair_style:
		0:
			hair = '<path d="M37 45 Q24 40 27 24 L20 16 Q30 18 37 10 L32 3 Q46 8 55 5 Q77 -1 88 17 L81 16 Q87 25 78 36 L73 23 Q64 27 61 34 L56 24 Q50 31 40 30Z"/><path fill="#ffffff" opacity=".14" stroke="none" d="M29 22 Q55 3 74 12 Q59 10 54 16 L59 15 Q42 16 34 31Z"/><path class="light" d="M40 17 Q55 8 68 10 M31 24 L36 21"/>'
		1:
			hair_back = '<path d="M34 22 Q60 -1 84 20 L89 68 L78 85 L73 49 L41 49 L35 85 L26 68Z"/>'
			hair = '<path d="M35 42 Q27 17 45 10 Q74 -1 84 22 L77 44 L71 25 Q56 18 42 32Z"/><path class="light" d="M40 24 Q49 9 65 15 M77 27 L80 47"/>'
		2:
			hair = '<path d="M32 43 L30 26 L36 15 L31 8 L48 12 L55 4 L67 13 L80 11 L87 28 L77 43 L73 29 L65 37 L59 23 L48 39 L45 27 L35 40Z"/><path class="light" d="M40 20 L55 14 L68 19"/>'
		3:
			hair = '<path d="M35 31 L33 20 Q47 7 62 10 L76 16 L82 30 L72 26 L67 21 L55 26 L45 22 L39 33Z"/><path class="light" d="M41 20 L57 14 L70 19"/>'
	var details := ""
	var weapon := ""
	match class_id:
		"knight":
			details = '<path fill="#9aa3ae" d="M39 59 L26 66 L24 77 L39 79 L47 68Z M77 59 L90 66 L92 77 L77 79 L69 68Z"/><path fill="#737e8b" d="M43 69 L58 74 L73 69 L70 101 L58 110 L46 101Z"/><path fill="none" stroke="#b3a68d" d="M43 83 L58 91 L73 83 M47 99 L58 105 L69 99"/><path fill="#a83c46" d="M53 76 L58 71 L63 76 L58 82Z"/>'
			weapon = '<path fill="#c2c9d0" d="M98 22 L107 11 L108 26 L97 89 L89 87Z"/><path fill="#873f46" stroke="#b09074" d="M99 24 L103 21 L95 82 L92 81Z"/><path fill="#ab895e" d="M84 84 L105 88 L104 93 L83 89Z M93 92 L98 93 L96 108 L91 107Z"/>'
		"ranger":
			details = '<path fill="#35464c" d="M43 58 Q58 49 73 58 L80 76 L64 82 L58 75 L52 82 L37 76Z"/><path fill="#735449" d="M41 74 L48 71 L76 101 L69 106Z"/><path fill="#c8aa77" d="M54 83 L59 78 L64 83 L59 88Z"/>'
			weapon = '<path fill="none" stroke="#998470" stroke-width="4" d="M91 39 Q120 71 91 108"/><path fill="none" stroke="#c6c6bf" stroke-width="1.5" d="M91 39 L91 108"/><path fill="none" stroke="#beb5a4" d="M76 73 L112 73 M107 70 L112 73 L107 76"/>'
		"scavenger":
			details = '<path fill="#2c2531" d="M40 60 L58 67 L75 60 L80 78 L59 88 L36 78Z"/><path fill="#876158" d="M39 80 L47 77 L54 101 L45 103Z M69 78 L76 82 L71 104 L63 101Z"/><path fill="#c6a575" d="M54 96 H63 V105 H54Z"/>'
			weapon = '<path fill="#c8c0bd" d="M94 80 L113 65 L108 87 L96 103 L90 97Z"/><path fill="#96765a" d="M86 96 L100 105 L96 110 L82 102Z"/><path fill="#44303b" d="M87 102 L93 106 L85 120 L79 116Z"/>'
		"ascetic":
			details = '<path fill="#422933" d="M34 59 L46 54 L58 68 L70 54 L84 59 L76 82 L58 98 L40 82Z"/><path fill="#c39774" d="M56 77 L61 77 L64 91 L58 96 L52 91Z"/><path fill="none" stroke="#bd605e" d="M43 83 L58 108 L73 83 M42 105 L58 117 L74 105"/>'
			weapon = '<circle cx="97" cy="72" r="13" fill="#7f2e43" stroke="#e98b86"/><path fill="#e98b86" stroke="none" d="M97 61 Q105 73 101 78 Q97 85 91 78 Q88 73 97 61Z"/><circle cx="97" cy="72" r="19" fill="none" stroke="#b65665" stroke-dasharray="3 4"/>'
		"bellringer":
			details = '<path fill="#383044" d="M31 61 L43 54 L58 70 L73 54 L85 61 L76 87 L58 95 L40 87Z"/><path fill="none" stroke="#b3a08d" d="M45 73 L58 86 L71 73 M47 96 L58 105 L69 96"/><circle fill="#a89878" cx="58" cy="87" r="4"/>'
			weapon = '<path fill="#a28d67" d="M87 74 Q89 64 98 64 Q106 64 108 74 L111 91 L116 97 L81 97 L85 91Z"/><path fill="none" stroke="#d3ba88" d="M88 91 H109 M92 72 Q98 67 104 72"/><circle fill="#cbb17c" cx="98" cy="103" r="5"/>'
	var parts := {}
	parts.cape = '<path fill="#5b1332" d="M27 67 Q50 85 81 69 L102 126 Q76 114 60 132 Q38 112 9 127 Q27 95 27 67Z"/><path fill="#bc183d" stroke="none" d="M32 77 Q30 98 15 122 Q36 109 54 123 L48 82Z"/><path fill="#fa4856" stroke="none" d="M32 86 L21 117 L32 111 L40 88Z"/><path fill="none" stroke="#ffb452" stroke-width="2" d="M17 117 Q40 106 58 124"/>'
	parts.body = '<path fill="#%s" d="M37 63 L78 63 L84 111 Q62 123 32 111Z"/><g transform="translate(0 11) scale(1 .9)" stroke-width="3">%s</g>' % [armor,details]
	parts.body += '<path fill="#361c31" stroke-width="2.5" d="M35 99 Q56 106 81 99 L82 108 Q61 115 34 108Z"/><path fill="#ffb746" stroke-width="2" d="M54 102 H67 V111 H54Z"/><path fill="#ad1238" d="M22 56 Q46 68 60 74 L95 55 L79 81 L60 88 L34 78Z"/><path fill="none" stroke="#ff5651" stroke-width="3" d="M32 65 L46 74 M76 75 L85 67"/><path fill="#ffcd5c" stroke-width="2" d="M50 79 L60 72 L70 79 L60 91Z"/><path fill="#d41140" stroke="none" d="M55 79 L60 76 L65 79 L60 86Z"/>'
	parts.face = '<path fill="#%s" d="M25 35 Q53 4 89 28 L92 41 L105 33 Q104 50 91 55 Q86 76 60 75 Q33 75 26 56 Q12 54 8 34 L25 41Z"/>' % skin
	parts.face += '<path fill="#903950" opacity=".28" stroke="none" d="M25 40 L32 41 Q35 71 72 72 Q32 79 25 40Z M33 37 L66 24 L78 29 L57 39 L54 34Z"/><path fill="#c45967" stroke="none" d="M15 42 L26 47 L25 52Z M95 45 L100 42 L95 50Z"/><circle fill="#ffcb52" stroke-width="2" cx="21" cy="56" r="4"/><path stroke="#e78c8e" stroke-width="2" d="M37 57 L35 60 M42 58 L40 61 M86 58 L84 61"/>'
	parts.hair = '<g transform="translate(-14 -3) scale(1.24 1.15)" stroke-width="3.6" fill="#%s">%s</g>' % [hair_color,hair.replace('class="light"','stroke="#dbc1c4" stroke-width="1.7" fill="none" opacity=".46"')]
	parts.back = '<g fill="#%s">%s</g>' % [hair_color,hair_back]
	parts.eyes = ''
	for x in [51,79]:
		parts.eyes += '<g transform="translate(%d 51)"><ellipse rx="7.5" ry="10" fill="#1d1020" stroke="none"/><ellipse cy="2" rx="5.6" ry="6.8" fill="#%s" stroke="none"/><ellipse rx="2.1" ry="5" fill="#220f23" stroke="none"/><circle cx="2" cy="-4" r="2.8" fill="white" stroke="none"/><circle cx="-2" cy="6" r="1" fill="#ffeacb" stroke="none"/></g>' % [x,eyes]
	parts.brows = '<path d="M43 37 Q49 37 57 41 M74 41 L85 37"/>'
	parts.mouth = '<path stroke-width="2.4" fill="#731537" d="M55 62 Q66 65 76 61 Q66 77 55 62Z"/><path fill="#fffbed" stroke="none" d="M58 63 L63 64 L61 69Z M69 64 L73 63 L71 68Z"/>'
	parts.boot = '<path fill="#462239" d="M-11 -14 L10 -14 L9 -5 Q23 -5 21 8 Q15 13 -11 10Z"/><path fill="#79404b" stroke="none" d="M-5 -3 Q17 -8 18 5 H-5Z"/><path stroke="#ffba59" stroke-width="3" d="M-7 -8 H6"/><path stroke="#ffdcc1" stroke-width="2" d="M10 0 L14 1"/><path d="M-8 7 H17" stroke-width="2"/>'
	parts.glove = '<path fill="#492239" d="M-9 -6 Q-9 -13 3 -11 Q14 -9 11 3 Q9 13 -4 11 Q-15 8 -9 -6Z"/><path fill="#824352" stroke="none" d="M-6 1 Q2 -6 9 0 Q7 9 -3 8Z"/><path stroke="#ffbf5b" stroke-width="3" d="M-5 -6 L3 -7"/>'
	parts.weapon = '<g transform="scale(.86) translate(-94 -%d)" stroke-width="3.5">%s</g>' % [{"ranger":73,"ascetic":98,"bellringer":66,"scavenger":105}.get(class_id,96),weapon]
	if class_id == "knight":
		parts.weapon = '<path fill="#d5ecff" d="M-7 -13 L-7 -59 L0 -78 L8 -60 L7 -13Z"/><path fill="#8095bd" stroke="none" d="M0 -70 L6 -58 V-13 H0Z"/><path stroke="#c21137" stroke-width="3" d="M0 -53 V-17"/><path fill="#fcb441" stroke-width="3" d="M-16 -23 L0 -16 L16 -23 L13 -11 L0 -7 L-14 -12Z"/><path fill="#ed2549" stroke-width="2" d="M0 -22 L6 -16 L0 -10 L-6 -16Z"/>'
	return parts
