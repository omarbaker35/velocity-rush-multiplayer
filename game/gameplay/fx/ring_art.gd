class_name RingArt
extends RefCounted
## Procedurally generated golden-ring art shared by gameplay, HUD and UI (one texture, one material).

const GOLD_DARK := Color("#A86A00")
const GOLD := Color("#FFD700")
const GOLD_LIGHT := Color("#FFF6B0")

static var _texture: Texture2D
static var _material: ShaderMaterial
static var _soft_dot: Texture2D

static func texture() -> Texture2D:
	if _texture == null:
		_texture = ImageTexture.create_from_image(make_ring_image(48, 0.92, 0.6))
	return _texture

## Metallic ring: radial bevel shading + a light from the upper-left.
static func make_ring_image(size: int, outer_frac: float, inner_frac: float) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	var r_out := size * 0.5 * outer_frac
	var r_in := size * 0.5 * inner_frac
	var light := Vector2(-0.6, -0.8).normalized()
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5) - c
			var d := p.length()
			var a := clampf(r_out - d + 0.5, 0.0, 1.0) * clampf(d - r_in + 0.5, 0.0, 1.0)
			if a <= 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var band := (d - r_in) / (r_out - r_in) # 0 inner edge → 1 outer edge
			var bevel := sin(band * PI) # rounded tube profile
			var dir := p / maxf(d, 0.001)
			var facing_light := dir.dot(light) * (1.0 - band * 2.0) # inner edge lit opposite to outer
			var shade := clampf(0.45 + bevel * 0.35 + facing_light * 0.35, 0.0, 1.0)
			var col: Color
			if shade < 0.5:
				col = GOLD_DARK.lerp(GOLD, shade * 2.0)
			else:
				col = GOLD.lerp(GOLD_LIGHT, (shade - 0.5) * 2.0)
			col.a = a
			img.set_pixel(x, y, col)
	return img

static func spin_material() -> ShaderMaterial:
	if _material == null:
		var sh := Shader.new()
		sh.code = """
shader_type canvas_item;
uniform float speed = 3.2;
varying float edge;
void vertex() {
	float ph = MODEL_MATRIX[3].x * 0.004;
	float s = cos(TIME * speed + ph);
	edge = 1.0 - abs(s);
	VERTEX.x *= max(abs(s), 0.14);
}
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	c.rgb += vec3(1.0, 0.95, 0.6) * edge * 0.35;
	COLOR = c;
}
"""
		_material = ShaderMaterial.new()
		_material.shader = sh
	return _material

## Small radial gradient used for glows and particles.
static func soft_dot() -> Texture2D:
	if _soft_dot == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_soft_dot = t
	return _soft_dot
