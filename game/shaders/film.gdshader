shader_type canvas_item;
// The last touches on the finished picture, as the browser game's film pass does after its film curve (makeFilm in gfx.js):
// darker corners, a little richer colour, cool shade and warm light, and a soft S.
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
void fragment() {
	vec3 s = texture(screen, SCREEN_UV).rgb;
	vec3 c = mix(s / 12.92, pow((s + 0.055) / 1.055, vec3(2.4)), step(0.04045, s));
	vec2 e = SCREEN_UV - 0.5; c *= 1.0 - dot(e, e) * 0.34;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722)); c = mix(vec3(l), c, 1.12);                                   // a little richer
	c = mix(c * vec3(0.975, 0.995, 1.035), c * vec3(1.03, 1.004, 0.965), smoothstep(0.15, 0.75, l));               // cool shade, warm light
	c = clamp(c, 0.0, 1.0); c = mix(c, c * c * (3.0 - 2.0 * c), 0.12);
	c = mix(12.92 * c, 1.055 * pow(max(c, vec3(0.0031308)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
	COLOR = vec4(c, 1.0);
}
