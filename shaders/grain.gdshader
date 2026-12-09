// Subtle animated film grain over everything.
shader_type canvas_item;
uniform float amount = 0.05;
float hash(vec2 p){ p = fract(p*vec2(123.34,456.21)); p += dot(p,p+45.32); return fract(p.x*p.y); }
void fragment(){
  float g = hash(UV * vec2(1920.0, 1080.0) + fract(TIME * 7.0) * 100.0) - 0.5;
  COLOR = vec4(vec3(g > 0.0 ? 1.0 : 0.0), abs(g) * amount * 1.6);
}
