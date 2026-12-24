"""Turns the frames of tools/menu_shot.tscn into the looping film behind the main menu.
blender --background --factory-startup --python pack_menu_film.py -- FRAME_DIR OUT.ogv [frames in the loop] [frames of dissolve]"""
import bpy, os, sys
a = sys.argv[sys.argv.index("--") + 1:]
D, OUT = a[0], a[1]
N, K = int(a[2]) if len(a) > 2 else 600, int(a[3]) if len(a) > 3 else 90
F = sorted(f for f in os.listdir(D) if f.endswith(".png"))[2:]      # the first two are drawn before everything is loaded
assert len(F) >= N + K, len(F)
sc = bpy.context.scene
se = sc.sequence_editor_create()
S = se.strips if hasattr(se, "strips") else se.sequences


def strip(name, files, ch):
    q = S.new_image(name=name, filepath=os.path.join(D, files[0]), channel=ch, frame_start=1)
    for f in files[1:]:
        q.elements.append(f)
    q.colorspace_settings.name = "sRGB"
    return q


strip("tail", F[N:N + K], 1)
m = strip("main", F[:N], 2)
m.blend_type = "ALPHA_OVER"
for f, v in ((1, 0.0), (K + 1, 1.0)):
    m.blend_alpha = v
    m.keyframe_insert("blend_alpha", frame=f)
sc.frame_start, sc.frame_end = 1, N
r = sc.render
r.fps, r.resolution_x, r.resolution_y, r.resolution_percentage = 30, 1920, 1080, 100
sc.view_settings.view_transform = "Standard"
sc.sequencer_colorspace_settings.name = "sRGB"
r.use_sequencer = True
if hasattr(r.image_settings, "media_type"):
    r.image_settings.media_type = "VIDEO"
r.image_settings.file_format = "FFMPEG"
r.ffmpeg.format, r.ffmpeg.codec, r.ffmpeg.audio_codec = "OGG", "THEORA", "NONE"
r.ffmpeg.constant_rate_factor = "NONE"
r.ffmpeg.video_bitrate, r.ffmpeg.maxrate, r.ffmpeg.gopsize = 12000, 18000, 30
r.filepath = OUT
r.use_file_extension = False
bpy.ops.render.render(animation=True)
print("FILM", os.path.getsize(OUT) // 1024, "KB", flush=True)
