shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;
// a lit picture or board on a wall inside
uniform sampler2D u_page : source_color, filter_linear_mipmap;
void fragment() { ALBEDO = texture(u_page, UV).rgb * 0.9; }
