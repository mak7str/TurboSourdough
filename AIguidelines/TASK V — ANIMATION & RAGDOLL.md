1. OBJECTIVE

Develop a reusable, data-driven 2D skeletal animation and ragdoll system for Turbo Sourdough.

The system should replace the need for numerous individually drawn animation frames with reusable skeletal structures and interchangeable sprite/mesh attachments.

It must support:

- Idle, walking, running, jumping, crawling and lying animations.
- Independent weapon aiming and upper-body movement.
- Different characters and interchangeable equipment.
- Physics-driven ragdolls after death.
- Environmental interaction with dead bodies (bullets, explosions, collisions).

Main priorities:

1. Performance.
2. Reusability.
3. Data-driven architecture.
4. ECS compatibility.
5. Visual quality and smooth animation.
6. Compatibility with future multiplayer.

2. CORE ARCHITECTURE

The system must follow the existing ECS philosophy.

Keep data, systems and rendering responsibilities separated.

Proposed structure:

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
  systems/
    skeleton_system.lua
    animation_system.lua
    ragdoll_system.lua

  core/
    skeleton_renderer.lua

This is a proposed structure, subject to refinement.

3. DATA-DRIVEN SKELETON

Skeleton definitions describe anatomy independently of character appearance.

Example: "data/skeletons/humanoid.lua"

Each bone should support:

- Unique identifier.
- Parent relationship.
- Relative position.
- Dimensions.
- Rotation.
- Anchor/pivot point.
- Attachment information.
- Optional child bones.

The skeleton must define the anatomical structure, not contain character-specific artwork or animation sequences.

Character definitions

Character data assigns actual artwork to skeleton attachment placeholders.

For example:

HUMANOID SKELETON
       |
       +-- Soldier artwork
       +-- Zombie artwork
       +-- Civilian artwork
       +-- Custom player artwork

Different characters should reuse compatible skeletons and animations wherever possible.

4. HYBRID RENDERING SYSTEM

The skeleton must support different rendering methods simultaneously.

A. Rigid sprites

Individual sprite attachments with:

- Position.
- Rotation.
- Anchor.
- Scale.

Initially suitable for:

- Head.
- Upper arms.
- Forearms.
- Boots.
- Other rigid equipment.

B. Deformable meshes

A single textured mesh can be influenced by multiple bones.

Potential applications:

- Torso.
- Pelvis.
- Thighs.
- Shins.
- Hands.

Implement mesh deformation through vertex transformations and skinning weights.

Investigate Linear Blend Skinning (LBS).

Important requirement

The skeleton hierarchy must remain independent of rendering type.

A bone can support a rigid sprite attachment or participate in a deformable mesh.

The renderer decides how to draw each attachment.

Do not force the entire character to use one rendering technique.

5. ANIMATION SYSTEM

Animation definitions should be separate data files.

The animation system calculates bone transformations based on:

- Current animation.
- Animation time.
- Character movement state.
- Transitions.
- Animation blending.

Required initial animations:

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

Support independent upper-body and lower-body animation where practical.

For example, the character should be able to run while aiming and shooting.

Weapon aiming should not require redrawing the entire character animation.

6. RAGDOLL SYSTEM

The same rig definition must be reusable for physics-driven ragdolls.

However, animation and physics must remain separate systems.

Normal state

AnimationSystem
      |
      v
Bone transformations
      |
      v
SkeletonRenderer

Dead state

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

The renderer should not care whether bone transformations originate from animation or physics.

Death transition

When an entity dies:

1. Disable its active character-control systems.
2. Preserve its entity ID.
3. Preserve the current skeleton pose.
4. Initialize ragdoll bodies from the current bone positions and orientations.
5. Transfer relevant velocity.
6. Activate physics-driven control.
7. Keep the same entity identity.

The existing entity collider must not duplicate ragdoll collision geometry.

Ragdolls should interact with:

- Bullets.
- Explosions.
- Walls.
- Other physical objects.
- Other ragdolls.

ECS compatibility

The dead character should remain an entity under its original ID.

Its active system membership changes.

Conceptually:

ALIVE ENTITY
  MovementSystem
  AnimationSystem
  CombatSystem

       DEATH

DEAD ENTITY
  RagdollSystem
  PhysicsSystem

Do not create unnecessary replacement entities or teleport the character to an unrelated position.

7. PERFORMANCE REQUIREMENTS

Performance is a primary architectural requirement.

The target hardware includes relatively modest CPUs, so avoid unnecessary calculations and allocations.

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

These are initial targets, not fixed requirements.

Rendering can continue every frame while animation calculations run less frequently.

Ragdoll simulation must be treated as a potentially more expensive subsystem than ordinary skeletal animation.

8. DEVELOPMENT PHASES

Do not implement the complete system simultaneously.

PHASE 1 — Skeleton foundation

- Define humanoid hierarchy.
- Implement parent-child transformations.
- Implement pivots and anchors.
- Render simple geometric placeholders.

PHASE 2 — Rigid sprite attachments

- Load character artwork.
- Attach sprites to bones.
- Implement rotation and positioning.
- Test interchangeable equipment.

PHASE 3 — Animation

- Implement pose definitions.
- Implement interpolation.
- Implement idle, walking, running and jumping.
- Test independent aiming.

PHASE 4 — Mesh deformation

- Implement custom LÖVE meshes.
- Implement vertex transformations.
- Investigate skinning weights.
- Test hybrid rendering.

PHASE 5 — Physics integration

- Create ragdoll bodies and joints.
- Map physical bodies to skeleton bones.
- Transfer animated poses into physics.
- Test environmental interactions.

PHASE 6 — Optimization

- Profile animation calculations.
- Profile rendering and batching.
- Profile ragdoll physics.
- Introduce update-frequency management.
- Optimize only where measurements justify it.

9. DESIGN PRINCIPLES

- One skeleton definition can serve multiple characters.
- Animation data must remain independent of character artwork.
- Rendering must remain independent of animation calculations.
- Ragdoll physics must reuse the anatomical rig.
- The same entity ID survives the alive-to-dead transition.
- Rigid sprites and deformable meshes can coexist.
- Avoid unnecessary OOP/metatable indirection.
- Prefer straightforward ECS-compatible data structures.
- Avoid premature generalization beyond humanoid characters.
- Maintain performance as a priority throughout development.

10. DEFINITION OF SUCCESS

A single humanoid character can:

1. Walk, run, jump, crawl and lie down.
2. Aim and shoot independently of lower-body movement.
3. Use interchangeable character artwork and equipment.
4. Render through a combination of rigid sprites and deformable meshes.
5. Die without losing its entity identity.
6. Transition into a physics-driven ragdoll.
7. React naturally to bullets, explosions and environmental collisions.

The system should be reusable for different humanoid characters without duplicating its underlying animation and physics architecture.

FINAL PRINCIPLE: One anatomical rig, multiple visual representations, multiple control systems.