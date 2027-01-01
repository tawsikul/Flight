shader_type canvas_item;
render_mode blend_mul;
// web page only: the darker corners of film.gdshader, without taking a copy of the screen
void fragment() { vec2 e = UV - 0.5; COLOR = vec4(vec3(pow(1.0 - dot(e, e) * 0.34, 0.4545)), 1.0); }
