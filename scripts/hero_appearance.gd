class_name HeroAppearance
extends RefCounted

const COLORS := ["eadfd3", "c4c6cf", "c0a99b", "8f929d", "9e8178", "d2b7c8"]
const EYES := ["Алые", "Золотые", "Ледяные", "Чёрные"]
const EYE_COLORS := ["b3202f", "d9ae64", "9cc9d7", "362731"]
const HAIRSTYLES := ["Классическая", "Длинные", "Рваная чёлка", "Короткие"]
const HAIR_COLORS := ["1c1824", "60413d", "d5d0c7", "813d43"]
const HAIR_NAMES := ["Чёрные", "Каштановые", "Серебряные", "Бордовые"]

const ARMOR := {
	"knight": ["Кираса алой гвардии", "Кровавый клинок", "6f7c8c"],
	"ranger": ["Плащ ночного дозора", "Лунный лук", "465c63"],
	"scavenger": ["Кожаный плащ тени", "Гравированный кинжал", "57434d"],
	"ascetic": ["Мантия кровавого мага", "Сгусток крови", "79414c"],
	"bellringer": ["Одеяние склепа", "Погребальный колокол", "60546c"],
}

# Base cloth, light fold, lining and shaded fold.
const CLOTH := {
	"knight": ["a12f46", "d75b60", "621e38", "80243d"],
	"ranger": ["286160", "53a38b", "183640", "204950"],
	"scavenger": ["503862", "916395", "30213f", "402955"],
	"ascetic": ["79243f", "ba4561", "3d1732", "551e39"],
	"bellringer": ["39486e", "7386ad", "22233e", "303557"],
}

static func shape(svg: String) -> String:
	return '<g transform="translate(-28 -27.4) scale(.43)" stroke="none">'+svg+'</g>'

