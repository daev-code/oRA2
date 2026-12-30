# oRA2 for WoW Forever

Raid tools: tanks, ready checks, durability, resistances and cooldowns. For the WoW Forever client (Interface 16001). Not tested on Blizzard's servers.

## Where it comes from

| | |
|---|---|
| Fork of | https://github.com/xorann/oRA2 |
| Started from | commit [`28a373a7cd`](https://github.com/xorann/oRA2/commit/28a373a7cdf2efb7d48229623b732bf27ddfe518), version 2.0 |
| Authors | Ammo, Haste and others |
| Licence | none stated |

This isn't the authors' version but, at least for now, a quick fix of it. If you want to contribute, please consider
the original first: see [CONTRIBUTING.md](CONTRIBUTING.md). Problems with our changes belong here, not with the authors.

## What we changed

- Rewrite for the Forever client. The bar textures and the icon are oRA2's own files; no Ace2 code is included.
- Uses the same messages as the 1.12 version, so both can be used in one raid.
- Main tank and player target windows, ready check and vote, durability, resistance, latency and item checks, cooldowns, resurrection monitor and raid warnings are in one window.
- Values the game hides in combat are left alone.
- Minimap button.

### Missing compared with the 1.12 version

- Buff announcements: the 1.12 version told the raid when you gained or lost certain buffs, such as blessings and Renew. This one doesn't.
- Translations: only English. The 1.12 version also had French, Russian, Korean and Chinese.
- FuBar support. There's a minimap button instead.

### Limits of this client

- In combat you can click a tank to target it, but setting tanks and moving the frames waits until the fight ends.
- During a boss fight the game blocks addon messages. Checks and other people's cooldowns don't arrive then; your own cooldown is sent afterwards.

More in [CHANGELOG.md](CHANGELOG.md). [Every changed line](https://github.com/daev-code/oRA2/compare/28a373a7cd...master).

## Install

`git clone https://github.com/daev-code/oRA2.git` in `Interface\AddOns`, or give that link to a tool that installs addons
from git. If you download the zip instead, rename the folder in it to `oRA2`: the game needs that exact name.

It replaces the original version: both use the same folder and settings.

## Tests

Offline, against a simulated game. They need Python with `lupa` and nothing else.

    python -I tests/all.py

`tests/client_names.txt` lists the client's functions and events. Add a name there if a test says it's unknown but the
client has it.
