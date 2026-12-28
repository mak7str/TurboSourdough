PROJECT ZERO — LOBBY MENU IMPLEMENTATION

PART 1 — DESIGN DIRECTION AND ARCHITECTURAL RULES

1. Project Context

Project Zero is a 2D game developed using Lua and LÖVE 11.5.

We are transitioning from a traditional menu-based structure towards a persistent, walkable lobby environment.

The lobby will eventually become an actual game environment where the player can:

- Move around.
- Explore.
- Interact with objects.
- Change equipment.
- Prepare for gameplay.
- Access different game modes.

However, this is a future development stage.

CURRENT DEVELOPMENT PRIORITY: Build the lobby interface and its underlying architecture first.

The player, physics, colliders, environmental interactions and gameplay HUD will be implemented later.

Do not attempt to implement these systems now.

2. Visual Identity

The game's visual direction:

- Industrial military survival.
- Ukrainian post-Soviet industrial architecture.
- Semi-realistic environments with slightly cartoonish proportions.
- Occasional comic-book-inspired effects.
- Dirty silicate brick, concrete, rusty metal, exposed pipes and industrial equipment.

Interface colour language:

Element| Colour
Selected / focused| Cyan
Pressed / activated| Orange
Available / ready| Green
Health| Red
Stamina| Navy blue
Main text| Warm white / light grey
Interface backgrounds| Dark graphite / charcoal

Avoid:

- Generic futuristic interfaces.
- Excessive neon.
- Unnecessary animations.
- Excessive decorative effects.
- Generic modern web-dashboard aesthetics.

The interface should feel like military-industrial equipment rather than a conventional application menu.

3. Lobby Layout Reference

The lobby navigation bar is permanently visible while the player is in the lobby.

It is anchored to the screen, not the game world.

It must not move with the camera.

The interface consists of three distinct sections.

Visual reference:

┌──────────────────────────────────────────────────────────────────────────────────────────────┐
│                                                                                              │
│                              GAME WORLD / LOBBY BACKGROUND                                   │
│                                                                                              │
│                                                                                              │
│                    ┌────────────┐  ┌──────────────────┐  ┌─────────┐                         │
│                    │MULTIPLAYER │  │                  │  │  PLAY   │                         │
│                    │            │  │      PLAY        │  │  SETUP  │                         │
│                    └────────────┘  │    DOMINANT      │  └─────────┘                         │
│                                    └──────────────────┘                                      │
├────────────────────────────────────┴──────────────────┴──────────────────────────────────────┤
│                                                                                              │
│  ┌────────┐  ┌──────────┐  ┌────────┐          ┌────────┐  ┌───────┐  ┌────┐                 │
│  │PROFILE │  │ EQUIPMENT│  │  SHOP  │          │OPTIONS │  │CREDITS│  │EXIT│                 │
│  └────────┘  └──────────┘  └────────┘          └────────┘  └───────┘  └────┘                 │
│                                                                                              │
└──────────────────────────────────────────────────────────────────────────────────────────────┘

The ASCII reference describes positioning and hierarchy, not final artwork.

Exact button order

LEFT SECTION:

1. PROFILE
2. EQUIPMENT
3. SHOP

CENTRE SECTION:

1. MULTIPLAYER
2. PLAY
3. PLAY SETUP

RIGHT SECTION:

1. OPTIONS
2. CREDITS
3. EXIT

Visual hierarchy

- PLAY is the dominant central button.
- MULTIPLAYER is immediately to its left.
- PLAY SETUP is immediately to its right.
- PLAY SETUP is smaller and visually secondary.
- Left and right sections share consistent button dimensions.
- The central section is visually elevated above the main navigation bar.
- The navigation background spans the screen width.
- Use rectangular industrial-style buttons.
- Use icons where appropriate, accompanied by short labels.
- Keep spacing compact.

All nine buttons must retain their specified order.

4. PLAY SETUP Reference

PLAY SETUP opens a configuration interface over the lobby.

The background remains visible beneath an approximately 60% dark overlay.

