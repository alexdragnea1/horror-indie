shader_type spatial;
// O rază de laser din club: se adună peste ce e în spate, nu o acoperă ceața, „granulată” de fumul prin care trece.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec4 culoare : source_color = vec4(0.15, 1.0, 0.45, 1.0);

void fragment() {
	float fum = 0.6 + 0.4 * sin(UV.y * 90.0 - TIME * 3.0) * sin(UV.y * 37.0 + TIME * 1.3);
	ALBEDO = culoare.rgb * fum * 0.8;
}
