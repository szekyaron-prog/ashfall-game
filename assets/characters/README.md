# People

Everything here except the weapons is built by `tools/characters/people` out of three CC0 packs by Quaternius:
Universal Base Characters, Modular Character Outfits (Fantasy) and Universal Animation Library. Unpack them to
`$PACKS/{base,outfits,anim}` (default `/tmp/packs`). The Fantasy Races kit has another licence: nothing from it may go in here.

| File | What | Built by |
|---|---|---|
| `Body_{Sex}.glb` | the body in pieces (Chest Arm Fore Hand Trunk Leg Foot) on the game's skeleton | `body.py body` |
| `Head_{Sex}.glb` | head, eyes, brows; shapes: the face sliders and `Race_{Ancestry}`; `head_fits.json` seats hair and beards | `body.py head` |
| `Moves_{Sex}.glb` | all clips (the pack's, the older mocap and the class stances) | `body.py moves` |
| `Stands_{Sex}.glb` | standing, talking, guards, walks and runs from motion capture (CMU Graphics Lab, mocap.cs.cmu.edu, free for any use; the recordings themselves are not in here: `$CMU`) | `mocap.py` |
| `Hair_{Sex}_{Style}.glb`, `Beard_Male_{Style}.glb` | strand cards | `hair.py [Style...]` |
| `Parts_{Ancestry}_{Sex}.glb` | horns, ears, tusks, tails, wings, shells, fur | `parts.py [Ancestry...]` |
| `Wear_{Peasant,Ranger}_{Sex}.glb` | the pack's outfits as pieces, with the skin they leave bare | `cloth.py` |
| `Wear_Gear_{Sex}.glb` | plate, mail, robes, cloaks, hats, aprons | `gear.py` |
| `Wear_War_{Sex}.glb` | spiked, gilt and round shoulders, helms, gauntlets, tassets, torn surcoats, robes and cloaks, hoods, masks, relics | `arms.py [Sex]` |
| `Weapon_{id}.glb` | weapons by game id | older, by hand |
| `tex/` | skins (`skin.py [Kind...]`), eyes, strands, materials (`eyes.py`, `strands.py`, `stuff.py` DIR) | |
| `tex/Muscle_{Sex}_*` | relief and shadows of the muscles of a strong build (`"build": {"muscle": 0 to 1}`), laid over any bare skin | `muscle.py` |

`scripts/people.gd` says which ancestry has which build, skin and eyes, and what the outfits are made of.
`scripts/world/stances.gd` says who stands, waits and walks how, and what the arms do with the weapon meanwhile.
`scripts/cast.gd` has everyone the player meets. `scripts/hero_model.gd` puts a person together.
