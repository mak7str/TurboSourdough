# **TASK V — ANIMATION & RAGDOLL**

## **1. Objective**

Develop a reusable, data-driven 2D skeletal animation and ragdoll system for Turbo Sourdough.

The system should reduce dependence on individually drawn animation frames by using reusable skeletal structures and interchangeable sprite or mesh attachments.

It must support:

- Idle, walking, running, jumping, crawling and lying animations.
- Independent weapon aiming and upper-body movement.
- Different characters and interchangeable equipment.
- Physics-driven ragdolls after death.
- Environmental interaction with dead bodies, including bullets, explosions and collisions.

Priorities:

1. Performance.
2. Reusability.
3. Data-driven design.
4. Compatibility with the existing ECS architecture.
5. Visual quality and smooth animation.
6. Compatibility with future multiplayer.

## **2. Architectural Placement**

Follow `game/ARCHITECTURE.md`.

Keep the existing project layers and responsibilities:

- `game/data/` — skeleton, character, animation and ragdoll definitions.
- `game/src/gameplay/` — animation and ragdoll systems, gameplay-specific transformations and character rendering.
- `game/src/ecs/` — generic entity/component storage, queries and system execution only.
- `game/src/core/` — shared infrastructure only; do not put this feature's skeleton renderer or gameplay-specific logic here.
- `game/src/states/` — compose the gameplay session and handle application flow/input, not animation or ragdoll rules.
- `game/src/ui/` — unrelated reusable interface components.

Suggested feature structure:

```plaintext
game/
  data/
    skeletons/
      humanoid.lua

    characters/
      soldier.lua
      zombie.lua

    animations/
      humanoid/
        idle.lua
        walk.lua
        run.lua
        jump.lua
        crawl.lua
        lie.lua

    ragdolls/
      humanoid.lua

  src/
    gameplay/
      animation/
        skeleton_system.lua
        animation_system.lua
        skeleton_renderer.lua

      ragdoll/
        ragdoll_system.lua
```

This is a proposed organization inside the existing `data/` and `src/gameplay/` areas, not a requirement to create every file at once. Refine names and grouping when implementation gives a concrete reason.

Do not create a new top-level `src/systems/` directory. Gameplay-specific systems belong in `src/gameplay/`. Do not place the skeleton renderer in `src/core/`: it is specific to this game's character representation, not shared infrastructure.

ECS remains generic. Do not add humanoid anatomy, animation rules or ragdoll behaviour to `src/ecs/`.

## **3. Data-Driven Skeleton**

Skeleton definitions describe anatomy independently of character appearance.

Example: `data/skeletons/humanoid.lua`.

Each bone should support:

- Unique identifier.
- Parent relationship.
- Relative position.
- Dimensions.
- Rotation.
- Anchor/pivot point.
- Attachment information.
- Optional child bones.

The skeleton defines anatomical structure. It must not contain character-specific artwork or animation sequences.

Character definitions assign artwork to compatible skeleton attachment points.

For example, one humanoid skeleton may be reused by soldier, zombie, civilian and custom player artwork.

## **4. Hybrid Rendering**

The skeleton must support different rendering methods simultaneously.

### **A. Rigid sprites**

Individual sprite attachments with position, rotation, anchor and scale.

Initially suitable for:

- Head.
- Upper arms.
- Forearms.
- Boots.
- Other rigid equipment.

### **B. Deformable meshes**

A textured mesh can be influenced by multiple bones.

Potential applications:

- Torso.
- Pelvis.
- Thighs.
- Shins.
- Hands.

Investigate Linear Blend Skinning (LBS) and vertex transformations.

The skeleton hierarchy must remain independent of rendering type. A bone may support a rigid sprite attachment or participate in a deformable mesh. The renderer decides how each attachment is drawn.

Do not force the entire character to use one rendering technique.

## **5. Animation System**

Animation definitions should be separate data files.

The animation system calculates bone transformations based on:

- Current animation.
- Animation time.
- Character movement state.
- Transitions.
- Animation blending.

Initial animations:

- Idle.
- Walking.
- Running.
- Jumping.
- Crawling.
- Lying down.

Future possibilities:

- Kicking.
- Melee attacks.
- Shooting.
- Reloading.
- Recoil.
- Death reactions.

Support independent upper-body and lower-body animation where practical. For example, a character should be able to run while aiming and shooting.

Weapon aiming should not require redrawing the entire character animation.

## **6. Ragdoll System**

The same rig definition must be reusable for physics-driven ragdolls. Animation and physics must remain separate systems.

Normal state:

```plaintext
AnimationSystem
      |
      v
Bone transformations
      |
      v
SkeletonRenderer
```

Dead state:

```plaintext
RagdollSystem
      |
      v
Physical bodies and joints
      |
      v
Bone transformations
      |
      v
SkeletonRenderer
```

