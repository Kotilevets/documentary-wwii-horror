class_name Surfaces
extends RefCounted
## Textured surfaces by the names the levels use ("logs", "ground",
## "plaster"...): StandardMaterial3D files in assets/materials/, made by
## tools/gen_textures.py from procedural textures (own work, see
## docs/ASSETS_AND_REFS.md). World-space triplanar mapping: CSG blocks
## need no UVs and neighbouring blocks have no seams. Grey only - the
## colour rule stays with the post-process and ColorMask.

const DIR := "res://assets/materials/"
const PBR := "res://assets/textures/pbr/"
static var _overrides := {}


## The material for `name`, or null when the surface has no texture
## (wire, rope, paper: they stay flat colours).
static func material(name: String) -> StandardMaterial3D:
	var path := DIR + name + ".tres"
	if not ResourceLoader.exists(path):
		return null
	var original := load(path) as StandardMaterial3D
	return with_maps(original)


## The same library backs generated layouts and Act I's authored CSG.
## Duplicate only when a new set is present. Never tint or edit the shared
## generated material. Its UV projection and scale still belong to the level.
static func with_maps(original: StandardMaterial3D) -> StandardMaterial3D:
	if original == null or original.resource_path.get_base_dir() != DIR.trim_suffix("/"):
		return original
	var surface := original.resource_path.get_file().get_basename()
	if _overrides.has(surface):
		return _overrides[surface]
	var folder := PBR + surface + "/"
	var albedo := _texture(folder + "albedo.png")
	if albedo == null:
		return original
	var result := mapped(original, albedo, _texture(folder + "normal.png"), _texture(folder + "orm.png"))
	_overrides[surface] = result
	return result


static func _texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path, "Texture2D"):
		return load(path) as Texture2D
	return null


static func mapped(original: StandardMaterial3D, albedo: Texture2D, normal: Texture2D,
		orm: Texture2D) -> StandardMaterial3D:
	var mat := original.duplicate() as StandardMaterial3D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_texture = albedo
	# Do not leave the procedural height pattern over unrelated new art.
	mat.normal_enabled = normal != null
	mat.normal_texture = normal
	if orm != null:
		mat.ao_enabled = true
		mat.ao_texture = orm
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.roughness = 1.0
		mat.roughness_texture = orm
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.metallic = 1.0
		mat.metallic_texture = orm
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	return mat
