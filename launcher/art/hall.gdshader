// Launcher backgrounds. style: 0 stone hall, 1 ashen void, 2 cathedral window, 3 pyre.
shader_type canvas_item;

uniform int style = 0;
uniform vec2 par = vec2(0.0);
uniform vec2 focus = vec2(0.615, 0.30);
uniform float aspect = 1.7778;

float hash(vec2 p){ p = fract(p*vec2(123.34,456.21)); p += dot(p,p+45.32); return fract(p.x*p.y); }
float noise(vec2 p){ vec2 i=floor(p); vec2 f=fract(p); vec2 u=f*f*(3.0-2.0*f);
  return mix(mix(hash(i),hash(i+vec2(1,0)),u.x), mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x), u.y); }
float fbm(vec2 p){ float v=0.0; float a=0.5; for(int i=0;i<6;i++){ v+=a*noise(p); p=p*2.03+vec2(1.7,9.2); a*=0.5; } return v; }

// rough ashlar wall height field: blocks with chipped edges and pitted faces
float wall_h(vec2 p){
  float row = floor(p.y);
  vec2 q = p; q.x += mod(row, 2.0) * 0.5 + hash(vec2(row, 3.1)) * 0.37;
  vec2 f = fract(q);
  vec2 id = floor(q);
  float chip = fbm(p * 6.0) * 0.18;
  float e = min(min(f.x, 1.0 - f.x) * 1.6, min(f.y, 1.0 - f.y)) - chip * 0.5;
  float face = smoothstep(0.0, 0.08, e);
  return face * (0.6 + 0.4 * hash(id)) * (0.75 + 0.25 * fbm(p * 14.0 + hash(id) * 20.0)) - fbm(p * 40.0) * 0.06;
}

vec3 lit_wall(vec2 p, vec2 lightp, vec3 lightc, float scale){
  vec2 s = p * scale;
  float e = 0.002 * scale;
  float h = wall_h(s);
  vec3 n = normalize(vec3(wall_h(s - vec2(e, 0.0)) - wall_h(s + vec2(e, 0.0)), wall_h(s - vec2(0.0, e)) - wall_h(s + vec2(0.0, e)), 0.12));
  vec3 l = normalize(vec3(lightp - p, 0.35));
  float diff = max(dot(n, l), 0.0);
  float fall = 1.0 / (1.0 + 9.0 * dot(lightp - p, lightp - p));
  vec3 albedo = vec3(0.16, 0.14, 0.13) * (0.55 + 0.45 * h);
  return albedo * (0.18 + lightc * diff * fall * 4.0) * (0.35 + 0.65 * h);
}

float smoke(vec2 p, float t){
  vec2 sp = p + vec2(t * 0.015, -t * 0.03);
  return fbm(sp + 1.5 * fbm(sp * 1.6 + vec2(t * 0.02, 0.0)));
}

// pointed-arch lancet window with tracery; returns glass mask
float lancet(vec2 q, float w, float h){
  // q relative to the window's base centre, y up
  if (q.y < 0.0) return 0.0;
  float body = step(abs(q.x), w) * step(q.y, h);
  // pointed top: two circles of radius 2w centred at +-w
  vec2 a = q - vec2(0.0, h);
  float arch = step(0.0, a.y) * step(length(a - vec2(-w, 0.0)), 2.0 * w) * step(length(a - vec2(w, 0.0)), 2.0 * w);
  return max(body, arch);
}

