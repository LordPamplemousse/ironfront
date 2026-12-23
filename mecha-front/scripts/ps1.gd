class_name PS1
## Outils « look PS1 » : shader (vertex snapping, textures affines,
## éclairage Gouraud par sommet, brouillard, tramage 15 bits) et
## construction de pièces low-poly.

const SHADER_CODE := """
shader_type spatial;
render_mode cull_back, depth_draw_opaque, specular_disabled, ambient_light_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform float uv_scale = 1.0;
uniform float emission = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec2 snap_res = vec2(240.0, 135.0);
// Décor : UV calculés depuis la position dans le monde (densité de texture
// constante, plus d'étirement sur les grands blocs) et déformation affine dosée.
uniform float world_uv = 0.0;
uniform float affine = 1.0;
uniform vec3 fog_color : source_color = vec3(0.025, 0.05, 0.11);
uniform float fog_near = 18.0;
uniform float fog_far = 130.0;
// part de lumière qui reste dans l'ombre portée (les néons n'ont pas d'ombre)
uniform float shadow_floor = 0.42;

varying vec3 affine_uv;
varying vec2 persp_uv;
varying vec3 light_col;
varying float fog_k;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Vertex snapping : les sommets « tremblent » sur une grille basse résolution.
	// (pas dans la carte d'ombres : projection orthographique du soleil)
	if (PROJECTION_MATRIX[3][3] < 0.5) {
		clip.xyz /= clip.w;
		clip.xy = floor(clip.xy * snap_res + 0.5) / snap_res;
		clip.xyz *= clip.w;
	}
	POSITION = clip;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 base_uv = UV * uv_scale;
	if (world_uv > 0.0) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 an = abs(n);
		if (an.y >= an.x && an.y >= an.z) base_uv = wp.xz;
		else if (an.x >= an.z) base_uv = vec2(wp.z, -wp.y);
		else base_uv = vec2(wp.x, -wp.y);
		base_uv *= world_uv;
	}
	// Textures affines (pas de correction de perspective, comme la PS1).
	affine_uv = vec3(base_uv * clip.w, clip.w);
	persp_uv = base_uv;
	// Éclairage Gouraud par sommet.
	vec3 sun = normalize(vec3(0.45, 0.8, 0.35));
	float d = max(dot(n, sun), 0.0);
	float rim = max(dot(n, normalize(vec3(-0.6, 0.2, -0.7))), 0.0);
	float rim2 = max(dot(n, normalize(vec3(0.7, 0.1, -0.6))), 0.0);
	light_col = vec3(0.2, 0.25, 0.4) + vec3(0.86, 0.9, 1.0) * d * 0.8 + vec3(0.2, 0.55, 1.0) * rim * 0.65 + vec3(0.6, 0.2, 0.9) * rim2 * 0.25;
	light_col = mix(light_col, vec3(1.0), clamp(emission, 0.0, 1.0));
	float dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	fog_k = clamp((dist - fog_near) / (fog_far - fog_near), 0.0, 1.0);
}

float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[i] / 16.0 - 0.5;
}

void fragment() {
	vec2 uv = mix(persp_uv, affine_uv.xy / affine_uv.z, affine);
	vec4 tx = texture(tex, uv);
	// alpha de la texture = peinture : là où elle est écaillée, le métal nu apparaît
	vec3 base = mix(tx.rgb * vec3(0.62, 0.6, 0.58), tx.rgb * albedo.rgb, tx.a);
	vec3 c = base * light_col;
	c += albedo.rgb * max(emission - 1.0, 0.0);
	c = mix(c, fog_color, fog_k);
	c = mix(c, flash_color.rgb, flash_color.a);
	// Couleurs 15 bits + tramage ordonné.
	c += bayer(FRAGCOORD.xy) / 31.0;
	c = floor(clamp(c, 0.0, 1.0) * 31.0 + 0.5) / 31.0;
	ALBEDO = c;
}

// L'éclairage reste calculé par sommet (Gouraud PS1) : le soleil n'apporte
// que son ombre portée, les lampes ajoutent leur halo coloré.
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float sm = emission > 0.5 ? 1.0 : shadow_floor;
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(mix(sm, 1.0, ATTENUATION)));
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.08;
	}
}
"""

