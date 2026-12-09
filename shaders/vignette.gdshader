// Darkens the screen edges behind the UI.
shader_type canvas_item;
uniform float strength = 0.85;
void fragment(){
  float d = length((UV - 0.5) * vec2(1.2, 1.0));
  COLOR = vec4(0.0, 0.0, 0.0, smoothstep(0.35, 0.95, d) * strength);
}