void fragment(){
  vec2 uv = UV;
  float t = TIME;
  vec2 p = vec2(uv.x * aspect, uv.y) + par * 0.012;
  vec2 fp = vec2(focus.x * aspect, focus.y);
  float flick = 0.88 + 0.12 * noise(vec2(t * 5.0, 1.3)) + 0.05 * sin(t * 11.0);
  vec3 col = vec3(0.0);

  if (style == 0) {
    // stone hall lit by a brazier below the focus point
    vec2 lp = vec2(fp.x, 1.05);
    col = lit_wall(p, lp, vec3(1.0, 0.42, 0.16) * flick, 4.2);
    col += lit_wall(p, vec2(0.02, 0.3), vec3(0.9, 0.35, 0.12) * 0.5 * flick, 4.2) * 0.6;
    float s = smoke(p * vec2(1.4, 2.2), t);
    col = mix(col, vec3(0.06, 0.03, 0.03), smoothstep(0.5, 0.9, s) * 0.6);
    col += vec3(0.5, 0.12, 0.04) * pow(uv.y, 3.0) * 0.35 * flick;
  } else if (style == 1) {
    // ashen void: layered smoke lit from a distant fire below
    float s1 = smoke(p * 1.2, t);
    float s2 = smoke(p * 2.6 + 4.0, t * 1.3);
    float glow = exp(-length((p - vec2(fp.x, 1.25)) * vec2(0.7, 1.0)) * 1.6);
    vec3 fire = vec3(0.85, 0.22, 0.07) * flick;
    col = vec3(0.012, 0.01, 0.012);
    col += fire * glow * (0.6 + 1.4 * s1 * s2);
    col += vec3(0.5, 0.1, 0.05) * exp(-length((p - vec2(fp.x, 0.0)) * vec2(0.5, 1.4)) * 2.5) * s1 * 0.5;
    col += vec3(0.05, 0.045, 0.05) * smoothstep(0.45, 0.9, s1) * (1.0 - uv.y) * 0.7;  // cold upper haze
    col = mix(col, col * 0.4, smoothstep(0.55, 0.85, s2));
  } else if (style == 2) {
    // cathedral: a tall red lancet window behind the haze, rays falling across the stone
    vec2 wq = vec2(p.x - fp.x, 0.62 - uv.y);
    float wmask = lancet(wq, 0.085, 0.36);
    float mull = step(abs(wq.x), 0.006) + step(abs(fract((wq.y) * 6.0) - 0.5), 0.03) * step(wq.y, 0.36);
    float tr = step(abs(length(wq - vec2(0.0, 0.47)) - 0.05), 0.006);
    float glass = wmask * (1.0 - clamp(mull + tr, 0.0, 1.0));
    vec2 pq = wq * vec2(60.0, 44.0) + vec2(fbm(wq * 20.0), fbm(wq * 20.0 + 5.0)) * 1.5;
    float lead = smoothstep(0.08, 0.0, min(min(fract(pq.x), 1.0 - fract(pq.x)), min(fract(pq.y), 1.0 - fract(pq.y))));
    float pane = (0.55 + 0.45 * hash(floor(pq))) * (1.0 - lead * 0.8) * (0.8 + 0.4 * fbm(wq * 30.0));
    vec3 lightc = vec3(0.95, 0.18, 0.1);
    col = lit_wall(p, vec2(fp.x, 0.2), lightc * 0.8, 3.0) * 0.8;
    col = mix(col, lightc * pane * (0.8 + 0.2 * flick), glass * 0.9);
    // god rays from the window downward
    vec2 d = p - vec2(fp.x, 0.2);
    float ang = atan(d.x, d.y);
    float rays = fbm(vec2(ang * 7.0, t * 0.05)) * smoothstep(0.0, 0.2, d.y) * exp(-length(d) * 1.3);
    float dust = smoke(p * 1.8, t * 0.6);
    col += lightc * rays * (0.25 + 0.5 * dust) * 0.9;
    col += lightc * exp(-length(wq - vec2(0.0, 0.25)) * 4.0) * 0.12;
  } else {
    // pyre: fire tongues rising from below into black smoke
    vec2 fq = vec2(p.x * 1.6, uv.y);
    float n = fbm(vec2(fq.x * 3.0, fq.y * 2.0 + t * 1.2)) ;
    float n2 = fbm(vec2(fq.x * 6.0 + 3.0, fq.y * 3.0 + t * 1.8));
    float height = 1.0 - uv.y;
    float flame = smoothstep(0.0, 0.55, (n * 0.7 + n2 * 0.3) - height * 1.25 + 0.25);
    vec3 fc = mix(vec3(0.35, 0.03, 0.02), vec3(1.0, 0.45, 0.12), flame);
    fc = mix(fc, vec3(1.0, 0.8, 0.5), smoothstep(0.7, 1.0, flame) * 0.6);
    float s = smoke(p * 1.5, t * 1.5);
    col = vec3(0.012, 0.008, 0.008) + vec3(0.25, 0.04, 0.02) * pow(uv.y, 2.0) * s;
    col = mix(col, fc, flame * smoothstep(0.35, 0.9, uv.y));
    col = mix(col, vec3(0.02, 0.012, 0.012), smoothstep(0.55, 0.9, s) * (1.0 - flame) * 0.7);
  }

  // film grain + vignette
  col += (hash(uv * 1000.0 + fract(t)) - 0.5) * 0.015;
  vec2 v = uv - 0.5;
  col *= 1.0 - 0.85 * pow(length(v * vec2(1.05, 1.25)), 2.2);
  COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