┌──────────────────────────────────────────────────────────────────────────────────────────────┐
│ █████████████████████████████  DARK OVERLAY  ██████████████████████████████████████████████ │
│ █                                                                                            █ │
│ █   GAME MODE                                                                                █ │
│ █   ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐                                  █ │
│ █   │ SURVIVAL │  │ CAMPAIGN │  │  LOCKED  │  │   ...    │                                  █ │
│ █   │  (cyan)  │  │          │  │    🔒    │  │          │                                  █ │
│ █   └──────────┘  └──────────┘  └──────────┘  └──────────┘                                  █ │
│ █                                                                                            █ │
│ █   MAP SELECTION                                                                            █ │
│ █   ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐                      █ │
│ █   │  [preview]  │  │  [preview]  │  │  [preview]  │  │  [preview]  │                      █ │
│ █   │  Map Name   │  │  Map Name   │  │  Map Name   │  │   RANDOM    │                      █ │
│ █   │  short desc │  │  short desc │  │   LOCKED    │  │             │                      █ │
│ █   └─────────────┘  └─────────────┘  └─────────────┘  └─────────────┘                      █ │
│ █                                                                                            █ │
│ █                                                                                            █ │
│ █          ┌──────────────────┐                          ┌──────────────────┐                █ │
│ █          │  BACK TO LOBBY   │                          │    START GAME    │                █ │
│ █          └──────────────────┘                          └──────────────────┘                █ │
│ █                                                                                            █ │
└──────────────────────────────────────────────────────────────────────────────────────────────┘

The interface should have:

1. Game mode selector.
2. Map selection grid.
3. Bottom action buttons.

Map cards should eventually support:

- Preview images.
- Map names.
- Descriptions.
- Availability and unlock status.

Important design decision:

Maps represent physical locations and environments.

Game modes determine gameplay rules, objectives, spawning, objects and other gameplay parameters.

A map should not automatically be tied to one game mode.

The same physical map should eventually support different game modes.

Do not create duplicate maps for different modes without a genuine technical reason.

5. Architectural Philosophy

We want a clean, expandable architecture without unnecessary abstraction.

The existing project architecture takes priority over any proposed structure in this specification.

Use existing modules wherever possible.

Expected existing systems include:

- State manager.
- Settings.
- Localization.
- UI scaling.
- UI navigation.
- Reusable buttons.
- Selectors.
- Sliders.
- Resource management.

Inspect the actual repository to confirm their current implementation and names.

Do not recreate working systems.

Responsibility separation

"lobby.lua"

- Main lobby state.
- Coordinates the lobby interface.
- Draws and updates lobby components.
- Handles navigation requests.

"navigation_bar.lua"

- Draws the permanent lobby navigation bar.
- Handles button interactions.
- Requests appropriate actions.

"playoption.lua"

- Contains the PLAY SETUP interface.
- Displays game mode selection.
- Displays map selection.
- Handles configuration interactions.
- Requests game launches when gameplay becomes available.

"settings.lua"

- Owns persistent configuration.
- Loads and saves settings.
- Does not become responsible for drawing UI.

"state_manager.lua"

- Handles state transitions.

"ui_navigation.lua"

- Provides shared keyboard/controller navigation.
- Must remain reusable across different interfaces.

Keep modules small and responsibilities clear.

Do not put the entire interface implementation inside "lobby.lua".

---

PART 2 — ACTUAL IMPLEMENTATION TASK

1. First: Audit the Existing Project

Before changing anything, inspect the entire relevant project structure.

Identify:

- Existing states.
- Existing UI components.
- Existing navigation systems.
- Existing settings implementation.
- Existing localization implementation.
- Existing scaling implementation.
- Existing resource management.
- Existing input handling.
- Existing dependencies between modules.

Pay particular attention to:

- "menu.lua"
- "play.lua"
- "options.lua"
- "credits.lua"
- "state_manager.lua"
- "settings.lua"
- "localization.lua"
- "ui_navigation.lua"
- "ui_scale.lua"
- "button.lua"

Names may differ in the actual repository. Follow the existing structure.

Obsolete mechanics cleanup

We are replacing the old traditional menu structure.

Identify obsolete functionality associated with:

- The old main menu.
- The previous PLAY hub.
- Redundant navigation.
- Duplicate UI interaction logic.
- Unused menu-specific functions.
- Unreferenced modules.

Report what should be:

- Reused.
- Modified.
- Replaced.
- Removed.

Do not blindly delete files.

