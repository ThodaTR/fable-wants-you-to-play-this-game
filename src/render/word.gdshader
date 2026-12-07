shader_type canvas_item;
// MSDF glyphs drawn as a thin ink ring (hollow) that fills with ink (lived).
// fill: 0 = ring only, 1 = solid. ink_cut: local y; only pixels below it are fillable
// (default far above everything, so the whole word is fillable).
// ring_half_px is the ring half-width in screen pixels; keep it at or under 0.9.

uniform vec4 ink_color : source_color = vec4(0.106, 0.125, 0.188, 1.0);
// Below 1 lifts the anti-aliased edge of the ring so the outline reads as ink from afar.
uniform float ring_gamma = 0.7;
// The fonts' MSDF pixel range (assets/fonts/*.ttf.import msdf_pixel_range).
uniform float msdf_pixel_range = 10.0;
instance uniform float ring_half_px = 0.65;
instance uniform float fill : hint_range(0.0, 1.0) = 0.0;
instance uniform float ink_cut = -100000.0;

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

float median3(vec3 v) {
	return max(min(v.r, v.g), min(max(v.r, v.g), v.b));
}

void fragment() {
	float m = median3(texture(TEXTURE, UV).rgb);
	// Screen pixels per unit of the field, from the texture's own scale (msdfgen's formula).
	// Taking it from the field's slope instead lost thin stems when zoomed out: across a stem
	// thinner than two pixels the slope cancels and the ring vanished ("merdiven" -> "merdiver").
	vec2 unit_range = vec2(msdf_pixel_range) / vec2(textureSize(TEXTURE, 0));
	float screen_px_range = max(0.5 * dot(unit_range, vec2(1.0) / fwidth(UV)), 1.0);
	float sd = screen_px_range * (m - 0.5); // signed distance in screen pixels, + inside
	float ring = pow(clamp(ring_half_px + 0.5 - abs(sd), 0.0, 1.0), ring_gamma);
	float inside = clamp(sd + 0.5, 0.0, 1.0);
	float band = clamp(local_pos.y - ink_cut + 0.5, 0.0, 1.0);
	float a = max(ring, inside * fill * band);
	COLOR = vec4(ink_color.rgb, ink_color.a * a * COLOR.a);
}
