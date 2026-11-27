# Deus vult

Top-down action adventure (Godot 4.4, GDScript). Ser Halvard, the last knight of the Order of the White Watch,
fights the orc warlord Karrok Aschenfaust. All models, textures and effects are generated in code.

## Run

Open the folder in Godot 4.4 or newer and press F5. The current main scene is the look test
`scenes/look_test.tscn` (the burning chapel courtyard of Hohenwacht).

## Controls

| Action | Keyboard / mouse | Controller (Xbox layout) |
|---|---|---|
| Move | W A S D / arrow keys | Left stick / d-pad |
| Aim | Mouse | Right stick (otherwise: walking direction) |
| Attack (press repeatedly for a combo, hold after a hit and release: spin attack) | Left mouse button | RT |
| Shield | Right mouse button | LT |
| Use / talk | Space | A |

## Layout

- `scripts/kit/` – procedural geometry (`MeshKit`), materials (`MatKit`), textures (`CharTex`, `WorldTex`, `Paint`)
- `scripts/chars/` – figures: joint hierarchy and procedural animation (`Figure`), Halvard (`KnightBuilder`)
- `scripts/world/` – courtyard look-test set, effects (fire, torches, ash)
- `scripts/game/` – input (`Controls`, autoload `InputHub`), player, camera
- `shaders/` – cape, banner and ground shaders
- `assets/textures/` – baked procedural textures (regenerate: `godot --headless -s tools/bake_assets.gd`)
- `tools/` – headless screenshot runner and smoke tests