Remove obsolete mechanics only after confirming that they are no longer required by other systems.

Preserve all working reusable functionality.

Important state changes

"menu.lua":

- Becomes obsolete.
- Its initial-menu responsibilities move into "lobby.lua".
- The lobby becomes the initial application state.

Old "play.lua":

- The previous PLAY hub is retired.
- Its old menu structure should not be preserved unnecessarily.
- A new "playoption.lua" will handle game configuration.

Do not confuse the old PLAY hub with the new PLAY SETUP interface.

Before implementation, report the existing files that will be modified, created and removed.

2. Implement the Lobby State

Create or adapt:

"src/states/lobby.lua"

The lobby should initially function as an interface state.

Do not implement the physical lobby environment yet.

Implement:

- Lobby background or existing available background.
- Permanent bottom navigation bar.
- Three navigation sections.
- Correct button hierarchy.
- Mouse interaction.
- Keyboard navigation using the existing shared navigation system.
- Responsive positioning using the existing UI scaling system.

Do not introduce a second scaling implementation.

If no suitable background exists, use a simple neutral background rather than generating unnecessary placeholder assets.

3. Implement the Navigation Bar

Create:

"src/ui/lobby/navigation_bar.lua"

Implement all nine buttons in the exact specified order.

Left section

PROFILE:

- Opens a placeholder profile interface or displays a temporary notification.
- Do not invent profile functionality.

EQUIPMENT:

- Opens a placeholder equipment interface or displays a temporary notification.
- Do not invent inventory functionality.

SHOP:

- Opens a placeholder shop interface or displays a temporary notification.
- Do not invent purchasing functionality.

Centre section

MULTIPLAYER:

- Displays a localized COMING SOON notification.
- Does not launch nonexistent functionality.

PLAY:

- Primary action.
- Eventually launches a game using the saved configuration.
- Do not open PLAY SETUP when activated.

Since gameplay and the player implementation are not part of this development stage, do not invent a gameplay state or fake gameplay transition.

Use a safe placeholder response until the actual gameplay state is implemented.

PLAY SETUP:

- Opens the new "playoption.lua" interface.
- Does not start a game automatically.

Right section

OPTIONS:

- Opens the existing options state.
- Reuse the current implementation.

CREDITS:

- Opens the existing credits state if available.
- Do not duplicate its implementation.

EXIT:

- Opens an exit confirmation interface.
- Provide confirmation and cancellation.
- Confirmation exits the application.
- Cancellation returns to the lobby.

4. Implement PLAY SETUP

Create:

"src/states/playoption.lua"

This is the new game configuration interface.

Do not retain the old PLAY hub.

Implement the visual structure described in Part 1:

- Dark overlay.
- Game mode selector.
- Map selection grid.
- Bottom action buttons.

The background lobby should remain visible underneath the overlay.

Use existing UI components wherever possible.

Game mode selector

Initially, use only game modes that actually exist in the project.

Inspect the existing Survival implementation and any other available modes.

Do not fabricate functional game modes.

The selector should support:

- Selected.
- Normal.
- Hover/focused.
- Locked.
- Unavailable.

Locked and unavailable options must not be selectable.

Future game modes should be easy to add through data definitions.

Map selection

Maps represent physical locations, not individual game modes.

The architecture should allow multiple game modes to use the same map.

Do not create artificial map-mode duplication.

If actual map definitions do not exist yet, implement the interface structure without inventing functional maps.

Map cards should be expandable to support previews, descriptions and availability information later.

Include a RANDOM option only if the configuration system and available content support it properly.

Bottom actions

BACK TO LOBBY:

- Closes the setup interface.
- Returns to the lobby.
- Does not start a game.

START GAME:

- Requests a game launch using the configured selection.
- Does not invent a gameplay implementation.
- If the necessary gameplay state is unavailable, display an appropriate localized notification.

5. Configuration Persistence

Extend the existing "settings.lua" implementation.

Do not replace it.

Add a dedicated configuration section:

[play]
gamemode=random
map=random

Requirements:

- Missing values default to "random".
- Configuration survives application restarts.
- Changes made through PLAY SETUP are saved.
- The configuration remains separate from the currently running game session.
- Do not break existing settings.

The architecture should support selecting a game mode and map independently.

