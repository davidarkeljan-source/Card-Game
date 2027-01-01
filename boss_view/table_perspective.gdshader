shader_type canvas_item;
render_mode blend_premul_alpha;

uniform vec3 inv_r0 = vec3(1.0, 0.0, 0.0);
uniform vec3 inv_r1 = vec3(0.0, 1.0, 0.0);
uniform vec3 inv_r2 = vec3(0.0, 0.0, 1.0);
uniform vec4 crop_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 table_tint : source_color = vec4(0.0, 0.0, 0.0, 0.0);

void fragment() {
	vec3 p = vec3(UV, 1.0);
	float qz = dot(inv_r2, p);
	if (qz <= 0.0001) {
		COLOR = vec4(0.0);
	} else {
		vec2 q = vec2(dot(inv_r0, p) / qz, dot(inv_r1, p) / qz);
		if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) {
			COLOR = vec4(0.0);
		} else {
			vec2 src_uv = crop_rect.xy + q * crop_rect.zw;
			vec4 tex = texture(TEXTURE, src_uv);
			float edge = 0.003;
			float mask = smoothstep(0.0, edge, q.x)
				* smoothstep(0.0, edge, 1.0 - q.x)
				* smoothstep(0.0, edge, q.y)
				* smoothstep(0.0, edge, 1.0 - q.y);
			vec3 tinted = mix(tex.rgb, table_tint.rgb, table_tint.a);
			COLOR = vec4(tinted * mask, mask);
		}
	}
}