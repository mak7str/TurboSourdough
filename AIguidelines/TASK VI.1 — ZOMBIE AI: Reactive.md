ZOMBIE AI: REACTIVE

Complete redesign and implementation from scratch
OBJECTIVE
Abandon the existing zombie AI implementation and rebuild it using a structured, sectional approach.
The current implementation produces unstable and unpredictable behaviour:
Zombies repeatedly jump while pursuing the player.
Zombies fail to change posture when necessary.
Zombies don't jump off platforms at the appropriate time.
Zombies struggle and slip on slopes.
Zombies get stuck or behave incorrectly where two solid objects or platforms meet.
Zombies repeatedly attempt physically impossible movements.
AI decisions and physical movement appear too tightly coupled.
We need predictable, reliable enemy behaviour before introducing more sophisticated intelligence.
Do not attempt to repair the existing zombie_ai.lua. Rebuild its functionality from scratch.
This task establishes a reliable reactive AI foundation. Do not implement the advanced projective pathfinding system from TASK VI.2 here.

SECTION I — ARCHITECTURE
Separate three responsibilities:
1. Decision-making
Determines what the zombie wants to accomplish.
Evaluates the player's relative position.
Selects movement intentions.
Controls alert and pursuit behaviour.
2. Navigation
Determines how the zombie can reach its target.
Evaluates platforms, edges, obstacles and possible routes.
Avoids repeatedly attempting impossible movements.
Selects appropriate movement sequences.
3. Locomotion
Executes movement intentions.
Handles walking, running, jumping, falling, landing and posture.
Communicates physical movement results back to AI.
AI must not directly replace or bypass existing physics and collision systems.
Keep the implementation consistent with the project's existing ECS architecture and ID-based entity management.
Do not introduce unnecessary abstractions or a complicated navigation framework.

SECTION II — PLAYER DETECTION AND ALERT
Replace simple radius-only detection with a directional vision prototype.
Vision geometry
Use a triangle or cone-shaped detection area.
The projection must follow the zombie's position and facing direction.
Preserve the existing sightRadius as the maximum detection distance.
The player must be inside the vision area to trigger initial detection.
Investigate basic obstacle occlusion if the existing collision architecture supports it without unnecessary modifications.
Alert behaviour
Zombie initially remains unalerted.
Player enters its vision area and the zombie becomes alerted.
Once alerted, the zombie continues pursuing while the player remains inside sightRadius.
The zombie becomes unalerted when the player escapes that radius.
Do not require the player to remain inside the vision cone throughout pursuit.
This prevents a zombie from immediately forgetting the player simply because the player moves behind it.
Debug visualization
Draw the actual vision triangle/cone:
White color.
33% opacity.
Follows the zombie's position and facing direction.
Uses the existing sightRadius.
Make the visualization toggleable through a configuration variable.
Do not implement sophisticated perception or the scanner architecture planned for TASK VI.2.

SECTION III — MOVEMENT STATE MACHINE
Introduce explicit movement states:
IDLE
WALKING
RUNNING
CROUCHING
PREPARING_JUMP
JUMPING
FALLING
LANDING
STUCK
Define explicit transition conditions.
Examples:
JUMPING → FALLING when vertical velocity indicates descent.
FALLING → LANDING when ground contact is confirmed.
LANDING → WALKING/RUNNING when landing recovery finishes.
Any appropriate movement state → STUCK when movement repeatedly fails despite an active movement intention.
Important requirements:
Never repeatedly initiate jumps while already airborne.
Do not initiate another jump before the previous jump has been completed.
Prevent repeated jump commands caused by persistent vertical distance between zombie and player.
Landing must be confirmed through actual collision/ground detection.
State transitions must not oscillate between states every frame.
Jump decisions must depend on navigation, not merely vertical distance to the player.
Do not introduce arbitrary long cooldowns to conceal underlying movement problems.

SECTION IV — SEQUENTIAL MOVEMENT AND ACTION PRIORITIES
Zombie behaviour must follow deliberate action sequences rather than repeatedly attempting several actions simultaneously.
Gap traversal
When approaching a gap:
Determine whether the gap requires jumping.
Check whether jumping is physically possible using existing movement parameters and available collision information.
Initiate one jump.
Complete the jump and confirm landing.
Resume pursuit.
Do not issue additional jump commands while airborne or before the previous jump has been completed.
Obstacle handling and posture escalation
When the zombie encounters a horizontal obstacle and cannot make progress:
First determine whether the obstacle can be passed by crouching.
If crouching is insufficient, evaluate whether laying down provides enough clearance.
If laying down is also insufficient, stop attempting to push through the obstacle and reconsider the route.
Once the zombie has passed the obstacle, restore its posture in a safe sequence: laying → crouching → standing.
Important posture rules
Use actual obstacle clearance and collision information to determine whether a posture can pass.
Do not switch posture repeatedly while the zombie is still blocked.
Confirm movement progress after each posture change.
Never attempt to stand up when insufficient headroom exists.
If the zombie cannot return to a previous posture because of overhead geometry, keep the lowest valid posture and reassess its surroundings.
Do not force posture changes that are physically impossible.
The objective is intelligent sequential behaviour, not a literal hardcoded sequence of actions.
If a better decision-making method exists within the current architecture, use it.