Remember: maps are physical environments that can support multiple game modes.

Do not implement unnecessary compatibility restrictions.

6. Input and Navigation

Reuse the existing "ui_navigation.lua" implementation.

Do not create another navigation system.

The lobby must support:

- Mouse interaction.
- Keyboard navigation.
- Consistent focus indicators.
- Enter/Space activation.
- Escape handling.

When PLAY SETUP is open:

- Input should be directed to the setup interface.
- Lobby navigation buttons should not accidentally activate.
- Escape should close the setup interface.
- Returning to the lobby should restore the appropriate navigation focus.

Do not introduce a complete input manager redesign for this task.

The future lobby will have active world simulation, but there is no player or world simulation to implement now.

Keep the interface architecture compatible with that future requirement.

7. Localization

Reuse the existing localization system.

All visible text must use localization.

Add the necessary entries to the existing language tables.

At minimum:

- PROFILE
- EQUIPMENT
- SHOP
- MULTIPLAYER
- PLAY
- PLAY SETUP
- OPTIONS
- CREDITS
- EXIT
- COMING SOON
- GAME MODE
- MAP SELECTION
- BACK TO LOBBY
- START GAME
- RANDOM
- LOCKED
- UNAVAILABLE
- EXIT CONFIRMATION
- CONFIRM
- CANCEL

Support all languages already implemented in the project.

Do not hardcode visible English strings inside UI components.

8. Visual and Technical Requirements

- Preserve the existing UI scaling system.
- Preserve existing UI navigation.
- Preserve the existing localization system.
- Preserve existing settings persistence.
- Preserve existing state management.
- Use existing reusable UI components.
- Avoid unnecessary dependencies.
- Avoid unnecessary new files.
- Keep code readable and modular.
- Follow existing naming conventions.
- Avoid global variables unless the existing architecture explicitly requires them.
- Do not introduce premature abstractions.

The interface must remain usable at different resolutions.

Buttons must not overlap or have clipped labels.

The central PLAY group must remain visually dominant.

9. Explicitly Out of Scope

Do NOT implement these systems during this task:

- Physical lobby environment.
- Player character.
- Player movement.
- Player animations.
- Physics.
- Colliders.
- NPCs.
- Equipment mechanics.
- Inventory functionality.
- Shop economy.
- Multiplayer.
- Gameplay HUD.
- Actual game mode implementation.
- Actual map generation or loading.
- New gameplay mechanics.

These will be developed in later stages.

The current objective is the lobby interface and the architectural foundation supporting it.

10. Implementation Workflow

Work incrementally.

Stage 1 — Audit

Inspect the project.

Report:

- Existing architecture.
- Reusable modules.
- Obsolete mechanics.
- Files to modify.
- Files to create.
- Files that can safely be removed.

Wait for approval before destructive cleanup.

Stage 2 — Lobby

Implement:

- New lobby state.
- Navigation bar.
- Three navigation sections.
- Correct visual hierarchy.
- Input navigation.

Verify before proceeding.

Stage 3 — PLAY SETUP

Implement:

- New "playoption.lua".
- Overlay.
- Game mode selector.
- Map grid structure.
- Bottom action buttons.

Verify before proceeding.

Stage 4 — Integration

Integrate:

- Existing Options.
- Existing Credits.
- Exit confirmation.
- Localization.
- Settings persistence.
- State transitions.

Verify before proceeding.

Stage 5 — Cleanup and verification

- Remove confirmed obsolete mechanics.
- Check module dependencies.
- Check for broken requires.
- Check for unused imports and functions.
- Verify settings persistence.
- Verify localization.
- Verify keyboard and mouse interaction.
- Run the game and check for runtime errors.

Do not proceed through all stages blindly.

Report progress and verify each stage before continuing.

---

FINAL DEVELOPMENT PRINCIPLE

We are building the foundation of Project Zero, not just drawing a menu.

The lobby will eventually become a persistent, walkable game environment.

Its navigation system must remain independent of the physical environment and provide reliable access to all major game functions.

Keep the architecture expandable, but do not overengineer it.

Reuse working systems. Remove obsolete mechanics. Introduce new functionality only when necessary.

Understand the existing project before changing it. Preserve what works. Replace only what needs replacing.
