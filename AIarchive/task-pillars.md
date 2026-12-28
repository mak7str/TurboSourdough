# Turbo Sourdough — Coding Tasks

**Purpose:** Development plan for moving from the current lobby prototype toward a playable, extensible 2D platform shooter.

**Architecture direction:** ECS + data-driven design, organized around four pillars:
- **DATA** — definitions, configurations and presets.
- **ECS** — entity/component storage, queries and system execution. Runtime entities are IDs composed from components; do not build a parallel object model.
- **CORE** — shared infrastructure.
- **STATES/UI** — game flow and presentation.

Game-specific components, spawning and systems live under `src/gameplay/`; they are part of the ECS pillar and use the generic `src/ecs/` runtime.

---

## Current task record

**Tasks accomplished:** I, CR, III

### II — PLAY: Gamemode / Map clarification — REJECTED

Historical record; not an active task.

1. Show selected gamemode and map near PLAY when PLAY is focused.
2. Keep clarification fully visible while PLAY is focused.
3. When focus moves away, gradually decrease alpha until invisible, using the existing `comingSoon` fade logic.
4. If clarification and `comingSoon` appear together, move `comingSoon` upward to make room for both.
5. Keep both texts readable and prevent overlap.
6. Reuse existing UI logic where possible. Avoid unnecessary new systems.

### I — `navigation_bar.lua` polishing — LOW PRIORITY

Use OpenCode, based on ChatGPT review suggestions.

```text
Review and polish game/src/ui/lobby/navigation_bar.lua.

Focus ONLY on these aspects:

1. Mesh allocation:
   - Fix repeated love.graphics.newMesh() creation inside drawBand().
   - Reuse meshes or update existing geometry.
   - Preserve the current visual appearance and animation.

2. Resolution scaling:
   - Fix the coordinate mismatch between buildPoints() and NavigationBar:layout().
   - Use consistent scaling for the carcass and button positions.
   - Test different aspect ratios and resolutions.

3. Dead code:
   - Check the unused Wobble dependency.
   - Check unused options and outdated comments.
   - Remove only confirmed unnecessary code.

Rules:
- Do not rewrite the entire file.
- Do not change the visual design.
- Preserve existing functionality.
- Avoid unnecessary abstractions and refactoring.
- Explain the changes made.
```

---

# HIGH PRIORITY — GAMEPLAY FOUNDATION

## IV — Architecture: ECS + data-driven design

**Goal:** Establish a small, understandable ECS foundation before expanding gameplay.

1. Inspect the current project structure and existing Lua modules.
2. Identify existing functionality that can be reused.
3. Establish the four architectural pillars:
   - DATA: definitions, configurations and presets.
   - ECS: entity and component management, system execution.
   - CORE: shared infrastructure.
   - STATES/UI: game flow and presentation.
4. Establish ECS responsibilities:
   - Entity identification.
   - Component storage.
   - Component registration.
   - Adding and removing components.
   - System registration.
   - System execution.
   - Entity queries.
5. Establish clear dependency rules between architectural areas.
6. Avoid unnecessary abstractions and premature optimization.

**Scope constraint:** Do not build a sophisticated archetype engine or adopt an external ECS framework at this stage.

**Acceptance criteria:** Create an entity, assign components, retrieve components, run a system over matching entities, and destroy an entity.

## V — DATA architecture

**Goal:** Describe game content independently of its runtime implementation.

1. Establish data definitions for entities.
2. Establish data definitions for equipment.
3. Establish data definitions for weapons.
4. Establish data definitions for levels.
5. Establish data definitions for characters and their traits.
6. Use stable identifiers for game content.
7. Separate definitions from runtime instances.
8. Keep gameplay execution logic out of content definitions.
9. Avoid duplicating properties across definitions.

Suggested initial organization:

```text
data/
├── entities/
├── equipment/
├── weapons/
├── characters/
└── levels/
```

## VI — First ECS entities

**Goal:** Create the first actual entities using ECS.

1. Create a player entity.
2. Create a zombie entity.
3. Implement Position component.
4. Implement Velocity component.
5. Implement Health component.
6. Implement basic entity creation and destruction.
7. Implement component assignment and retrieval.
8. Verify that multiple entities can coexist with independent IDs and component data.

**Acceptance criteria:** Spawn one player and several zombies, each with independent IDs and component data.

## VII — Gameplay test room

**Goal:** Create the first functional gameplay environment.

1. Establish level dimensions independently of camera dimensions.
2. Create a simple greybox room.
3. Create ground, walls and platforms.
4. Define player spawn position.
5. Implement camera positioning.
6. Implement camera following.
7. Restrict camera movement to level boundaries.
8. Separate level geometry from rendering and collision logic.

**Scope constraint:** No visual polish. Rectangles are enough.

## VIII — Player steering

**Goal:** Make the player controllable.

1. Implement player input handling.
2. Implement horizontal movement.
3. Implement acceleration and deceleration.
4. Implement jumping.
5. Implement air control.
6. Connect input to ECS components.
7. Keep input processing separate from movement simulation.
8. Ensure movement uses the existing fixed timestep.

**Acceptance criteria:** The player can move and jump around the test room with predictable controls.

## IX — Physics and collision

**Goal:** Establish the physical rules required by the platformer.

