shader_type canvas_item;

// Darkens the screen by `level`, keeping every pixel on the palette scaled by the same factor.

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec3 mix_colors[16];
uniform float level = 1.0;

void fragment() {
	vec3 source = texture(screen, SCREEN_UV).rgb;
	vec3 best = mix_colors[0];
	float best_distance = distance(source, best);
	for (int i = 1; i < 16; i++) {
		float d = distance(source, mix_colors[i]);
		if (d < best_distance) {
			best = mix_colors[i];
			best_distance = d;
		}
	}
	// Same nearest colour as snapping source * level to the scaled palette.
	COLOR = vec4(best * level, 1.0);
}
