extends RefCounted

## Even pixel edges for pictures drawn at a size that is not a whole number of screen pixels
## (DEC-381). Characters and monsters are drawn at 0.84, so one art pixel covers 1.68 screen px in a
## window and 2.52 in 1080p full screen. Nearest sampling makes some columns 1 px wide and others 2:
## faces and outlines look uneven and shimmer while walking. This shader keeps every art pixel flat
## and only blends the one screen pixel that lies on the seam between two of them.

const CODE := "shader_type canvas_item;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec2 size = vec2(textureSize(TEXTURE, 0));
	vec2 at = UV * size;
	vec2 width = max(fwidth(at), vec2(0.0001));
	vec2 seam = floor(at + 0.5);
	vec2 texel = seam + clamp((at - seam) / width, -0.5, 0.5);
	COLOR = texture(TEXTURE, texel / size) * tint;
}"

static var _material: ShaderMaterial

## One material shared by every picture, so they still draw in batches.
static func material() -> ShaderMaterial:
	if _material == null:
		var shader := Shader.new()
		shader.code = CODE
		_material = ShaderMaterial.new()
		_material.shader = shader
	return _material

static func apply(picture: CanvasItem) -> void:
	picture.material = material()
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # the seam blend needs it
