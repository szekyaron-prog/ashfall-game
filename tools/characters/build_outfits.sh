#!/bin/bash
# Outfits from the original generated ones ($2) to the straightened, mended ones in $3.
# build_outfits.sh mh_folder originals_folder characters_folder
set -e
cd "$(dirname "$0")"; MH=$1; IN=$2; OUT=$3
for s in Male Female; do
  for c in Bard Druid Guardian Ranger Rogue Seraph Sorcerer Warrior Wizard; do
    python3 straighten.py "$MH" "$OUT/Body_Human_$s.glb" "$IN/Outfit_${c}_$s.glb" "$OUT/Outfit_${c}_$s.glb" $s | grep -v scale &
  done; wait
  cp "$IN/Outfit_Ragged_$s.glb" "$OUT/"
  python3 underbody.py "$MH" "$OUT" $s
done
ls "$OUT"/Body_*.glb | xargs -P 4 -n 6 python3 skin_fill.py
python3 outfit_swap.py "$MH" "$OUT"
python3 mend.py "$MH" "$OUT"
