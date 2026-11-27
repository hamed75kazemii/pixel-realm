# Pixel Realm — Curse of the Crimson Count

A 5-chapter pixel-art action RPG in **Godot 4.4** (macOS, Windows, iPhone/iPad).

| # | Chapter | Mission | Boss | Reward |
|---|---|---|---|---|
| I | Ashfield Farm | Drive off 14 raiders | Grukk the Orc Warlord | Bow |
| II | Blackwood Forest | Relight 3 Moonstones | The Horned Warden (minotaur) | Spear |
| III | Greyhaven (town) | Rescue 4 villagers | The Butcher | Mace |
| IV | Saltmere Cove (beach) | Destroy 3 blood barrels | Captain Bonehook (pistol!) | Katana |
| V | The Crimson Wraith (ship) | Shatter 4 blood crystals | Count Dracula | — |

Progress saves automatically at the end of every chapter (Continue / Chapters in the menu).
Coins buy hero skins in the **Armory**.

## Controls (all remappable in Settings)
| Action | Keyboard + mouse | Xbox controller | iPhone |
|---|---|---|---|
| Move | WASD / arrows | Left stick | Left half: virtual stick |
| Aim | Mouse | Right stick | Auto-aim nearest enemy |
| Light attack (combo) | Left click / J | X | ATK |
| Heavy attack (hold) | Right click / K | Y | HVY |
| Dodge roll | Space | A | ROLL |
| Guard / parry | Shift / L | RB | GRD |
| Switch weapon | Q | LB | WPN |
| Spells 1-4 | 1 2 3 4 | D-pad ↑ → ↓ ← | 1-4 |
| Interact | E | B | USE |
| Pause | Esc / P | Menu | II |

## iPhone build
1. Godot: Editor ▸ Manage Export Templates ▸ Download (4.4.1).
2. Project ▸ Export ▸ iOS: fill **App Store Team ID** and a unique **Bundle Identifier**.
3. Export → open the generated Xcode project → Run on your iPhone.

## Code map
`level.gd` chapter builder & mission flow · `chapters.gd` story · `player.gd` hero, weapons, aim ·
`grunt.gd` enemies · `boss.gd` bosses · `objective.gd` mission objects · `game.gd` save, settings,
bindings, audio · `menu.gd` / `splash.gd` / `settings_panel.gd` / `pause.gd` / `touch.gd` / `hud.gd` UI.

Credits: `assets/CREDITS.md`

## Website
Live: https://hamed75kazemii.github.io/pixel-realm/ — game showcase site (GitHub Pages from `docs/`).
Self-host: `cd docs && docker compose up -d` → http://localhost:8080
