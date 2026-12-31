Review and simplify game/src/gameplay/systems/zombie_ai.lua.
The goal is simple, smooth and believable zombie behaviour. Zombies should pursue the player, navigate basic obstacles, and occasionally react to the player's jumps. Avoid unnecessary complexity.
1. Player tracking
Zombies chase the player whenever detected.
Horizontal distance should not prevent zombies from following the player vertically.
Keep target tracking simple and predictable.
2. Safe one-way platform navigation (AABB)
Zombies should follow the player through one-way AABB platforms, but must not blindly jump into dangerous falls.
Player commitment:
When the player is below a platform, don't immediately make zombies drop through it.
Confirm that the player has actually reached and settled on the lower level.
Use a short confirmation delay.
If the player jumps back onto the original platform, cancel the drop decision.
Don't treat a player merely passing below while airborne as a safe destination.
Drop safety:
Before dropping, check whether there is a reachable landing surface below.
Reject drops exceeding a configurable maximum safe fall distance.
If there is no suitable landing surface, zombies should stay on their current platform.
Re-evaluate the conditions immediately before disabling platform collision.
Group behaviour:
Add a small randomized decision delay per zombie.
Avoid making every zombie drop at exactly the same moment.
Keep the delays short enough that the group still feels responsive.
Collision safety:
Reuse existing one-way platform collision and restoration logic.
Never leave zombies permanently non-collidable with platforms.
Avoid modifying general physics behaviour unless strictly necessary.
3. Basic navigation and jumping
Jump when there is no ground ahead and jumping is appropriate.
Jump over walls only when they are reasonably jumpable.
Do not repeatedly jump against walls that cannot be cleared.
Prevent repeated jump attempts against the same obstacle.
Keep obstacle handling minimal. Do not introduce a complex navigation system.
4. Player-jump reaction
When the player attempts to jump over a zombie, the zombie should sometimes react by jumping towards the player to hit them.
Requirements:
Detect when the player jumps while nearby and moving over or past the zombie.
The zombie may jump towards the player to intercept them.
Do not make this reaction instantaneous every time.
Introduce a small, variable reaction delay to make timing feel natural.
Add a probability of not reacting at all.
Keep reaction delay and reaction probability configurable through simple tuning values.
Avoid excessive jumping or repeated reactions to the same player jump.
The result should feel slightly unpredictable, readable and fair.
Keep this behaviour independent of ordinary obstacle-jumping to prevent conflicting jump decisions.
5. Posture
Temporarily disable AI-controlled ducking and lying down.
Preserve existing player posture mechanics.
Remove unnecessary posture-navigation logic if it is no longer needed by zombie AI.
6. Implementation constraints
Inspect existing physics helpers, movement, jump, spawn and input-related logic before making changes.
Reuse existing systems and data structures wherever possible.
Keep AI decisions separate from physical collision and movement handling.
Do not modify player movement, jump mechanics, stamina, or physics behaviour unless strictly necessary.
Do not introduce behaviour trees, complex navigation, excessive timers, or unnecessary AI states.
Avoid duplicated logic and unnecessary abstractions.
Keep the implementation minimal, readable, predictable and easy to tune.
Keep per-zombie randomized decisions independent. Do not use one shared random decision for the entire group.
7. Expected result
Zombies should:
Chase the player.
Follow the player down through one-way platforms only when the player has committed to the lower level and the drop is safe.
Avoid following temporary player decoys.
Avoid dangerous or excessively high falls.
Make slightly varied decisions instead of moving as one synchronized group.
Jump across gaps.
Jump over obstacles they can clear.
Stop wasting jumps against obstacles they cannot clear.
Sometimes jump towards the player when the player tries to jump over them.
React with varied timing and sometimes choose not to react.
Prioritize smooth, believable behaviour over perfect responsiveness.
Before implementation
Explain the proposed changes first:
Identify existing logic that should be reused.
Identify logic that should be removed or simplified.
Explain how safe drop detection and group variation will work.
Identify any limitations of the existing physics helpers.
Do not modify files until the proposed plan is clear.

