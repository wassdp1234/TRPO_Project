extends RefCounted

# Shared padded textures preserve the original sprite pivot and collision scale.
static var textures: Dictionary = {}
const PADDING := 18

static func padded_texture(source: Texture2D) -> Texture2D:
	var key := source.resource_path
	if textures.has(key):
		return textures[key]
	var ink := source.get_image()
	if ink.is_compressed():
		ink.decompress()
	ink.convert(Image.FORMAT_RGBA8)
	var padded := Image.create_empty(ink.get_width() + PADDING * 2,
		ink.get_height() + PADDING * 2, false, Image.FORMAT_RGBA8)
	padded.blit_rect(ink, Rect2i(Vector2i.ZERO, ink.get_size()), Vector2i.ONE * PADDING)
	padded.generate_mipmaps()
	var result := ImageTexture.create_from_image(padded)
	textures[key] = result
	return result

static func apply_to(sprite: Sprite2D) -> void:
	sprite.texture = padded_texture(sprite.texture)
	sprite.material = preload("res://art/paper_prop.tres")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
