shader_type spatial;
// 传送门门面着色器。
//
// 关键点：用 SCREEN_UV 采样本门自己的视口纹理，而不是把整幅图平铺到 UV 上。
// 虚拟相机与主相机的投影完全一致，所以"屏幕像素 → 门内像素"是一一对应的，
// 无论从哪个角度、多近的距离看，透视都不会被拉伸；递归层（门里看门）也自动自洽。
render_mode unshaded, cull_back, shadows_disabled, depth_draw_opaque;

// 视口纹理是 sRGB 编码的，标成 source_color 让采样时转回线性空间，
// 否则门内画面会明显比门外亮一截（发白）。
uniform sampler2D portal_view : source_color, filter_linear, repeat_disable;

// 0 = 椭圆门洞, 1 = 矩形门洞
uniform int shape_mode = 0;

uniform vec4 rim_color : source_color = vec4(0.91, 0.33, 0.16, 1.0);

// 边缘光晕占半径的比例。注意：这个边缘在"门里看门"的递归层里会被放大，
// 所以不要做太粗，否则深层会变成一团橙色。
uniform float rim_width = 0.00;

// 画面轻微起伏，让门看起来是"活的"
uniform float distortion = 0.00;

// 0 = 关闭（只画光晕），1 = 正常显示门内画面
uniform float active = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = (shape_mode == 0) ? length(p) : max(abs(p.x), abs(p.y));

	// 门洞外面直接丢弃 —— 这就是"墙上的洞"
	if (d > 1.0) {
		discard;
	}

	float inner = 1.0 - clamp(rim_width, 0.001, 0.9);
	float rim = smoothstep(inner, 1.0, d);

	vec2 suv = SCREEN_UV;
	suv += distortion * vec2(
		sin(suv.y * 57.0 + TIME * 1.7),
		cos(suv.x * 47.0 - TIME * 1.1)
	) * active;

	vec3 view_color = texture(portal_view, suv).rgb;

	// 靠近边缘压暗一点，看起来是往洞里陷
	vec3 col = view_color * (1.0 - 0.22 * d * d);

	// 关闭状态：只有一圈微光
	if (active < 0.5) {
		col = rim_color.rgb * 0.10;
	}

	// 边缘光
	col = mix(col, rim_color.rgb, rim * 0.85);

	ALBEDO = col;
}
