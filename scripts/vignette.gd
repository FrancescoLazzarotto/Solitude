extends CanvasLayer
## Vignettatura: bordi dello schermo leggermente piu' scuri, per portare l'occhio sul robot.
## Un solo rettangolo con shader; si spegne con `enabled = false` e non intercetta il mouse.

const SHADER := """
shader_type canvas_item;
uniform float strength = 0.55;
uniform float radius = 0.62;
void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(1.0, 0.8);
	float v = smoothstep(radius * 0.5, radius * 1.15, length(d));
	COLOR = vec4(0.0, 0.01, 0.03, v * strength);
}
"""

const Settings := preload("res://scripts/settings.gd")

var rect: ColorRect


func _ready() -> void:
	layer = 3   # sotto l'interfaccia (HUD a 5), sopra il mondo
	rect = ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	add_child(rect)


func set_enabled(on: bool) -> void:
	visible = on


func _process(_delta: float) -> void:
	visible = bool(Settings.get_value("vignette"))   # opzione (Opzioni > Vignettatura)