The renderer should not depend on whether bone transformations originate from animation or physics.

### **Death transition**

When an entity dies:

1. Disable its active character-control systems.
2. Preserve its entity ID.
3. Preserve the current skeleton pose.
4. Initialize ragdoll bodies from current bone positions and orientations.
5. Transfer relevant velocity.
6. Activate physics-driven control.
7. Keep the same entity identity.

The existing entity collider must not duplicate ragdoll collision geometry.

Ragdolls should interact with bullets, explosions, walls, other physical objects and other ragdolls.

The dead character remains an ECS entity under its original ID. Its active system membership changes.

Conceptually:

```plaintext
ALIVE ENTITY
  MovementSystem
  AnimationSystem
  CombatSystem

       DEATH

DEAD ENTITY
  RagdollSystem
  PhysicsSystem
```

Do not create unnecessary replacement entities or move the character to an unrelated position.

Respect the physics world's update lifecycle. Create and destroy physics bodies safely, outside an active physics step. Follow the teardown rules in `game/ARCHITECTURE.md`.

## **7. Gameplay Integration**

Integrate the feature through the existing gameplay pipeline.

- Register animation and ragdoll systems through the gameplay session, following the established system-runner interface and execution order.
- Systems operate on the ECS world and receive the shared context.
- Keep system ordering explicit; do not make the ECS runner infer dependencies or gameplay order.
- Keep Lobby, UI and state-specific implementation details out of gameplay systems.
- States may provide input or session context, but must not own animation or ragdoll rules.

Do not bypass the existing session/pipeline to create a separate update loop for this feature.

## **8. Performance Requirements**

Performance is a primary requirement. Target hardware includes relatively modest CPUs, so avoid unnecessary calculations and allocations.

Consider:

- Fixed-timestep animation updates.
- Configurable animation update frequency.
- Cached bone transformations.
- Reusable meshes.
- SpriteBatch where beneficial.
- Texture atlases.
- Avoiding unnecessary mesh recreation.
- Skipping or reducing animation updates for distant entities.
- Freezing or removing old ragdolls.
- Limiting active physics simulation.

Potential animation update frequencies:

- Player: 60 Hz.
- Nearby NPCs: 30–60 Hz.
- Distant NPCs: reduced frequency.

These are initial targets, not fixed requirements. Rendering may continue every frame while animation calculations run less frequently.

Ragdoll simulation may be more expensive than ordinary skeletal animation and must be profiled separately.

Do not optimize based on assumptions alone. Measure the actual cost before introducing complexity.

## **9. Development Phases**

Do not implement the complete system simultaneously.

**Phase 1 — Skeleton foundation**

- Define the humanoid hierarchy.
- Implement parent-child transformations.
- Implement pivots and anchors.
- Render simple geometric placeholders.

**Phase 2 — Rigid sprite attachments**

- Load character artwork.
- Attach sprites to bones.
- Implement rotation and positioning.
- Test interchangeable equipment.

**Phase 3 — Animation**

- Implement pose definitions.
- Implement interpolation.
- Implement idle, walking, running and jumping.
- Test independent aiming.

**Phase 4 — Mesh deformation**

- Implement custom LÖVE meshes.
- Implement vertex transformations.
- Investigate skinning weights.
- Test hybrid rendering.

**Phase 5 — Physics integration**

- Create ragdoll bodies and joints.
- Map physical bodies to skeleton bones.
- Transfer animated poses into physics.
- Test environmental interactions.

**Phase 6 — Optimization**

- Profile animation calculations.
- Profile rendering and batching.
- Profile ragdoll physics.
- Introduce update-frequency management.
- Optimize only where measurements justify it.

## **10. Design Principles**

- One skeleton definition can serve multiple characters.
- Animation data remains independent of character artwork.
- Rendering remains independent of animation calculations.
- Ragdoll physics reuses the anatomical rig.
- The same entity ID survives the alive-to-dead transition.
- Rigid sprites and deformable meshes can coexist.
- Avoid unnecessary OOP/metatable indirection.
- Prefer straightforward ECS-compatible data structures.
- Avoid premature generalization beyond humanoid characters.
- Maintain performance as a priority throughout development.
- Keep feature-specific logic in Gameplay, shared infrastructure in Core and generic entity management in ECS.

## **11. Definition of Success**

A single humanoid character can:

1. Walk, run, jump, crawl and lie down.
2. Aim and shoot independently of lower-body movement.
3. Use interchangeable character artwork and equipment.
4. Render through a combination of rigid sprites and deformable meshes.
5. Die without losing its entity identity.
6. Transition into a physics-driven ragdoll.
7. React naturally to bullets, explosions and environmental collisions.

The system should be reusable for different humanoid characters without duplicating its underlying animation and physics architecture.

**Final principle: One anatomical rig, multiple visual representations, multiple control systems.**