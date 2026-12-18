# Gameplay architecture

## Areas and responsibilities

- `data/` contains level definitions, entity presets, and configuration values.
- `src/ecs/` contains generic entity/component storage, queries, and ordered
  system execution. It does not import LÖVE, gameplay, data, states, or UI.
- `src/core/` contains shared infrastructure such as state management,
  resources, camera, timing, localization, and UI navigation. It does not own
  game-specific movement or collision rules.
- `src/gameplay/` contains game-specific data interpretation, controls,
  physics integration, and systems. Systems receive the ECS world and a
  context; they do not depend on Lobby or UI modules.
- `src/states/` coordinates game flow and presentation. A state may compose a
  gameplay session, translate input, and display ECS data, but gameplay rules
  belong in gameplay systems.
- `src/ui/` contains reusable interface elements. UI communicates through
  callbacks and does not access the ECS world or physics bodies directly.

The allowed composition direction is `states -> gameplay -> ecs`, with
`gameplay` allowed to consume `data` and shared `core` helpers. ECS stays
generic. Data files remain values and do not require runtime modules.

## Fixed-step systems

`src/ecs/system_runner.lua` executes registered update callbacks in
registration order. The order is deliberately explicit. Gameplay registers its
pipeline in `src/gameplay/session.lua`; Lobby decides whether gameplay input is
active and calls the session once per fixed step.

The session also coordinates teardown: destroy the Box2D body before destroying
its ECS entity. Call entity teardown outside the physics step.

System callbacks use `(world, dt, context)`. The runner does not infer order,
cache query results, or manage events. Add those only when gameplay needs them.

## ECS smoke check

From the `game/` directory, run:

```sh
lua tests/ecs_smoke.lua
```

The smoke check covers entity identity, component storage and removal,
component-combination queries, entity destruction, and ordered system updates.