1. Establish gravity.
2. Implement velocity integration.
3. Implement collision detection.
4. Implement collision resolution.
5. Prevent penetration through solid geometry.
6. Implement ground detection.
7. Support horizontal and vertical collision.
8. Test different movement speeds and collision situations.
9. Keep physics independent of rendering.

**Scope constraint:** Start with the requirements of this platformer; do not build an elaborate general-purpose physics engine.

## X — Player character representation

**Goal:** Prepare the player for modular equipment and character traits.

1. Separate character identity from visual equipment.
2. Establish an Equipment component.
3. Establish a CharacterTraits component.
4. Define equipment slots:
   - Helmet
   - Head
   - Torso
   - Extra torso
   - Legs
   - Boots
5. Load equipment definitions from DATA.
6. Establish visual layer ordering.
7. Prepare character rendering to support interchangeable parts.

**Scope constraint:** Do not implement the complete inventory or shop yet.

## XI — Basic combat

**Goal:** Make the player able to damage and defeat an enemy.

1. Implement weapon definitions.
2. Implement a weapon component.
3. Implement projectile entities.
4. Implement projectile movement.
5. Implement projectile collision.
6. Implement damage processing.
7. Implement health reduction.
8. Implement entity destruction/death.
9. Test the player shooting a zombie.

**Acceptance criteria:** The player can shoot, hit and kill a zombie.

---

# MEDIUM PRIORITY — GAMEPLAY EXPANSION

## XII — Enemy AI

1. Establish AI components.
2. Implement basic enemy perception.
3. Implement player detection.
4. Implement enemy movement towards the player.
5. Implement basic attack behaviour.
6. Establish reusable AI systems.

## XIII — Inventory and equipment

1. Establish item definitions and item instances.
2. Implement inventory storage.
3. Implement slot capacity.
4. Implement carrying weight.
5. Implement weight penalties.
6. Implement equipment assignment.
7. Implement equipment statistics.
8. Implement character presets.
9. Implement saving and loading presets.

## XIV — HUD and combat feedback

1. Health and stamina.
2. Ammunition display.
3. Weapon indicators.
4. Kill feed.
5. Score and timer.
6. Damage feedback.
7. Combat notifications.

## XV — Butcher mode

**Goal:** Deliver the first complete game mode.

1. Establish match lifecycle.
2. Implement match timer.
3. Implement scoring.
4. Implement kill tracking.
5. Establish match termination.
6. Implement reward calculation.
7. Implement results screen.

Butcher is the suggested first complete mode because it tests combat without requiring Survival's wave management and death penalties.

---

# LOW CHRONOLOGICAL PRIORITY — LONG-TERM FEATURES

## XVI — Survival mode

1. Wave management.
2. Enemy spawning by waves.
3. Wave progression.
4. Intermission between waves.
5. Money rewards.
6. Leaving between waves.
7. Death penalty.
8. Resurrection tax.
9. Survival statistics.

## XVII — Persistent player profile and economy

1. Player profile persistence.
2. Currency.
3. Owned equipment.
4. Owned weapons.
5. Unlocked characters.
6. Storage.
7. Purchase and sale transactions.
8. Character progression.

## XVIII — Home / Lobby expansion

1. Persistent home configuration.
2. Building expansion.
3. Wallpaper customization.
4. Furniture and props.
5. Object positioning.
6. Equipment shop.
7. Character shop.
8. Preset management.
9. Home interactions.

## XIX — Multiplayer

1. Networking foundation.
2. Player synchronization.
3. Entity synchronization.
4. Combat synchronization.
5. Authoritative game rules.
6. Multiplayer lobby.
7. Home hosting and invitations.
8. Shared home interactions.
9. Multiplayer game modes.

---

# Recommended chronological development order

| Order | Task | Main result |
|---:|---|---|
| 1 | IV — ECS architecture | Working ECS foundation |
| 2 | V — Data architecture | Reusable definitions |
| 3 | VI — First entities | Player and zombie exist |
| 4 | VII — Test room | World and camera |
| 5 | VIII — Player steering | Controllable player |
| 6 | IX — Physics | Functional platform movement |
| 7 | X — Character representation | Modular character foundation |
| 8 | XI — Combat | Shooting and damage |
| 9 | XII — Enemy AI | Functional enemies |
| 10 | XIV — HUD | Combat feedback |
| 11 | XV — Butcher | First complete game mode |

Task XIII (Inventory and equipment) can follow character representation and basic combat. It does not need to block the first playable prototype.

---

# Architectural decisions to preserve

1. **ECS is the entity architecture, not just another folder.** Do not create a separate `objects/player.lua` model that duplicates the player entity managed by ECS.
2. **DATA describes content; ECS represents runtime entities.** A zombie definition is not a zombie entity. A helmet definition is not an equipped helmet instance.
3. **CORE remains independent of gameplay.** Clock, resources, settings and state management should not depend on player, zombie or weapon implementations.
4. **Build incrementally.** Each task should produce a small, testable result. Do not ask OpenCode to implement the entire architecture or gameplay foundation in one pass.
5. **Keep the first ECS implementation understandable.** Add complexity only when a concrete gameplay requirement justifies it.

---

# Immediate next milestone

Start with **IV — Architecture: ECS + data-driven design**.

Completion condition: create an entity, assign components, retrieve them, run a system over matching entities, and destroy the entity.

Then move immediately to the player and test room.

**First real gameplay milestone:** a character you can control inside a world.
