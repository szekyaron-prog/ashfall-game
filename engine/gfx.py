"""OpenGL renderer (moderngl): animated sky shader, parallax art layers,
GPU-only particles, the 3D character stage and the UI composite."""
import math
import struct
import moderngl

QUAD_VS = """
#version 330
in vec2 in_pos;
uniform vec4 u_rect;   // x, y, w, h in NDC
out vec2 v_uv;
void main(){
  v_uv = in_pos;
  gl_Position = vec4(u_rect.xy + in_pos * u_rect.zw, 0.0, 1.0);
}
"""

NOISE = """
float hash(vec2 p){ p = fract(p*vec2(123.34,456.21)); p += dot(p,p+45.32); return fract(p.x*p.y); }
float noise(vec2 p){ vec2 i=floor(p); vec2 f=fract(p); vec2 u=f*f*(3.0-2.0*f);
  return mix(mix(hash(i),hash(i+vec2(1,0)),u.x), mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x), u.y); }
float fbm(vec2 p){ float v=0.0; float a=0.5; for(int i=0;i<4;i++){ v+=a*noise(p); p*=2.03; a*=0.5; } return v; }
"""

SKY_FS = """
#version 330
in vec2 v_uv; out vec4 f;
uniform float u_time; uniform vec2 u_par; uniform float u_aspect; uniform float u_dim;
""" + NOISE + """
void main(){
  vec2 uv = v_uv;
  float h = uv.y;
  vec3 top = vec3(0.035,0.008,0.01);
  vec3 mid = vec3(0.46,0.035,0.03);
  vec3 low = vec3(0.10,0.012,0.016);
  vec3 col = mix(mid, top, smoothstep(0.42, 1.0, h));
  col = mix(low, col, smoothstep(0.05, 0.40, h));
  vec2 cp = vec2(uv.x*3.0*u_aspect*0.56 + u_time*0.006 + u_par.x*0.02, uv.y*5.0);
  float c = fbm(cp + fbm(cp*1.7 + u_time*0.01));
  float band = smoothstep(0.3,0.7,h) * (1.0 - smoothstep(0.8, 1.0, h));
  vec3 cloud = mix(vec3(0.5,0.045,0.035), vec3(0.85,0.13,0.08), c);
  col = mix(col, cloud, smoothstep(0.42,0.82,c) * band);
  // moon
  vec2 mc = vec2(0.66 + u_par.x*0.008, 0.66 + u_par.y*0.006);
  vec2 p = (uv - mc) * vec2(u_aspect, 1.0) / 0.25;
  float r = length(p);
  float disc = 1.0 - smoothstep(0.98, 1.0, r);
  float m = smoothstep(0.3, 0.75, fbm(p*2.2 + 4.0));
  float cr = (fbm(p*9.0 + 9.0) - 0.5) * 0.14;
  vec3 surf = mix(vec3(0.55,0.09,0.06), vec3(0.97,0.36,0.25), m) - cr;
  surf *= 0.6 + 0.5*smoothstep(-0.9, 0.7, dot(normalize(vec3(p, sqrt(max(0.0,1.0-r*r)))), normalize(vec3(0.5,0.4,0.6))));
  surf *= 1.0 - 0.35*smoothstep(0.55,1.0,r);
  float glow = exp(-3.0*max(r-1.0,0.0)) * 0.45 * (1.0-disc);
  col = mix(col, surf, disc) + vec3(0.8,0.1,0.06)*glow;
  // drifting veil over the moon
  vec2 vp = vec2(uv.x*4.0 + u_time*0.012, uv.y*7.0);
  float v = fbm(vp + fbm(vp*2.0 - u_time*0.02));
  col = mix(col, vec3(0.16,0.015,0.02)*(0.6+v), smoothstep(0.52,0.85,v)*0.75*band);
  col *= 1.0 - 0.5*pow(abs(uv.x-0.5)*2.0, 2.0);
  f = vec4(col * u_dim, 1.0);
}
"""

LAYER_FS = """
#version 330
in vec2 v_uv; out vec4 f;
uniform sampler2D u_tex; uniform vec3 u_fog; uniform float u_fogk; uniform float u_dim;
void main(){
  vec4 c = texture(u_tex, vec2(v_uv.x, 1.0 - v_uv.y));
  c.rgb = mix(c.rgb, u_fog, u_fogk);
  f = vec4(c.rgb * u_dim, c.a);
}
"""

