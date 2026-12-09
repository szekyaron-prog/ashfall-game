// Animated blood-moon sky: gradient, fbm clouds, moon with glow, drifting veil.
shader_type canvas_item;

uniform vec2 par = vec2(0.0);
uniform float dim = 1.0;
uniform float aspect = 1.7778;

float hash(vec2 p){ p = fract(p*vec2(123.34,456.21)); p += dot(p,p+45.32); return fract(p.x*p.y); }
float noise(vec2 p){ vec2 i=floor(p); vec2 f=fract(p); vec2 u=f*f*(3.0-2.0*f);
  return mix(mix(hash(i),hash(i+vec2(1,0)),u.x), mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x), u.y); }
float fbm(vec2 p){ float v=0.0; float a=0.5; for(int i=0;i<4;i++){ v+=a*noise(p); p*=2.03; a*=0.5; } return v; }

void fragment(){
  vec2 uv = vec2(UV.x, 1.0 - UV.y);
  float h = uv.y;
  float t = TIME;
  vec3 top = vec3(0.035,0.008,0.01);
  vec3 mid = vec3(0.46,0.035,0.03);
  vec3 low = vec3(0.10,0.012,0.016);
  vec3 col = mix(mid, top, smoothstep(0.42, 1.0, h));
  col = mix(low, col, smoothstep(0.05, 0.40, h));
  vec2 cp = vec2(uv.x*3.0*aspect*0.56 + t*0.006 + par.x*0.02, uv.y*5.0);
  float c = fbm(cp + fbm(cp*1.7 + t*0.01));
  float band = smoothstep(0.3,0.7,h) * (1.0 - smoothstep(0.8, 1.0, h));
  vec3 cloud = mix(vec3(0.5,0.045,0.035), vec3(0.85,0.13,0.08), c);
  col = mix(col, cloud, smoothstep(0.42,0.82,c) * band);
  vec2 mc = vec2(0.66 + par.x*0.008, 0.66 + par.y*0.006);
  vec2 p = (uv - mc) * vec2(aspect, 1.0) / 0.25;
  float r = length(p);
  float disc = 1.0 - smoothstep(0.98, 1.0, r);
  float m = smoothstep(0.3, 0.75, fbm(p*2.2 + 4.0));
  float cr = (fbm(p*9.0 + 9.0) - 0.5) * 0.14;
  vec3 surf = mix(vec3(0.55,0.09,0.06), vec3(0.97,0.36,0.25), m) - cr;
  surf *= 0.6 + 0.5*smoothstep(-0.9, 0.7, dot(normalize(vec3(p, sqrt(max(0.0,1.0-r*r)))), normalize(vec3(0.5,0.4,0.6))));
  surf *= 1.0 - 0.35*smoothstep(0.55,1.0,r);
  float glow = exp(-3.0*max(r-1.0,0.0)) * 0.45 * (1.0-disc);
  col = mix(col, surf, disc) + vec3(0.8,0.1,0.06)*glow;
  vec2 vp = vec2(uv.x*4.0 + t*0.012, uv.y*7.0);
  float v = fbm(vp + fbm(vp*2.0 - t*0.02));
  col = mix(col, vec3(0.16,0.015,0.02)*(0.6+v), smoothstep(0.52,0.85,v)*0.75*band);
  col *= 1.0 - 0.5*pow(abs(uv.x-0.5)*2.0, 2.0);
  COLOR = vec4(col * dim, 1.0);
}
