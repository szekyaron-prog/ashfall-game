#!/bin/bash
# High-detail human heads, end to end.  Input: the pre-HD bodies (git show 86067f8:assets/characters/Body_Human_{Sex}.glb)
# and MakeHuman's CC0 base mesh (mpfb2 repo src/mpfb/data/3dobjs/base.obj).  Needs /tmp/bv (pip bpy) for subdiv and AO.
# Usage: build_heads.sh base.obj old_dir     (writes assets/characters/Body_Human_{Male,Female}.glb)
set -e
T=$(dirname "$0"); A=$T/../../assets/characters
for S in Male Female; do
  python3 $T/head_hd.py "$1" "$2/Body_Human_$S.glb" /tmp/hd_$S.glb
  python3 $T/lips_back.py /tmp/hd_$S.glb /tmp/hdl_$S.glb $([ $S = Male ] && echo 3 || echo 3.6)
  /tmp/bv/bin/python $T/subdiv.py -- /tmp/hdl_$S.glb /tmp/hds_$S.glb | grep verts
  python3 -c "import sys; sys.path.insert(0,'$T'); import glbfix as G; G.fix2('/tmp/hds_$S.glb','$A/Body_Human_$S.glb')"
  python3 $T/skin_proc.py $A/Body_Human_$S.glb $S
  /tmp/bv/bin/python $T/bake_ao.py -- $A/Body_Human_$S.glb /tmp/ao_$S.png 2048 0.035 | grep baked
  python3 $T/skin_hd.py $A/Body_Human_$S.glb /tmp/ao_$S.png
done
