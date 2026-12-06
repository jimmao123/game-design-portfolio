// 白盒网格材质：世界坐标三向投影，0.5 m 主格 + 很淡的 0.125 m 细格（对照参考视频的原型网格）。
// stripes = 1 时为黄黑斜纹（供电卷帘 / 升降机 / 警示带）。
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.76, 0.38, 0.23, 1.0);
uniform vec4 line_color : source_color = vec4(0.9, 0.85, 0.8, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.06, 0.06, 0.06, 1.0);
uniform float stripes = 0.0;
uniform float major = 0.5;
uniform float minor = 0.125;
// 0 = 纯色（物品、道具、门），>0 = 网格强度（只给墙、地、天花板）。F4 在 淡 / 关 / 强 之间切换
uniform float grid = 0.0;
// 墙面分区：0 素墙（员工区） 1 老馆（墙裙、腰线、檐线） 2 新馆（竖向分缝、腰线） 3 地下（深色墙裙、管线标色带）
uniform float zone = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float grid_line(vec2 p, float spacing, float width) {
	vec2 g = abs(fract(p / spacing - 0.5) - 0.5) * spacing;
	vec2 fw = max(fwidth(p), vec2(1e-4));
	vec2 l = 1.0 - smoothstep(vec2(width), vec2(width) + fw * 1.5, g);
	return max(l.x, l.y);
}

void fragment() {
	vec3 n = abs(wnrm);
	vec2 p = n.y > 0.5 ? wpos.xz : (n.x > n.z ? wpos.zy : wpos.xy);
	if (n.y < 0.5) {
		float rr = length(wpos.xz);
		if (rr > 8.6 && rr < 9.4 && abs(dot(normalize(wnrm.xz + vec2(1e-5)), wpos.xz / rr)) > 0.97) {
			p = vec2(atan(wpos.z, wpos.x) * 9.0, wpos.y);
		}
	}
	vec3 col = base_color.rgb;
	if (stripes > 0.5) {
		float s = step(0.5, fract((p.x + p.y) * 2.5));
		col = mix(base_color.rgb, stripe_color.rgb, s);
		ALBEDO = col;
	} else {
		float big = grid_line(p, major, 0.007);
		float small = grid_line(p, minor, 0.003) * 0.06;
		// 天花板（法线朝下）网格减淡，免得抢眼
		float g = grid * (wnrm.y < -0.5 ? 0.35 : 1.0);
		if (zone > 0.5 && n.y < 0.5 && grid > 0.0) {
			float base = wpos.y < -0.7 ? (wpos.x > 12.5 || wpos.z > 5.9 && wpos.x > 11.9 ? -5.04 : -4.5) : (wpos.y < 4.97 ? 0.0 : 5.0);
			float h = wpos.y - base;
			if (zone < 1.5) {
				if (h < 1.05) {          // 墙裙：竖向木板
					float b = abs(fract(p.x / 0.5) - 0.5) * 0.5;
					col = base_color.rgb * 0.5;
					col = mix(col, col * 0.55, smoothstep(0.235, 0.245, b));
					big *= 0.25; small = 0.0;
				}
				if (h < 0.18) col = base_color.rgb * 0.34;
				if (h > 1.05 && h < 1.14) { col = base_color.rgb * 0.32 + vec3(0.05, 0.035, 0.02); big = 0.0; }
				if (h > 4.45 && h < 4.75) { col = base_color.rgb * 0.45; big = 0.0; }
				if (h > 3.3 && h < 3.36 && wpos.y < 4.97) { col = base_color.rgb * 0.6; big = 0.0; }
			} else if (zone < 2.5) {
				float b2 = abs(fract(p.x / 2.0) - 0.5) * 2.0;
				if (b2 > 0.965) { col = base_color.rgb * 0.45; big = 0.0; }
				big *= 0.55;
				if (h < 0.12) col = base_color.rgb * 0.4;
				if (h > 0.92 && h < 1.0) { col = base_color.rgb * 0.55; big = 0.0; }
				if (h > 2.6 && h < 2.66) { col = base_color.rgb * 0.6; big = 0.0; }
			} else {
				if (h < 1.25) { col = base_color.rgb * 0.55; big *= 0.5; }
				if (h > 1.25 && h < 1.33) { col = vec3(0.16, 0.13, 0.05); big = 0.0; }
				if (h < 0.1) col = base_color.rgb * 0.3;
			}
		}
		ALBEDO = mix(col, line_color.rgb, max(big, small) * g);
	}
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