const FX_SHADER_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec2 snap_res = vec2(240.0, 135.0);
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	clip.xyz /= clip.w;
	clip.xy = floor(clip.xy * snap_res + 0.5) / snap_res;
	clip.xyz *= clip.w;
	POSITION = clip;
}
void fragment() {
	ALBEDO = albedo.rgb * albedo.a;
}
"""

const HOLO_SHADER_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 albedo : source_color = vec4(0.2, 0.8, 1.0, 1.0);
uniform float seed = 0.0;
uniform float speed = 1.5;
uniform vec2 cells = vec2(14.0, 22.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 g = floor(UV * cells);
	float row_t = floor(TIME * speed + h(vec2(g.y, seed)) * 8.0);
	float on = step(0.58, h(g + vec2(row_t * 3.1, seed)));
	// petites cases de glyphes, pas des pavés pleins
	vec2 f = fract(UV * cells);
	on *= step(0.15, f.x) * step(f.x, 0.85) * step(0.2, f.y) * step(f.y, 0.8);
	float scan = 0.6 + 0.4 * sin(UV.y * 160.0 - TIME * 7.0);
	float edge = max(max(step(UV.x, 0.025), step(0.975, UV.x)), max(step(UV.y, 0.015), step(0.985, UV.y)));
	float band = smoothstep(0.0, 0.04, abs(fract(UV.y - TIME * 0.25) - 0.5)) ;
	float flick = 0.8 + 0.2 * step(0.9, h(vec2(floor(TIME * 14.0), seed)));
	vec3 c = albedo.rgb * (on * 0.5 * scan * (1.5 - band * 0.6) + edge * 0.85 + 0.04) * flick * albedo.a;
	ALBEDO = c;
}
"""

static var _holo_shader: Shader


static func holo_material(col: Color, seed := 0.0, cells := Vector2(14, 22)) -> ShaderMaterial:
	if _holo_shader == null:
		_holo_shader = Shader.new()
		_holo_shader.code = HOLO_SHADER_CODE
	var m := ShaderMaterial.new()
	m.shader = _holo_shader
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("seed", seed)
	m.set_shader_parameter("cells", cells)
	return m


static var _shader: Shader
static var _fx_shader: Shader
static var _textures := {}


static func shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	return _shader


static func fx_shader() -> Shader:
	if _fx_shader == null:
		_fx_shader = Shader.new()
		_fx_shader.code = FX_SHADER_CODE
	return _fx_shader


## Petites textures 16x16 générées à la volée, filtrées au plus proche.
## « plate » / « plate:NN » / « joint » : textures 64x64 « peintes à la main »
## (peinture militaire écaillée, rayures, rouille, salissures, numéro de série).
static func texture(kind: String) -> Texture2D:
	if _textures.has(kind):
		return _textures[kind]
	if kind.begins_with("plate") or kind == "joint" or kind == "burnt":
		var tx := ImageTexture.create_from_image(_worn(kind))
		_textures[kind] = tx
		return tx
	if kind == "concrete":
		var cx := ImageTexture.create_from_image(_concrete())
		_textures[kind] = cx
		return cx
	var s := 16
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	for y in s:
		for x in s:
			var v := 1.0
			match kind:
				"metal":
					v = 0.82 + rng.randf() * 0.12
					if x == 0 or y == 0:
						v = 0.6
					if (x == 3 or x == 12) and (y == 3 or y == 12):
						v = 1.0
				"panel":
					v = 0.8 + rng.randf() * 0.1
					if x == 0 or y == 0 or x == 8:
						v = 0.55
					if y > 11 and (x + y) % 4 < 2:
						v = 0.68
				"flesh":
					var n := sin(x * 0.9 + rng.randf()) * cos(y * 0.7) * 0.15
					v = 0.78 + n + rng.randf() * 0.1
					if (x * 7 + y * 3) % 11 == 0:
						v = 0.55
				"floor":
					v = 0.75 + rng.randf() * 0.1
					if x == 0 or y == 0:
						v = 0.45
					if x == 15 or y == 15:
						v = 0.95
					if (x > 5 and x < 10) and (y > 5 and y < 10):
						v -= 0.08
				"concrete":
					v = 0.7 + rng.randf() * 0.25
					if rng.randf() < 0.06:
						v = 0.45
				"hazard":
					v = 1.0 if ((x + y) / 4) % 2 == 0 else 0.2
				_:
					v = 1.0
			img.set_pixel(x, y, Color(v, v, v))
	var t := ImageTexture.create_from_image(img)
	_textures[kind] = t
	return t