SECTION V — PHYSICAL MOVEMENT
Investigate and stabilise the interaction between zombie movement and existing physics.
Slopes
Maintain stable ground contact.
Prevent unnecessary vertical corrections.
Avoid slipping or struggling in place.
Handle transitions between flat surfaces and slopes.
Platform intersections
Investigate collision resolution at adjacent platform boundaries.
Prevent zombies from getting caught between neighbouring solid objects.
Ensure ground detection remains stable across platform seams.
Obstacles
Detect blocked horizontal movement.
Avoid continuously pushing against an obstacle.
Communicate blocked movement to navigation.
Do not independently reinvent the physics engine. Reuse and improve existing systems where appropriate.

SECTION VI — PLAYER PURSUIT
Implement basic pursuit using movement intentions.
Evaluate:
Horizontal distance.
Vertical distance.
Relative platform position.
Obstacles.
Available movement routes.
Current movement and posture state.
Basic behaviour:
Player on the same platform: approach the player.
Player above: evaluate whether an upward route exists.
Player below: evaluate whether a safe drop or downward route exists.
Obstacle blocks movement: evaluate posture changes or alternative movement intentions.
Target is unreachable: stop repeatedly attempting impossible movements.
Do not use vertical distance alone as a reason to jump.
Pursuit must respect the sequential action priorities defined in SECTION IV.

SECTION VII — PLATFORM NAVIGATION
Investigate the feasibility of a simple platform navigation graph.
Potential structure:
Platforms represent nodes.
Possible jumps represent directed connections.
Drops represent downward connections.
Each connection contains relevant movement constraints.
Navigation should eventually allow zombies to select a reachable platform rather than blindly chasing the player's coordinates.
However, do not introduce unnecessarily complicated pathfinding.
Start with the simplest reliable implementation compatible with the existing level and collision architecture.
Advanced predictive navigation and projective scanners belong to TASK VI.2.

SECTION VIII — STUCK DETECTION
Implement genuine movement failure detection.
A zombie should be considered stuck when:
It has an active movement intention.
Its movement is blocked or ineffective.
Its position remains practically unchanged for a defined period.
Possible responses:
Stop the current movement intention.
Reevaluate the obstacle or route.
Try an appropriate alternative posture.
Select an alternative action.
Abandon an unreachable target when appropriate.
Avoid infinite jump attempts and endless collision pushing.
Stuck detection must distinguish between:
Intentional waiting.
Jumping.
Falling.
Landing.
Posture transitions.
Actual movement failure.
Do not interpret every period of low horizontal velocity as being stuck.

SECTION IX — DEBUGGING
Provide temporary debugging information for zombie entities.
Expose:
Current AI state.
Current movement state.
Horizontal and vertical velocity.
Grounded status.
Current target.
Intended movement direction.
Current posture.
Jump status.
Navigation target.
Alert status.
Vision detection status.
Stuck detection status.
Where practical, draw visual debugging elements for:
Collision boundaries.
Ground detection.
Vision triangle/cone.
Target position.
Navigation connections.
Intended jump trajectory.
Reuse existing debug infrastructure if available.
Vision visualization must follow the requirements in SECTION II.

IMPLEMENTATION RULES
Inspect the complete existing zombie implementation and all relevant dependencies before modifying anything.
Inspect movement, physics, collision, posture and ECS integration.
Identify which existing systems can be reused.
Treat the current zombie_ai.lua as obsolete implementation logic.
Rebuild AI functionality from scratch without preserving its flawed decision-making structure.
Do not duplicate existing physics, movement or collision functionality.
Do not modify unrelated gameplay systems.
Keep responsibilities separated into maintainable modules where justified by the existing project architecture.
Do not introduce unnecessary abstractions or speculative functionality.
Preserve compatibility with existing enemy spawning, entity IDs and animation systems.
Do not implement TASK VI.2 projective scanners or advanced perception in this task.
Do not claim that a behaviour works without testing it.

IMPLEMENTATION ORDER
Work sequentially:
I. Architecture inspection and dependency mapping.
II. Reliable ground movement, slopes and collision handling.
III. Jumping, falling and landing.
IV. Posture management and sequential action priorities.
V. Player detection and alert behaviour.
VI. Basic player pursuit.
VII. Platform navigation.
VIII. Stuck detection and debugging.
Do not treat later sections as completed simply because their code exists. Verify actual behaviour before proceeding.

ACCEPTANCE CRITERIA
The implementation is successful when:
Zombies can walk and run without unstable movement.
Zombies negotiate slopes reliably.
Zombies do not get trapped at ordinary platform intersections.
Zombies execute jumps without repeated airborne jump commands.
Zombies transition correctly between jumping, falling and landing.
Zombies do not repeatedly jump when chasing vertically positioned players.
Zombies detect players using directional vision.
Zombies remain alerted while the player is within the existing sight radius.
Zombies become unalerted when the player escapes that radius.
Zombies change posture appropriately when encountering suitable obstacles.
Zombies restore posture safely after passing obstacles.
Zombies approach players without blindly chasing vertical coordinates.
Zombies do not endlessly jump against unreachable platforms.
Zombies recognise blocked movement and reconsider their intentions.
AI decisions remain separated from physical movement execution.
Existing ECS and gameplay integration remain functional.

FINAL REPORT
After implementation, provide:
New architecture and module structure.
Files created, modified and removed.
Explanation of how AI, navigation and locomotion communicate.
Explanation of the movement state machine and sequential action priorities.
Implemented functionality versus deferred functionality.
Known limitations.
Tests performed and their results.
Do not claim successful behaviour based solely on code inspection. Clearly distinguish verified functionality from untested assumptions.

