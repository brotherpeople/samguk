shader_type canvas_item;

// Darkens the screen by `steps` brightness levels. A pixel that is already dark keeps its base colour
// and goes further down from its own level.

const float LEVELS[4] = float[](1.0, 0.7, 0.4, 0.0);  // Fx.LEVELS

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec3 mix_colors[16];
uniform int steps = 0;

void fragment() {
	vec3 source = texture(screen, SCREEN_UV).rgb;
	vec3 base = mix_colors[0];
	int level = 0;
	float best_distance = distance(source, base);
	// The nearest of the 16 colours at the three visible levels; a tie goes to the brighter one.
	for (int k = 0; k < 3; k++) {
		for (int i = 0; i < 16; i++) {
			float d = distance(source, mix_colors[i] * LEVELS[k]);
			if (d < best_distance) {
				base = mix_colors[i];
				level = k;
				best_distance = d;
			}
		}
	}
	COLOR = vec4(base * LEVELS[min(level + steps, 3)], 1.0);
}
