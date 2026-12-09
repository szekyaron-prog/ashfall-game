Drop the Blender exports here (.glb). They are found by file name (case does not matter):

- Body_{Ancestry}_{Female|Male}.glb: rig, body, face shape keys and animations
  (Idle, Walk, Run, MeleeAttack, CastSpell, Hair_Sway, Pose_{Class}). Modelled at true size.
  Ancestry ids: clank drakona dwarf elf faerie faun firbolg fungril galapa giant goblin halfling
  human infernis katari orc ribbet simiah. Missing ancestries use the human body, scaled.
  Character_{Female|Male}.glb is the human body (older name).
- Hair_{Female|Male}_{Style}.glb, or Hair_{Ancestry}_{Sex}_{Style}.glb for ancestry-only styles.
- Outfit_{Class}_{Sex}.glb, or Outfit_{Class}_{Ancestry}_{Sex}.glb. Body meshes named Outfit*/Clothes*
  are hidden while a class outfit is worn.
- Weapon_{id}.glb (game weapon ids, e.g. Weapon_longsword.glb). The class's first weapon goes in the
  right hand, the second in the left.
- Anims_{Sex}.glb: optional shared animations (class poses); only rotations are copied over.

Hair, outfits and weapons are skinned to the body rig's bone names. Unskinned meshes are pinned to
the head bone (hair) or the hand bone (weapons).
Skin materials need "skin" or "body" in their name to be tinted; hair materials need "hair".
