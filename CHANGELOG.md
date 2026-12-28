# Changelog

All notable changes to **LX Better Performance on Low PCs**.

## v0.3.0

### Added

- The cap can work only when the game runs slow: after 3 seconds below the FPS you choose. This is the default.
- A short text over each player's head says how many corpses were removed. It can be turned off.

### Fixed

- "Never remove corpses holding items" kept nearly every corpse, because the clothes a zombie wears counted as loot. Worn clothes no longer count; backpacks and everything else still do.
- If the cap fails and switches itself off, the option now shows it off and a notice says so.
- Zombies playing dead are no longer removed as if they were corpses.
- As a client on a server it no longer removes corpses for everyone.

### Changed

- Floors below the player and the one above now count too. Before, only the player's own floor did.
- It no longer walks 3,721 tiles per player every 30 seconds: it skips the round if nobody moved to another area and not enough zombies died, and it skips unloaded areas and floors that do not exist.

## v0.2.0

First version with one area per local player instead of a single box around everyone.
