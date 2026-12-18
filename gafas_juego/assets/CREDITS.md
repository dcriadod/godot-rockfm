# Créditos de assets

Todos los assets externos son **CC0 (dominio público)**: se pueden usar, modificar y publicar sin atribución obligatoria. Se listan por transparencia.

## Texturas: ambientCG (https://ambientcg.com), CC0
| Archivo | Asset |
|---|---|
| ground054_* | Ground054 |
| concrete034_* | Concrete034 |
| plaster001_* | Plaster001 |
| bricks076c_* | Bricks076C |
| metal032_* | Metal032 |
| wood049_* | Wood049 |
| fabric026_* | Fabric026 |

## Sonidos: OpenGameArt (https://opengameart.org), CC0
| Archivos | Pack original |
|---|---|
| shot_* | "Gunshot sounds" (sks.wav, recortado) |
| enemy_shot_* | "Gunshot sounds" (cz.wav, recortado) |
| hit_* | "Squish sounds effects" |
| gore_* | "Fleshy bone break/snap SFX" (wet_breaks) |
| stab_1..3, click_1, reload_*, wave_1, ricochet_* | "80 CC0 RPG SFX" |
| stab_4 | "3 melee sounds" |
| hurt_* | "Grunts: male death and pain" |
| death_* | "Death sounds" (exewin) |

Los WAV se recortaron, se pasaron a mono a 44,1 kHz y se normalizaron con `tools/process_audio.gd`.

## Código de terceros
- Godot XR Tools (MIT), en `addons/godot-xr-tools`.
- Godot OpenXR Vendors (MIT), en `addons/godotopenxrvendors`.

Los modelos 3D (enemigos, armas y escenario) se generan por código en este proyecto.

## Modelo de los gladiadores

- Universal Base Characters (Superhero Male, Hair_Buzzed, Hair_Beard) de Quaternius, licencia CC0 1.0. https://quaternius.com/packs/universalbasecharacters.html
  Fuente en assets_src/ubc (no se exporta). Se hornea con tools/bake_ubc.gd: pose, corte en 6 partes y equipo propio (casco, faldón, armas).


## Estadio

- Texturas PBR de Poly Haven (CC0): rustic_stone_wall (muro), seaworn_sandstone_brick (gradas, columnas, arcos), stadium_limestone_gravel_floor (arena), medieval_wood (portones), wood_planks_dirt (mesa). https://polyhaven.com
- Cielo HDRI circus_maximus_1 de Poly Haven (CC0).
- Público: impostores renderizados del modelo de Quaternius (CC0) con tools/bake_crowd.gd.

## Sonidos propios
- cheer_*, boo_1, gasp_1 y bow_1 (assets/audio): sintetizados para este proyecto con tools/bake_crowd_sfx.gd.