# particles live entirely on the GPU: position derived from vertex id + time
PART_VS = """
#version 330
uniform float u_time; uniform vec2 u_par; uniform float u_rise; uniform float u_size; uniform vec4 u_area;
out float v_a;
float h(float n){ return fract(sin(n*12.9898)*43758.5453); }
void main(){
  float id = float(gl_VertexID);
  float sp = 0.4 + h(id*1.7);
  float x = h(id) + u_time*0.012*sp + sin(u_time*0.5 + id)*0.01;
  float y = h(id*3.1) + u_time*0.03*sp*u_rise;
  x = fract(x); y = fract(y);
  float depth = h(id*7.3);
  vec2 p = u_area.xy + vec2(x, y) * u_area.zw;
  p += u_par * (0.01 + depth*0.03);
  gl_Position = vec4(p, 0.0, 1.0);
  gl_PointSize = u_size * (0.6 + depth*1.4);
  v_a = 0.35 + depth*0.6;
}
"""
PART_FS = """
#version 330
in float v_a; out vec4 f; uniform vec3 u_col;
void main(){
  float d = length(gl_PointCoord - 0.5);
  f = vec4(u_col, v_a * smoothstep(0.5, 0.1, d));
}
"""

UI_FS = """
#version 330
in vec2 v_uv; out vec4 f;
uniform sampler2D u_tex; uniform float u_time; uniform float u_grain; uniform float u_vig;
float hash(vec2 p){ p = fract(p*vec2(123.34,456.21)); p += dot(p,p+45.32); return fract(p.x*p.y); }
void main(){
  vec2 uv = v_uv;
  vec4 ui = texture(u_tex, vec2(uv.x, 1.0-uv.y));
  float d = length((uv-0.5)*vec2(1.2,1.0));
  float vig = smoothstep(0.35, 0.95, d) * u_vig;
  float g = (hash(uv*vec2(1920.0,1080.0) + fract(u_time*7.0)*100.0) - 0.5) * u_grain;
  // premultiplied composite: UI over darkened background
  vec3 dark = vec3(0.0);
  float a = clamp(ui.a + vig*(1.0-ui.a), 0.0, 1.0);
  vec3 rgb = (ui.rgb*ui.a + dark*vig*(1.0-ui.a));
  f = vec4(rgb / max(a, 1e-4) + g, a + abs(g)*0.5);
}
"""

MESH_VS = """
#version 330
in vec3 in_pos; in vec3 in_nrm; in vec3 in_col;
uniform mat4 u_mvp; uniform mat4 u_model;
out vec3 v_n; out vec3 v_c; out vec3 v_w;
void main(){
  vec4 w = u_model * vec4(in_pos, 1.0);
  v_w = w.xyz;
  v_n = mat3(u_model) * in_nrm;
  v_c = in_col;
  gl_Position = u_mvp * vec4(in_pos, 1.0);
}
"""
MESH_FS = """
#version 330
in vec3 v_n; in vec3 v_c; in vec3 v_w; out vec4 f;
uniform vec3 u_cam;
void main(){
  vec3 n = normalize(v_n);
  vec3 base = min(v_c, vec3(1.0));
  vec3 emit = max(v_c - vec3(1.0), vec3(0.0));
  vec3 V = normalize(u_cam - v_w);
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
  float fog = smoothstep(6.0, 13.0, length(u_cam - v_w));
  col = mix(col, vec3(0.027,0.016,0.02), fog);
  f = vec4(pow(col, vec3(1.0/1.15)), 1.0);
}
"""

FADE_FS = """
#version 330
in vec2 v_uv; out vec4 f; uniform float u_a;
void main(){ f = vec4(0.0,0.0,0.0,u_a); }
"""

STAGE_FS = """
#version 330
in vec2 v_uv; out vec4 f;
uniform float u_time;
void main(){
  vec2 p = v_uv - vec2(0.5, 0.42);
  float d = length(p*vec2(1.6,1.0));
  vec3 col = mix(vec3(0.075,0.025,0.03), vec3(0.018,0.01,0.012), smoothstep(0.0, 0.7, d));
  col += vec3(0.25,0.03,0.02) * exp(-12.0*length((v_uv-vec2(0.5,0.15))*vec2(1.0,3.0))) * (0.9+0.1*sin(u_time*1.3));
  f = vec4(col, 1.0);
}
"""


def perspective(fovy, aspect, near, far):
    f = 1 / math.tan(fovy / 2)
    return [f / aspect, 0, 0, 0, 0, f, 0, 0, 0, 0, (far + near) / (near - far), -1, 0, 0, 2 * far * near / (near - far), 0]