static func layers(class_id: String, appearance: Dictionary) -> Dictionary:
	var skin: String = COLORS[clampi(int(appearance.get("color", 0)), 0, COLORS.size() - 1)]
	var eyes: String = EYE_COLORS[clampi(int(appearance.get("eyes", 0)), 0, EYES.size() - 1)]
	var hair_color: String = HAIR_COLORS[clampi(int(appearance.get("hair_color", 0)), 0, HAIR_COLORS.size() - 1)]
	var hair_style := clampi(int(appearance.get("hair", 0)), 0, HAIRSTYLES.size() - 1)
	var armor: String = ARMOR.get(class_id, ARMOR.knight)[2]
	var weapon := ""
	match class_id:
		"knight":
			weapon = '<path fill="#c2c9d0" d="M98 22 L107 11 L108 26 L97 89 L89 87Z"/><path fill="#873f46" stroke="#b09074" d="M99 24 L103 21 L95 82 L92 81Z"/><path fill="#ab895e" d="M84 84 L105 88 L104 93 L83 89Z M93 92 L98 93 L96 108 L91 107Z"/>'
		"ranger":
			weapon = '<path fill="none" stroke="#998470" stroke-width="2.12" d="M91 39 Q120 71 91 108"/><path fill="none" stroke="#c6c6bf" stroke-width="0.795" d="M91 39 L91 108"/><path fill="none" stroke="#beb5a4" d="M76 73 L112 73 M107 70 L112 73 L107 76"/>'
		"scavenger":
			weapon = '<path fill="#c8c0bd" d="M94 80 L113 65 L108 87 L96 103 L90 97Z"/><path fill="#96765a" d="M86 96 L100 105 L96 110 L82 102Z"/><path fill="#44303b" d="M87 102 L93 106 L85 120 L79 116Z"/>'
		"ascetic":
			weapon = '<circle cx="97" cy="72" r="13" fill="#7f2e43" stroke="#e98b86"/><path fill="#e98b86" stroke="none" d="M97 61 Q105 73 101 78 Q97 85 91 78 Q88 73 97 61Z"/><circle cx="97" cy="72" r="19" fill="none" stroke="#b65665" stroke-dasharray="3 4"/>'
		"bellringer":
			weapon = '<path fill="#a28d67" d="M87 74 Q89 64 98 64 Q106 64 108 74 L111 91 L116 97 L81 97 L85 91Z"/><path fill="none" stroke="#d3ba88" d="M88 91 H109 M92 72 Q98 67 104 72"/><circle fill="#cbb17c" cx="98" cy="103" r="5"/>'
	# The supplied cutout is the basis for these individually shaded pieces.
	var parts := {}
	var skin_shadow := Color(skin).lerp(Color("ac687a"), 0.21).to_html(false)
	var hair_light := Color(hair_color).lerp(Color("c2aec2"), 0.28).to_html(false)
	var armor_dark := Color(armor).darkened(0.23).to_html(false)
	var armor_light := Color(armor).lightened(0.23).to_html(false)
	var iris_dark := Color(eyes).darkened(0.40).to_html(false)
	parts.cape = shape(
		'<path d="M150 235 Q197 244 250 235 Q266 312 299 351 L266 343 L238 335 L200 366 L164 335 L101 351 Q136 311 150 235Z" fill="#942540"/>' +
		'<path d="M150 244 L178 257 L160 331 L121 343Z" fill="#c34e5d"/>' +
		'<path d="M178 257 L200 276 L196 351 L160 331Z M222 257 L200 276 L206 351 L240 331Z" fill="#68182f"/>' +
		'<path d="M253 246 L280 340 L240 331 L222 257Z" fill="#771c36"/>' +
		'<path d="M116 343 L162 329 L200 356 L238 329 L284 341" fill="none" stroke="#cb9c63" stroke-width="2.6"/>')
	parts.body = shape(
		'<path d="M155 255 Q175 239 200 245 Q225 239 245 255 L248 325 Q225 335 200 331 Q175 335 152 325Z" fill="#%s"/>' % armor +
		'<path d="M156 259 L170 250 L176 305 L165 325 L154 324Z M244 259 L230 250 L224 305 L235 325 L246 324Z" fill="#%s"/>' % armor_dark +
		'<path d="M178 269 L200 283 L222 269 L219 305 L200 316 L181 305Z" fill="#%s"/>' % armor_light +
		'<path d="M200 284 V308 M174 286 L170 311 M226 286 L230 311" fill="none" stroke="#302836" stroke-opacity=".38" stroke-width="2.6"/>')
	parts.belt = shape(
		'<path d="M152 306 Q200 312 248 306 L247 320 Q200 326 153 320Z" fill="#362439"/>' +
		'<path d="M155 309 Q172 313 190 312 M210 312 Q228 313 245 309" fill="none" stroke="#875b62" stroke-width="2"/>' +
		'<rect x="189" y="304" width="22" height="22" rx="3" fill="#b68a43"/><rect x="193" y="307" width="14" height="15" rx="2" fill="#f0c46c"/>' +
		'<rect x="197" y="310" width="6" height="10" rx="1" fill="#5c2c3a"/>')
	parts.collar = shape(
		'<path d="M153 240 L178 244 L200 270 L222 244 L247 240 L229 275 L200 290 L171 275Z" fill="#701a35"/>' +
		'<path d="M153 240 L178 244 L200 270 L181 276Z M247 240 L222 244 L200 270 L219 276Z" fill="#c7354e"/>' +
		'<path d="M187 266 L200 257 L213 266 L200 281Z" fill="#d9aa57"/><path d="M193 266 L200 261 L207 266 L200 275Z" fill="#a92646"/>')
	parts.shoulder = '<path d="M-7 -4 Q-4 -9 3 -8 Q8 -7 8 -2 L7 4 Q3 9 -3 7 Q-8 5 -7 -4Z" fill="#6c2842"/><path d="M-5 -3 Q-3 -6 3 -6 Q6 -5 6 -3 L3 0 L-4 0Z" fill="#aa4a59"/><path d="M-6 3 L1 6 L6 3" fill="none" stroke="#b88d5a" stroke-width=".8"/>'
	parts.glove = '<path d="M-5.8 -7.5 L4 -8 Q7 -4 6 2 L5 7 Q0 9 -5 6 L-7 0Z" fill="#582039"/><path d="M-4 -5 H4 L4 -2 H-4Z" fill="#9f5764"/><path d="M-6 3 Q0 5 5 3 L5 5 Q0 7 -5 5Z" fill="#d5aa5e"/>'
	parts.boot = '<path fill="#42384c" d="M-6.5 -13 H6 V-4 H-6.5Z"/><path fill="#65343e" d="M-7 -7 L6.5 -7 L7.5 -1 Q10 0 10 5 L8 7 H-8 L-8 0Z"/><path d="M-7 4 Q0 5.2 9 4.1 L8 7 H-8Z" fill="#3c2231"/><path d="M-5 -4 H5 V-1.6 H-5Z" fill="#dcb26b"/><path d="M1 .5 Q6 -.6 8 2 L3 3Z" fill="#a05c63"/>'
	parts.ears = shape(
		'<path d="M109 170 Q131 170 150 166 L155 200 Q136 194 124 185Z M291 170 Q269 170 250 166 L245 200 Q264 194 276 185Z" fill="#%s"/>' % skin +
		'<path d="M120 177 L145 176 L146 190Z M280 177 L255 176 L254 190Z" fill="#bd7d88"/>' +
		'<circle cx="130" cy="188" r="5" fill="#d4aa60"/><circle cx="129" cy="187" r="1.7" fill="#f8dfa3"/>')
	parts.face = shape(
		'<path d="M139 170 Q156 140 200 143 Q244 140 261 170 L263 197 Q263 223 239 240 Q200 257 161 240 Q137 223 137 197Z" fill="#%s"/>' % skin +
		'<path d="M138 195 Q143 222 165 235 Q200 251 236 235 Q221 248 200 250 Q157 246 145 220Z" fill="#%s"/>' % skin_shadow +
		'<ellipse cx="153" cy="221" rx="9" ry="5.5" fill="#db929c" opacity=".58"/><ellipse cx="247" cy="221" rx="9" ry="5.5" fill="#db929c" opacity=".58"/>' +
		'<path d="M199 210 Q196 214 197 215 Q200 217 204 215" fill="none" stroke="#a56f82" stroke-width="1.5" stroke-linecap="round"/>')
	# Every front hairstyle is a continuous shape with a connected hairline.
	# Long locks are the only separate rear piece.
	var silhouette := ""
	var locks := ""
	var shine := ""
	var dark_hair := Color(hair_color).darkened(0.20).to_html(false)
	match hair_style:
		0: # Swept widow's peak
			silhouette = "M134 201 Q123 165 136 135 Q149 106 174 103 Q181 83 198 88 Q211 94 218 104 Q230 100 243 92 L247 114 Q272 135 269 174 L264 201 L252 185 Q249 163 231 150 Q218 161 201 178 Q188 163 180 155 Q163 158 150 178 L143 201Z"
			locks = "M139 151 Q151 106 191 103 Q180 113 172 131 Q154 138 139 165Z M197 96 Q219 110 236 114 Q254 127 261 153 Q246 133 225 128 Q208 138 201 151 Q200 126 197 96Z"
			shine = "M146 144 Q158 117 181 113 L176 121 Q158 129 146 150Z M220 113 Q242 119 252 137 L246 137 Q237 125 218 121Z"
		1: # Long side-parted hair
			parts.back = shape('<path d="M130 151 Q125 108 166 100 Q200 83 235 100 Q277 111 272 154 L273 221 Q270 252 282 265 L253 257 L243 269 L229 246 L171 246 L158 269 L146 257 L118 265 Q129 248 128 221Z" fill="#%s"/>' % hair_color)
			silhouette = "M134 215 Q125 175 132 143 Q135 112 164 101 Q200 86 236 101 Q268 114 269 152 L266 218 Q260 232 249 237 L253 203 Q257 170 227 144 Q207 163 178 165 Q162 177 149 198 L150 238 Q136 230 134 215Z"
			locks = "M140 183 Q133 142 154 121 Q173 102 205 105 Q182 115 174 137 Q152 152 140 183Z M215 106 Q251 111 260 143 L259 184 Q247 156 224 145Z"
			shine = "M145 149 Q155 119 188 110 L184 117 Q161 128 145 158Z M232 114 Q253 127 257 145 L251 141 Q246 130 232 122Z"
		2: # Textured fringe
			silhouette = "M133 199 Q122 171 130 139 L125 122 L144 124 L140 103 L160 110 L176 88 L190 101 L204 80 L217 100 L239 91 L239 109 L262 107 L257 125 Q276 145 268 172 L264 199 L253 182 Q250 175 243 172 L235 188 L218 172 L206 186 L189 170 L177 185 L162 168 Q149 177 143 199Z"
			locks = "M136 143 L149 130 L149 116 L168 122 L179 103 L190 117 L204 95 L207 123 L198 146 L180 149 L161 157 L145 172Z M219 110 L234 104 L232 124 L251 120 Q264 143 258 165 L246 151 L230 158Z"
			shine = "M141 146 L158 131 L154 141 L178 125 L175 136 L157 150Z M205 108 L210 121 L200 136 L197 127Z M235 123 L248 132 L251 142 L242 137Z"
		3: # Short, neatly side-parted cut
			silhouette = "M135 197 Q126 174 130 149 Q133 116 157 107 Q179 94 204 99 Q232 93 251 114 Q273 135 269 167 L264 197 L253 180 L252 157 Q234 148 222 133 Q204 156 184 160 Q165 164 151 161 L147 182Z"
			locks = "M138 148 Q145 109 197 105 Q209 105 221 112 Q196 132 169 143 Q152 150 138 156Z M228 113 Q253 119 261 145 L255 153 Q239 143 228 130Z"
			shine = "M145 138 Q162 116 196 111 Q185 119 164 127 L145 146Z M237 123 Q249 130 252 141 L246 138Z"
	parts.hair = shape('<path d="%s" fill="#%s"/><path d="%s" fill="#%s"/><path d="%s" fill="#%s"/>' % [silhouette,hair_color,locks,dark_hair,shine,hair_light])
	# A narrow second highlight follows the selected fringe.
	parts.hair += shape('<path d="%s" transform="translate(5 6)" fill="#%s" opacity=".22"/>' % [shine, hair_light])
	parts.brows = shape('<path d="M151 186 Q167 179 190 188 L188 194 Q167 185 152 192Z M249 186 Q233 179 210 188 L212 194 Q233 185 248 192Z" fill="#%s"/>' % hair_color)
	parts.eyes = shape(
		'<ellipse cx="172" cy="206" rx="14.8" ry="17.3" fill="#%s"/><ellipse cx="228" cy="206" rx="14.8" ry="17.3" fill="#%s"/>' % [iris_dark,iris_dark] +
		'<ellipse cx="172" cy="205" rx="12.6" ry="15.0" fill="#%s"/><ellipse cx="228" cy="205" rx="12.6" ry="15.0" fill="#%s"/>' % [eyes,eyes] +
		'<ellipse cx="173" cy="208" rx="6.1" ry="10.6" fill="#361a31"/><ellipse cx="229" cy="208" rx="6.1" ry="10.6" fill="#361a31"/>' +
		'<circle cx="177" cy="201" r="4.3" fill="#fff1d9"/><circle cx="233" cy="201" r="4.3" fill="#fff1d9"/><circle cx="168" cy="213" r="1.5" fill="#edb2a1"/><circle cx="224" cy="213" r="1.5" fill="#edb2a1"/>')
	parts.mouth = shape(
		'<path d="M181 226 Q199 234 219 224 Q215 239 201 241 Q188 241 181 226Z" fill="#3c1729"/>' +
		'<path d="M185 229 L193 232 L190 238Z M207 231 L215 228 L210 238Z" fill="#fff1dc"/><path d="M196 239 Q201 236 206 239 L201 241Z" fill="#aa4e64"/>')
	parts.grip = '<path d="M-5 -5 Q-1 -8 3 -6 Q7 -4 6 2 Q4 7 -2 6 L-6 3Z" fill="#65283f"/><path d="M-3 -4 Q0 -6 3 -4 L2 -2 L-2 -2Z" fill="#ad5965"/><path d="M0 1 L3 2" fill="none" stroke="#442339" stroke-width="1"/>'
	parts.weapon = '<g transform="scale(.86) translate(-94 -%d)" stroke="none">%s</g>' % [{"ranger":73,"ascetic":98,"bellringer":66,"scavenger":105}.get(class_id,96),weapon]
	if class_id == "knight":
		parts.weapon = '<g transform="scale(.43) translate(-272 -272)" stroke="none"><path d="M262 248 L269 177 L282 138 L295 176 L283 248Z" fill="#b9c9da"/><path d="M282 142 L281 216 L274 247 L283 248 L295 176Z" fill="#8494ac"/><path d="M273 240 L279 168 L283 150 L286 176 L281 240Z" fill="#af2747"/><path d="M270 176 L282 138 L275 176 L267 242" stroke="#dce8e7" stroke-width="2.6" fill="none"/><path d="M249 246 L260 242 L272 247 L284 242 L295 246 L292 257 H252Z" fill="#c49a51"/><path d="M251 247 L272 250 L293 247 L291 251 H253Z" fill="#efc775"/><path d="M272 244 L279 251 L272 258 L265 251Z" fill="#8f2441"/><path d="M268 256 H276 V274 H268Z" fill="#59303e"/><path d="M268 259 L276 263 M268 265 L276 269" stroke="#a66c5f" stroke-width="2"/></g>'

	var palette: Array = CLOTH.get(class_id, CLOTH.knight)
	parts.cape = parts.cape.replace("942540", palette[0]).replace("c34e5d", palette[1]).replace("68182f", palette[2]).replace("771c36", palette[3])
	parts.collar = parts.collar.replace("701a35", palette[2]).replace("c7354e", palette[1])
	parts.shoulder = parts.shoulder.replace("6c2842", palette[3]).replace("aa4a59", palette[1])
	parts.collar += shape('<path d="M157 247 L179 271 L187 267 M243 247 L221 271 L213 267" stroke="#f1ca83" stroke-width="3" fill="none"/><path d="M194 266 L200 262 L197 268Z" fill="#ffdec0"/>')
	parts.body += shape('<path d="M177 285 L200 299 L223 285 M178 296 L200 309 L222 296" fill="none" stroke="#f7dbad" stroke-width="3" opacity=".68"/>')
	# Class accents are attached to the existing moving paper layers.
	match class_id:
		"knight":
			parts.shoulder += '<path d="M-5 -2 L0 -5 L5 -2 L0 2Z" fill="#e2b875"/><path d="M-2 -2 L0 -4 L2 -2 L0 0Z" fill="#8a2540"/>'
		"ranger":
			parts.hair += shape('<path d="M144 163 Q106 134 121 97 Q151 113 144 163Z" fill="#48947f"/><path d="M144 166 L122 104 M133 136 L135 121 M137 146 L122 137" stroke="#f0cd84" stroke-width="3" fill="none"/><circle cx="144" cy="164" r="7" fill="#e7c37a"/>')
		"scavenger":
			parts.collar += shape('<path d="M152 236 Q193 264 249 236 L236 265 Q193 287 162 261Z" fill="#624571"/><path d="M162 249 Q192 271 239 248" fill="none" stroke="#c595ba" stroke-width="4"/>')
		"ascetic":
			parts.hair += shape('<path d="M142 143 Q198 171 258 143 L253 151 Q202 181 147 151Z" fill="#d2a35a"/><path d="M200 141 L213 158 L200 178 L187 158Z" fill="#ffda91"/><path d="M200 147 L208 158 L200 171 L192 158Z" fill="#c33854"/>')
		"bellringer":
			parts.hair += shape('<path d="M226 112 Q221 138 250 140 Q234 151 221 135 Q214 121 226 112Z" fill="#f3d288"/><path d="M243 111 L247 120 L255 124 L247 127 L243 136 L240 127 L232 124 L240 120Z" fill="#fbe4ab"/>')
	return parts
