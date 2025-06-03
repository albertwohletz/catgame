// This is Godot's Shader Language (GDScript), which is very similar to GLSL.
shader_type canvas_item;

// The "dissolve_amount" is a value from 0.0 (fully visible) to 1.0 (fully invisible).
// We'll animate this value from GDScript. The "uniform" keyword makes it available in the Inspector.
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;

// The "edge_thickness" controls how thick the glowing border of the dissolve effect is.
uniform float edge_thickness : hint_range(0.0, 0.5) = 0.1;

// "edge_color" is the color of the glowing edge. A bright cyan or white works well.
uniform vec4 edge_color : source_color = vec4(0.5, 1.0, 1.0, 1.0);

// A noise texture is used to create the jagged, irregular pattern of the dissolve edge.
// You'll need to create a NoiseTexture2D for this in the Inspector.
uniform sampler2D noise_texture;

void fragment() {
    // Get the original color of the pixel from the sprite's texture.
    vec4 original_color = texture(TEXTURE, UV);

    // Read the noise value at the current UV coordinate. We only need one channel (e.g., red).
    float noise_value = texture(noise_texture, UV).r;

    // <<< CHANGE: We remap the dissolve_amount to cover the full range from off-screen to fully dissolved.
    float total_span = 1.0 + edge_thickness + 0.1; // The 1.0 of the sprite, plus the edge and noise influence
    float start_point = -edge_thickness - 0.1; // Start with the effect completely above the sprite

    // <<< CHANGE: The threshold now moves across this entire new range.
    float dissolve_threshold = start_point + (dissolve_amount * total_span) - (noise_value * 0.1);

    // Get the pixel's vertical position (0.0 at the top, 1.0 at the bottom).
    float y_position = UV.y;

    // If the pixel's y-position is below the dissolve threshold, we discard it.
    if (y_position < dissolve_threshold) {
        // 'discard' completely removes the pixel.
        discard;
    }

    // Now, we create the glowing edge.
    // 'smoothstep' creates a soft transition between 0.0 and 1.0.
    // We check if the pixel's y_position is within the "edge" area.
    float edge_factor = smoothstep(dissolve_threshold, dissolve_threshold + edge_thickness, y_position);

    // The final color is a mix between the glowing edge color and the sprite's original color.
    // When edge_factor is 0.0, it's pure edge_color. When it's 1.0, it's pure original_color.
    vec4 final_color = mix(edge_color, original_color, edge_factor);

    // Make sure we preserve the original alpha.
    final_color.a = original_color.a;

    // If the pixel is about to be dissolved (just above the threshold), we set its color.
    if (y_position < dissolve_threshold + edge_thickness) {
        COLOR = final_color;
    } else {
        // Otherwise, we just use the original sprite color.
        COLOR = original_color;
    }

    // This ensures that completely transparent parts of the original sprite remain transparent.
    if (original_color.a < 0.01) {
        discard;
    }
}