def look_at(eye, target, up=(0, 1, 0)):
    fx, fy, fz = (target[i] - eye[i] for i in range(3))
    l = math.sqrt(fx * fx + fy * fy + fz * fz); fx, fy, fz = fx / l, fy / l, fz / l
    sx, sy, sz = fy * up[2] - fz * up[1], fz * up[0] - fx * up[2], fx * up[1] - fy * up[0]
    l = math.sqrt(sx * sx + sy * sy + sz * sz); sx, sy, sz = sx / l, sy / l, sz / l
    ux, uy, uz = sy * fz - sz * fy, sz * fx - sx * fz, sx * fy - sy * fx
    return [sx, ux, -fx, 0, sy, uy, -fy, 0, sz, uz, -fz, 0,
            -(sx * eye[0] + sy * eye[1] + sz * eye[2]), -(ux * eye[0] + uy * eye[1] + uz * eye[2]),
            (fx * eye[0] + fy * eye[1] + fz * eye[2]), 1]


def matmul(a, b):  # column-major 4x4
    o = [0.0] * 16
    for c in range(4):
        for r in range(4):
            o[c * 4 + r] = sum(a[k * 4 + r] * b[c * 4 + k] for k in range(4))
    return o


def rot_y(a):
    c, s = math.cos(a), math.sin(a)
    return [c, 0, -s, 0, 0, 1, 0, 0, s, 0, c, 0, 0, 0, 0, 1]


