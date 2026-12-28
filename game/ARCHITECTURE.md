Architecture

1. Project Structure

The project is organized into four main areas:

- Data — definitions and configuration values.
- ECS — generic entity and component management.
- Core — shared infrastructure and services.
- Gameplay — game-specific logic and systems.

Supporting layers:

- States — game flow, input translation and presentation.
- UI — reusable interface components.

2. Responsibilities

Area| Responsibility
"data/"| Entity presets, level definitions, configuration values and other static data.
"src/ecs/"| Entity identity, component storage, queries and ordered system execution.
"src/core/"| Shared services: timing, resources, localization, settings, persistence, state management, camera and UI navigation.
"src/gameplay/"| Gameplay rules, controls, physics integration and gameplay systems.
"src/states/"| Game flow, session composition, input handling and presentation.
"src/ui/"| Reusable UI components and navigation interfaces.

3. Dependency Direction

Dependencies should follow this direction:

"States → Gameplay → ECS"

Additional rules:

- Gameplay may use Data and shared Core services.
- States may use Core and UI.
- UI must not directly access ECS worlds or physics bodies.
- ECS must remain independent of gameplay, Core, UI, States and LÖVE-specific logic.
- Data contains definitions and values, not runtime logic.

Avoid circular dependencies.

4. ECS

ECS provides generic infrastructure:

- Entities are identified by IDs.
- Components store entity data.
- Queries retrieve entities by component composition.
- Systems operate on ECS data.
- The system runner executes registered systems in order.

ECS does not decide gameplay rules or system order.

Gameplay owns system registration and execution order.

5. Gameplay Pipeline

"src/gameplay/session.lua" coordinates a gameplay session.

- Registers gameplay systems.
- Defines their execution order.
- Passes the ECS world, timestep and shared context to systems.
- Coordinates session creation and teardown.

System interface:

"(world, dt, context)"

Gameplay systems should not depend on Lobby or UI implementation.

6. Timing and Physics

- Gameplay simulation uses a fixed timestep.
- Rendering may interpolate between simulation states.
- Physics operations must respect the physics world's update lifecycle.
- Physics bodies must be destroyed before their associated ECS entities.
- Entity teardown must not perform unsafe physics operations during a physics step.

7. Core Services

"src/core/" contains shared infrastructure used across the project.

Examples:

- Settings and persistence — saving and loading application and game data.
- Localization — language-dependent text and resources.
- Resources — loading and managing assets.
- Clock — simulation timing.
- State manager — application state transitions.
- Camera and UI navigation — shared presentation infrastructure.

Use existing services instead of implementing duplicate infrastructure inside individual features.

Feature-specific behaviour belongs in its corresponding TASK document.

8. Input and Presentation

- States translate application input into gameplay or UI actions.
- Gameplay systems process gameplay behaviour.
- UI handles interaction and presentation.
- Rendering reads game data but should not own gameplay rules.

Keep input, simulation and presentation responsibilities separate.

9. Development Rules

- Prefer data-driven design over hardcoded feature-specific values.
- Keep responsibilities clearly separated.
- Avoid unnecessary abstractions and dependencies.
- Reuse existing systems where appropriate.
- Consider performance when designing frequently executed systems.
- Preserve existing behaviour unless a change is explicitly required.
- Do not move responsibilities between architectural areas without a clear reason.

10. Documentation

- "ARCHITECTURE.md" defines project-wide structure and boundaries.
- "AIguidelines/TASK_*.md" defines individual feature requirements and implementation constraints.
- Source code contains the actual implementation.

When documentation and implementation disagree, identify the conflict before making changes.