# Defence Hero Reborn

Defence Hero Reborn is an experimental, fan-made lane-defense action roguelite rebuilt with Godot 4. It recreates the feel of the original Android game while adding modern PC/Android controls, LAN multiplayer, run-based card drafting, deeper unit progression, and data-driven mod support.

![English main menu](docs/images/home-en.png)

## Gameplay

Choose **Dark Paladin** or **Holy Archer**, move the hero by clicking or tapping the road, summon units from the bottom roster, and push through the enemy line. Destroying the opposing castle ends the match.

Each side owns a castle, two defensive towers, and a barracks crystal. Barracks automatically deploy melee and ranged troops every 15 seconds. A destroyed barracks returns after one minute, while towers remain destroyed for the rest of the match.

During a run, hero-assisted kills build War Merit. Reaching a reward threshold opens a three-card draft; each slot can be rerolled once. Cards can unlock hero skills or improve supply, population, units, structures, economy, status effects, projectiles, and special mechanics.

## Major systems

- **Two heroes:** Dark Paladin and Holy Archer, each with an exclusive skill pool and starting roster.
- **Roguelite drafting:** three-card rewards, per-slot rerolls, staged upgrades, rarity tiers, hero filtering, and duplicate prevention.
- **Large unit roster:** Alliance, Undead, black-market, elite, and boss units with charge, poison, slow, healing, summoning, area damage, life steal, and other traits.
- **Shop and black market:** randomized offers, unlimited paid refreshes, rarity guarantees, unit stars, consumable upgrades, and permanent run discounts.
- **Forge:** card-based upgrades, animated success/failure results, star fusion, rarity-scaled stats, and rerollable max-level special mechanics.
- **Structures and recovery control:** towers use long-range attacks and aura upgrades; shields absorb damage before health. The epic Water Elemental card grants towers 5%/10%/15%/20%/30% life steal from actual damage dealt. Grievous Wounds can reduce enemy healing and life steal by up to 60%.
- **Endless escalation:** faster enemy waves, increasing enemy stats and stars, growing boss groups, and hero-participation kill-streak milestones.
- **LAN multiplayer:** one Alliance player and one Undead player; additional connections spectate. Both players choose either hero, receive team-scoped rewards, and start with symmetrical structure values and no upgrades.
- **English and Chinese:** English is the default and covers menus, units, heroes, skills, cards, shops, forge mechanics, combat messages, and results.
- **Mouse and touch:** desktop mouse input and Android touch input share the same interaction model.

## Controls

- Click or tap the road to move the hero.
- Click or tap a unit card to summon that unit.
- Drag the unit and buff rows horizontally to browse them.
- Click or tap a buff icon to show its description; select it again or click elsewhere to dismiss it.
- Use the top-right market icon for Shop / Black Market / Forge and the gear icon for settings.

Multiplayer matches cannot be paused. LAN room discovery uses UDP port `8911`, and gameplay uses UDP port `8910`; allow both ports through the host firewall.

## Downloads

Each release provides four packages:

- `android-armeabi-v7a.apk` — 32-bit ARM Android devices.
- `android-arm64-v8a.apk` — 64-bit ARM Android devices.
- `android-universal.apk` — includes both ARM architectures.
- `windows-x64.zip` — ready-to-run 64-bit Windows build.

## Running the source project

Requirements:

- Godot `4.6.2` or a compatible Godot 4 release.
- Python 3 for the optional original-asset importer.
- A legally obtained copy of the original Defence Hero 2 APK if you want to reconstruct the original visual/audio assets locally.

The public source tree intentionally does not include the original APK or extracted proprietary assets. Place your APK outside version control, then run:

```powershell
python tools/import_original_assets.py "C:\path\to\your\DefenceHero2.apk" assets_local/original
```

Open `project.godot` in Godot after the importer finishes. The project expects imported assets under `assets_local/original/`, which is ignored by Git.

## Creating mods

Copy `mods/content_override.example.json` to either of these locations:

- Project development: `mods/content_override.json`
- Installed build: `<game folder>/mods/content_override.json`

The override file can patch settings, heroes, units, skills, cards, projectile profiles, effects, and sounds by content ID. Keep IDs stable when balancing existing content; use new IDs when adding content.

## Project status

This is a playable prototype and ongoing reverse-engineering/reimplementation study. LAN multiplayer is designed for devices on the same local network and is not an internet matchmaking service. Save compatibility and balance may change between releases.

## Legal notice

This is an unofficial, non-commercial fan project and is not affiliated with or endorsed by the original developer or publisher. All original game names, artwork, audio, and trademarks belong to their respective owners. Do not redistribute the original APK or extracted assets unless you have permission to do so.