class Renderer:
    def __init__(self, logical=(1920, 1080)):
        self.ctx = moderngl.create_context()
        self.ctx.enable(moderngl.BLEND)
        self.ctx.blend_func = moderngl.SRC_ALPHA, moderngl.ONE_MINUS_SRC_ALPHA
        self.logical = logical
        quad = self.ctx.buffer(struct.pack('8f', 0, 0, 1, 0, 0, 1, 1, 1))
        self.quad = quad
        self.p_sky = self.ctx.program(vertex_shader=QUAD_VS, fragment_shader=SKY_FS)
        self.p_layer = self.ctx.program(vertex_shader=QUAD_VS, fragment_shader=LAYER_FS)
        self.p_ui = self.ctx.program(vertex_shader=QUAD_VS, fragment_shader=UI_FS)
        self.p_stage = self.ctx.program(vertex_shader=QUAD_VS, fragment_shader=STAGE_FS)
        self.p_fade = self.ctx.program(vertex_shader=QUAD_VS, fragment_shader=FADE_FS)
        self.p_part = self.ctx.program(vertex_shader=PART_VS, fragment_shader=PART_FS)
        self.p_mesh = self.ctx.program(vertex_shader=MESH_VS, fragment_shader=MESH_FS)
        self.va = {k: self.ctx.vertex_array(p, [(quad, '2f', 'in_pos')]) for k, p in
                   (('sky', self.p_sky), ('layer', self.p_layer), ('ui', self.p_ui), ('stage', self.p_stage), ('fade', self.p_fade))}
        self.va_part = self.ctx.vertex_array(self.p_part, [])
        self.ctx.enable(moderngl.PROGRAM_POINT_SIZE)
        self.ui_tex = self.ctx.texture(logical, 4)
        self.ui_tex.filter = (moderngl.LINEAR, moderngl.LINEAR)
        self.layers = []
        self.mesh_vao = None
        self.static_vao = None
        self.view = (0, 0, *logical)

    # ----- viewport / letterbox -----
    def set_window(self, w, h):
        lw, lh = self.logical
        s = min(w / lw, h / lh)
        vw, vh = int(lw * s), int(lh * s)
        self.view = ((w - vw) // 2, (h - vh) // 2, vw, vh)
        self.win = (w, h)

    def to_logical(self, x, y):
        vx, vy, vw, vh = self.view
        return ((x - vx) * self.logical[0] / vw, (y - vy) * self.logical[1] / vh)

    def _quad(self, prog_key, rect=(-1, -1, 2, 2)):
        prog = self.va[prog_key].program
        prog['u_rect'].value = rect
        self.va[prog_key].render(moderngl.TRIANGLE_STRIP)

    # ----- frame -----
    def begin(self):
        self.ctx.viewport = (0, 0, *self.win)
        self.ctx.clear(0, 0, 0, 1)
        vx, vy, vw, vh = self.view
        self.ctx.viewport = (vx, self.win[1] - vy - vh, vw, vh)

    def upload_layer(self, surf, depth, fog, fog_k):
        import pygame
        data = pygame.image.tobytes(surf, 'RGBA')
        tex = self.ctx.texture(surf.get_size(), 4, data)
        tex.filter = (moderngl.LINEAR, moderngl.LINEAR)
        self.layers.append((tex, depth, fog, fog_k, surf.get_size()))

    def draw_menu_bg(self, t, par, dim=1.0, push=0.0):
        p = self.p_sky
        p['u_time'].value = t
        p['u_par'].value = par
        p['u_aspect'].value = self.logical[0] / self.logical[1]
        p['u_dim'].value = dim
        self._quad('sky')
        lw, lh = self.logical
        for tex, depth, fog, fog_k, (w, h) in self.layers:
            tex.use(0)
            self.p_layer['u_tex'].value = 0
            self.p_layer['u_fog'].value = fog
            self.p_layer['u_fogk'].value = fog_k
            self.p_layer['u_dim'].value = dim
            # layers are authored at logical width (+margin); parallax by depth
            zoom = 1 + push * depth * 0.08
            sw, sh = 2 * w / lw * zoom, 2 * h / lh * zoom
            x = -sw / 2 - par[0] * depth * 0.05
            y = -1 + par[1] * depth * 0.03 - push * depth * 0.05
            self._quad('layer', (x, y, sw, sh))
        self.particles(t, par, 500, (0.85, 0.8, 0.78), rise=-1.0, size=2.6 * self.view[2] / lw)

    def particles(self, t, par, n, col, rise=-1.0, size=2.5, area=(-1.1, -1.1, 2.2, 2.2)):
        p = self.p_part
        p['u_time'].value = t
        p['u_par'].value = (-par[0], par[1])
        p['u_rise'].value = rise
        p['u_size'].value = size
        p['u_area'].value = area
        p['u_col'].value = col
        self.va_part.render(moderngl.POINTS, vertices=n)

    # ----- character stage -----
    def set_static_mesh(self, mesh):
        buf = self.ctx.buffer(mesh.data.tobytes())
        self.static_vao = self.ctx.vertex_array(self.p_mesh, [(buf, '3f 3f 3f', 'in_pos', 'in_nrm', 'in_col')])

    def set_character(self, mesh):
        if self.mesh_vao:
            self.mesh_vao.release()
            self.mesh_buf.release()
        self.mesh_buf = self.ctx.buffer(mesh.data.tobytes())
        self.mesh_vao = self.ctx.vertex_array(self.p_mesh, [(self.mesh_buf, '3f 3f 3f', 'in_pos', 'in_nrm', 'in_col')])

    def draw_stage(self, t, rect, yaw, dist, target_y, scale=1.0):
        """rect = logical px (x, y, w, h) where the 3D view goes."""
        self.p_stage['u_time'].value = t
        self._quad('stage')
        lw, lh = self.logical
        vx, vy, vw, vh = self.view
        sx, sy = vw / lw, vh / lh
        x, y, w, h = rect
        # full-screen viewport, projection shifted so the model centers on the stage rect
        self.ctx.enable(moderngl.DEPTH_TEST)
        self.ctx.depth_func = '<'
        eye = (0, target_y + 0.35, dist)
        proj = perspective(math.radians(30), lw / lh, 0.05, 50)
        proj[8] = -((x + w / 2) - lw / 2) / (lw / 2)
        proj[9] = ((y + h / 2) - lh / 2) / (lh / 2)
        view = look_at(eye, (0, target_y, 0))
        vp = matmul(proj, view)
        self.p_mesh['u_cam'].value = eye
        ident = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]
        self.p_mesh['u_model'].value = tuple(ident)
        self.p_mesh['u_mvp'].value = tuple(vp)
        if self.static_vao:
            self.static_vao.render()
        if self.mesh_vao:
            model = rot_y(yaw)
            model = [v * (scale if i % 4 < 3 and i < 12 else 1) for i, v in enumerate(model)]
            self.p_mesh['u_model'].value = tuple(model)
            self.p_mesh['u_mvp'].value = tuple(matmul(vp, model))
            self.mesh_vao.render()
        self.ctx.disable(moderngl.DEPTH_TEST)
        # embers rising across the stage
        cx = ((x + w / 2) / lw) * 2 - 1
        self.particles(t, (0, 0), 160, (1.0, 0.38, 0.16), rise=1.0, size=2.2 * sx, area=(cx - 0.35, -1, 0.7, 1.6))

    # ----- UI -----
    def upload_ui(self, surf):
        import pygame
        self.ui_tex.write(pygame.image.tobytes(surf, 'RGBA'))

    def draw_ui(self, t, grain=0.05, vig=0.85):
        self.ui_tex.use(0)
        self.p_ui['u_tex'].value = 0
        self.p_ui['u_time'].value = t
        self.p_ui['u_grain'].value = grain
        self.p_ui['u_vig'].value = vig
        self._quad('ui')

    def fade(self, a):
        self.p_fade['u_a'].value = a
        self._quad('fade')
