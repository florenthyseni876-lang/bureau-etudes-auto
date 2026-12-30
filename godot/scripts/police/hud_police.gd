class_name HudPolice
extends Control
## Affichage de la police (js/62 : alerte, animerAlertes, afficherHud) : bandeau d'alerte 3 s, liseret rouge et bleu tant
## qu'elle voit le joueur, étoiles du niveau de recherche et consigne.

var bandeau: PanelContainer
var ligne: PanelContainer
var liseret: ColorRect
var _flash: ColorRect
var flashs := 0                  ## éclairs de radar (tests)
var _titre: Label
var _texte: Label
var _etat: RichTextLabel
var _fond: StyleBoxFlat
var _reste := 0.0
var _t := 0.0


func _ready() -> void:
	name = "HudPolice"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	liseret = ColorRect.new()
	liseret.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	liseret.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform vec4 teinte : source_color = vec4(1.0, 0.1, 0.1, 0.3);
void fragment() {
	vec2 bord = min(UV, 1.0 - UV) / vec2(0.075, 0.13);
	float f = 1.0 - smoothstep(0.0, 1.0, min(bord.x, bord.y));
	COLOR = vec4(teinte.rgb, teinte.a * f * f);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	liseret.material = m
	liseret.visible = false
	add_child(liseret)
	_flash = ColorRect.new()
	_flash.color = Color.WHITE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.modulate.a = 0.0
	_flash.visible = false
	add_child(_flash)
	bandeau = PanelContainer.new()
	_fond = StyleBoxFlat.new()
	_fond.set_corner_radius_all(6)
	_fond.content_margin_left = 26
	_fond.content_margin_right = 26
	_fond.content_margin_top = 8
	_fond.content_margin_bottom = 10
	bandeau.add_theme_stylebox_override("panel", _fond)
	bandeau.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bandeau.anchor_top = 0.27
	bandeau.anchor_bottom = 0.27
	bandeau.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bandeau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bandeau.visible = false
	add_child(bandeau)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	bandeau.add_child(v)
	_titre = Label.new()
	_titre.add_theme_font_size_override("font_size", 30)
	_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_titre)
	_texte = Label.new()
	_texte.add_theme_font_size_override("font_size", 17)
	_texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_texte)
	ligne = PanelContainer.new()
	ligne.add_theme_stylebox_override("panel", Hud.style_panneau(0.85))
	ligne.position = Vector2(16, 64)
	ligne.add_to_group("hud_gauche")
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ligne)
	_etat = RichTextLabel.new()
	_etat.bbcode_enabled = true
	_etat.fit_content = true
	_etat.scroll_active = false
	_etat.autowrap_mode = TextServer.AUTOWRAP_OFF
	_etat.add_theme_font_size_override("normal_font_size", 16)
	_etat.add_theme_font_size_override("bold_font_size", 16)
	ligne.add_child(_etat)
	ligne.visible = false


func alerter(titre: String, texte: String) -> void:
	_titre.text = titre
	_texte.text = texte
	_reste = 3.0
	bandeau.reset_size()
	bandeau.visible = true


## Éclair d'un radar.
func flasher() -> void:
	flashs += 1
	_flash.visible = true
	_flash.modulate.a = 0.85
	var tw := create_tween()
	tw.tween_property(_flash, "modulate:a", 0.0, 0.6)
	tw.tween_callback(_flash.hide)


func titre_alerte() -> String:
	return _titre.text if bandeau.visible else ""


## Vue intérieure : la ligne passe sur deux lignes, aussi large que la fiche ; elle reste à gauche de la route et du rétroviseur.
func resserrer(oui: bool) -> void:
	var mode := TextServer.AUTOWRAP_WORD_SMART if oui else TextServer.AUTOWRAP_OFF
	if _etat.autowrap_mode == mode:
		return
	_etat.autowrap_mode = mode
	_etat.custom_minimum_size.x = 290.0 if oui else 0.0
	ligne.reset_size()


func actualiser(a: AffairePolice, dt: float) -> void:
	_t += dt
	_reste -= dt
	var flash := int(_t * 4.0) % 2 == 0
	bandeau.visible = _reste > 0.0
	_fond.bg_color = Color(0.78, 0.09, 0.09, 0.9) if flash else Color(0.09, 0.24, 0.78, 0.9)
	ligne.visible = a != null
	liseret.visible = a != null and a.vu and (a.phase == "sommation" or a.phase == "poursuite")
	if a == null:
		return
	if liseret.visible:
		var force := 0.18 + 0.05 * a.niveau
		(liseret.material as ShaderMaterial).set_shader_parameter("teinte", Color(1, 0.12, 0.12, force) if flash else Color(0.16, 0.32, 1, force))
	var texte := "[b]Police[/b]  [color=#ffd24a]%s[/color][color=#ffffff50]%s[/color]  %s" % ["★".repeat(a.niveau), "★".repeat(5 - a.niveau), a.texte_etat()]
	if _etat.text != texte:
		_etat.text = texte
		ligne.reset_size()
