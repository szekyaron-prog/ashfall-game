// Stylized lighting for the placeholder hero: warm key, blood-red rims,
// cool fill, fresnel. Vertex color carries albedo; CUSTOM0 carries emission.
shader_type spatial;
render_mode unshaded, cull_disabled;

varying vec3 wn;
varying vec3 wp;
varying vec3 emit;

void vertex(){
  wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
  wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
  emit = CUSTOM0.rgb;
}

void fragment(){
  vec3 n = normalize(wn);
  vec3 cam = INV_VIEW_MATRIX[3].xyz;
  vec3 V = normalize(cam - wp);
  if (dot(n, V) < 0.0) { n = -n; }
  vec3 base = COLOR.rgb;
  vec3 key = normalize(vec3(2.5, 4.0, 3.0));
  vec3 rim1 = normalize(vec3(-2.0, 2.5, -3.0));
  vec3 rim2 = normalize(vec3(2.5, 1.5, -2.5));
  vec3 fill = normalize(vec3(-3.0, 1.5, 3.0));
  float hemi = 0.5 + 0.5*n.y;
  vec3 light = mix(vec3(0.09,0.05,0.05), vec3(0.42,0.36,0.38), hemi);
  light += vec3(1.0,0.88,0.78) * max(dot(n,key),0.0) * 1.25;
  light += vec3(1.0,0.16,0.08) * max(dot(n,rim1),0.0) * 1.3;
  light += vec3(1.0,0.25,0.12) * max(dot(n,rim2),0.0) * 0.7;
  light += vec3(0.45,0.62,0.62) * max(dot(n,fill),0.0) * 0.35;
  float fres = pow(1.0 - max(dot(n,V),0.0), 3.0);
  vec3 H = normalize(key + V);
  float spec = pow(max(dot(n,H),0.0), 32.0) * 0.25;
  vec3 col = base*light + spec + vec3(0.9,0.12,0.06)*fres*0.5 + emit;
  float fog = smoothstep(6.0, 13.0, length(cam - wp));
  col = mix(col, vec3(0.027,0.016,0.02), fog);
  col = pow(max(col, vec3(0.0)), vec3(1.0/1.15));
  // the engine converts linear -> sRGB on output; pre-compensate so the look matches the design
  ALBEDO = pow(col, vec3(2.2));
}
