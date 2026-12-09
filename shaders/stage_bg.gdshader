// Backdrop behind the character stage.
shader_type canvas_item;
uniform vec2 center = vec2(0.5, 0.58);
void fragment(){
  vec2 uv = vec2(UV.x, 1.0 - UV.y);
  vec2 p = uv - vec2(0.5, 0.42);
  float d = length(p*vec2(1.6,1.0));
  vec3 col = mix(vec3(0.075,0.025,0.03), vec3(0.018,0.01,0.012), smoothstep(0.0, 0.7, d));
  col += vec3(0.25,0.03,0.02) * exp(-12.0*length((uv-vec2(0.5,0.15))*vec2(1.0,3.0))) * (0.9+0.1*sin(TIME*1.3));
  COLOR = vec4(col, 1.0);
}
