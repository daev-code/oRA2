# Changelog

Our changes only.

## [2.1.0-forever] - 2026-12-30

Changes from oRA2 2.0:

### Changed

- Rewrite for the Forever client. The bar textures and the icon are oRA2's own files; no Ace2 code is included.
- Uses the same messages as the 1.12 version, so both can be used in one raid.
- Main tank and player target windows, ready check and vote, durability, resistance, latency and item checks, cooldowns, resurrection monitor and raid warnings are in one window.
- Values the game hides in combat are left alone.
- Minimap button.

### Removed

- Buff announcements: the 1.12 version told the raid when you gained or lost certain buffs, such as blessings and Renew. This one doesn't.
- Translations: only English. The 1.12 version also had French, Russian, Korean and Chinese.
- FuBar support. There's a minimap button instead.

### Limits of this client

- In combat you can click a tank to target it, but setting tanks and moving the frames waits until the fight ends.
- During a boss fight the game blocks addon messages. Checks and other people's cooldowns don't arrive then; your own cooldown is sent afterwards.