static func material(col: Color, tex_kind := "metal", emission := 0.0, uv_scale := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader()
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("tex", texture(tex_kind))
	m.set_shader_parameter("emission", emission)
	m.set_shader_parameter("uv_scale", uv_scale)
	return m


static func fx_material(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = fx_shader()
	m.set_shader_parameter("albedo", col)
	return m


## Ajoute une pièce (boîte, cylindre, sphère, prisme) à un nœud parent.
static func part(parent: Node3D, kind: String, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh: PrimitiveMesh
	match kind:
		"box":
			var b := BoxMesh.new()
			b.size = size
			mesh = b
		"cyl":
			var c := CylinderMesh.new()
			c.top_radius = size.x
			c.bottom_radius = size.z if size.z > 0.0 else size.x
			c.height = size.y
			c.radial_segments = 7
			c.rings = 1
			mesh = c
		"sphere":
			var sp := SphereMesh.new()
			sp.radius = size.x
			sp.height = size.y
			sp.radial_segments = 8
			sp.rings = 5
			mesh = sp
		"prism":
			var p := PrismMesh.new()
			p.size = size
			mesh = p
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	# seules les pièces pleines projettent une ombre (pas les effets ni les néons)
	var solid := mat is ShaderMaterial and (mat as ShaderMaterial).shader == _shader and float((mat as ShaderMaterial).get_shader_parameter("emission")) < 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if solid else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


const DIGITS := ["111101101101111", "010110010010111", "111001111100111", "111001111001111", "101101111001001",
	"111100111001111", "111100111101111", "111001010010010", "111101111101111", "111101111001111"]


## Texture de blindage usé 64x64 : plaques, rivets, écaillures (alpha = 0 :
## métal nu), rayures, coulures de crasse, rouille, numéro au pochoir.
static func _worn(kind: String) -> Image:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + 7
	var joint := kind == "joint"
	var burnt := kind == "burnt"
	for y in s:
		for x in s:
			var v := 0.84 + rng.randf() * 0.08
			var a := 1.0
			var r := 1.0
			var g := 1.0
			var b := 1.0
			if joint:
				v = 0.5 + rng.randf() * 0.08
				if y % 8 < 2:
					v = 0.32 # rainures
				if y % 8 == 2:
					v = 0.72 # arête usée
			else:
				# joints de plaques et ligne d'ombre
				if x % 32 == 0 or y % 32 == 0:
					v = 0.42
				elif x % 32 == 1 or y % 32 == 1:
					v = 0.95
				# rivets aux coins des plaques
				var px := x % 32
				var py := y % 32
				if (px == 4 or px == 28) and (py == 4 or py == 28):
					v = 1.0
				elif (px == 5 or px == 29) and (py == 5 or py == 29):
					v = 0.45
				# crasse qui coule vers le bas de chaque plaque
				v -= float(py) / 32.0 * 0.12
			img.set_pixel(x, y, Color(v * r, v * g, v * b, a))
	if not joint:
		# écaillures : taches de métal nu sur les arêtes et au hasard
		for i in 26:
			var cx := rng.randi_range(0, s - 1)
			var cy := rng.randi_range(0, s - 1)
			if rng.randf() < 0.6:
				cx = (cx / 32) * 32 + (rng.randi_range(0, 3) if rng.randf() < 0.5 else rng.randi_range(28, 31))
			var rad := rng.randi_range(1, 3)
			for yy in range(cy - rad, cy + rad + 1):
				for xx in range(cx - rad, cx + rad + 1):
					if xx < 0 or yy < 0 or xx >= s or yy >= s:
						continue
					if Vector2(xx - cx, yy - cy).length() + rng.randf() * 1.2 < rad + 0.3:
						var m := 0.75 + rng.randf() * 0.2
						img.set_pixel(xx, yy, Color(m, m, m * 1.02, 0.0))
		# rayures
		for i in 10:
			var x0 := rng.randi_range(0, s - 1)
			var y0 := rng.randi_range(0, s - 1)
			var dx := rng.randf_range(-1.0, 1.0)
			var ln := rng.randi_range(4, 12)
			for k in ln:
				var xx := int(x0 + dx * k)
				var yy := y0 + k
				if xx >= 0 and xx < s and yy < s:
					img.set_pixel(xx, yy, Color(0.9, 0.9, 0.92, 0.0))
		# rouille (brun, peinture absente)
		for i in 6:
			var cx := rng.randi_range(0, s - 1)
			var cy := rng.randi_range(0, s - 1)
			for k in 12:
				var xx := clampi(cx + rng.randi_range(-2, 2), 0, s - 1)
				var yy := clampi(cy + k / 2 + rng.randi_range(0, 1), 0, s - 1)
				img.set_pixel(xx, yy, Color(0.55, 0.3, 0.16, 0.0))
	if burnt:
		for y in s:
			for x in s:
				var c := img.get_pixel(x, y)
				var k := 0.35 + 0.4 * absf(sin(x * 0.21 + y * 0.13))
				img.set_pixel(x, y, Color(c.r * k, c.g * k, c.b * k, c.a))
	# numéro de série au pochoir (« plate:07 »)
	if kind.begins_with("plate:"):
		var num := kind.substr(6)
		var ox := 36
		for ci in num.length():
			var dgt := int(num[ci])
			var pat: String = DIGITS[clampi(dgt, 0, 9)]
			for py in 5:
				for px in 3:
					if pat[py * 3 + px] == "1":
						for sy in 2:
							for sx in 2:
								img.set_pixel(ox + ci * 8 + px * 2 + sx, 8 + py * 2 + sy, Color(0.92, 0.9, 0.82, 0.0))
		# bande d'avertissement sous le numéro
		for x in range(36, 58):
			for y in range(21, 24):
				var on := ((x + y) / 2) % 2 == 0
				img.set_pixel(x, y, Color(0.95, 0.75, 0.1, 0.0) if on else Color(0.1, 0.1, 0.1, 0.0))
	return img


## Béton banché 32x32 : deux panneaux de coffrage par côté, trous de banches,
## grain doux et coulures sous les joints (une tuile = environ 4,5 m en jeu).
static func _concrete() -> Image:
	var s := 32
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4041
	var blot := []
	for i in 6:
		blot.append([rng.randi_range(0, s - 1), rng.randi_range(0, s - 1), rng.randf_range(2.0, 6.0), rng.randf_range(-0.07, 0.05)])
	var streak := []
	for x in s:
		streak.append(rng.randf() < 0.18)
	for y in s:
		for x in s:
			var v := 0.74 + rng.randf() * 0.05
			# taches douces (béton coulé en plusieurs fois)
			for b in blot:
				var dx: float = minf(absf(x - b[0]), s - absf(x - b[0]))
				var dy: float = minf(absf(y - b[1]), s - absf(y - b[1]))
				var dd := sqrt(dx * dx + dy * dy)
				if dd < float(b[2]):
					v += float(b[3]) * (1.0 - dd / float(b[2]))
			# coulures verticales qui partent des joints horizontaux
			if streak[x] and (y % 16) < 9:
				v -= 0.05 * (1.0 - float(y % 16) / 9.0)
			# joints de coffrage
			if x % 16 == 0 or y % 16 == 0:
				v = 0.56
			elif x % 16 == 1 or y % 16 == 1:
				v += 0.05
			# trous de banches
			if (x % 16 == 4 or x % 16 == 12) and (y % 16 == 4 or y % 16 == 12):
				v = 0.42
			img.set_pixel(x, y, Color(v, v, v))
	return img

