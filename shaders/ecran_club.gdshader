shader_type spatial;
// Peretele de LED din spatele DJ-ului (club.tscn): pixeli mari, modele simple de techno care merg pe bătaia muzicii.
// `bataie` = MuzicaClub.bataie(), `mod_ecran` = ce desen (lumini_club.gd îl schimbă la 16 bătăi), 9 = coroana lui King.
render_mode unshaded, fog_disabled, shadows_disabled;

uniform float bataie = 0.0;
uniform int mod_ecran = 0;
uniform vec3 culoare : source_color = vec3(1.0, 0.1, 0.08);
uniform float putere = 1.0;
const vec2 PIXELI = vec2(64.0, 32.0);

float zar(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float coroana(vec2 p) {
	// p în -1..1 (x), -0.5..0.5 (y)
	float jos = step(-0.3, p.y) * step(p.y, -0.16) * step(abs(p.x), 0.42);
	float varf = 0.32 - 0.34 * abs(fract(p.x * 1.19 + 0.5) * 2.0 - 1.0);
	float corp = step(-0.12, p.y) * step(p.y, varf) * step(abs(p.x), 0.42);
	return max(jos, corp);
}

void fragment() {
	vec2 celula = floor(UV * PIXELI);
	vec2 uv = (celula + 0.5) / PIXELI;
	vec2 c = vec2((uv.x - 0.5) * 2.0, 0.5 - uv.y);
	float faza = fract(bataie);
	float puls = pow(1.0 - faza, 2.0);
	float nr = floor(bataie);
	float v = 0.0;
	if (mod_ecran == 0) {  // inele care ies din mijloc, unul pe bătaie
		float d = length(c * vec2(1.0, 1.0));
		v = smoothstep(0.1, 0.0, abs(d - faza * 1.3)) + smoothstep(0.06, 0.0, abs(d - faza * 1.3 - 0.35)) * 0.5;
	} else if (mod_ecran == 1) {  // coloane, ca un egalizator
		float h = zar(vec2(floor(uv.x * 16.0), nr)) * (0.35 + 0.65 * puls);
		v = step(1.0 - uv.y, h) * (0.5 + 0.5 * step(fract(uv.x * 16.0), 0.8));
	} else if (mod_ecran == 2) {  // dungi care fug în lături
		v = step(0.72, fract(uv.x * 6.0 * sign(c.x) - bataie * 0.5)) * (0.4 + 0.6 * puls);
	} else if (mod_ecran == 3) {  // tablă de șah care se inversează
		vec2 k = floor(uv * vec2(8.0, 4.0));
		v = mod(k.x + k.y + nr, 2.0) * puls;
	} else if (mod_ecran == 9) {  // coroana lui King
		v = coroana(c * (1.15 - 0.12 * puls)) * (0.55 + 0.45 * puls);
		v += 0.12 * step(0.9, zar(celula + nr));
	} else {  // ochi
		float pleoapa = 0.36 * (0.25 + 0.75 * smoothstep(0.0, 0.2, faza)) * (1.0 - c.x * c.x * 1.6);
		v = step(abs(abs(c.y) - max(pleoapa, 0.0)), 0.03) * step(abs(c.x), 0.8);
		v = max(v, step(length(c), 0.13) * step(abs(c.y), pleoapa));
	}
	// golurile dintre LED-uri
	vec2 in_celula = abs(fract(UV * PIXELI) - 0.5);
	float led = step(max(in_celula.x, in_celula.y), 0.4);
	ALBEDO = mix(culoare, vec3(1.0), clamp(v - 0.75, 0.0, 0.5)) * v * led * putere + culoare * 0.012;
}
