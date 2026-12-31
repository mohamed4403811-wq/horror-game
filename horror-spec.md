\# Pure Survival Horror — Vertical Slice Spec (Godot 4)

\- \*\*Vibe:\*\* Resident Evil 7 + The Last of Us (Pitch-black tension, stealth, scarce resources, sudden jump scares).

\- \*\*Camera:\*\* First-Person 3D (`CharacterBody3D` + `Camera3D`).

\- \*\*Setting:\*\* One dark abandoned hospital floor (connected corridors + 4 rooms) built initially with clean CSGBox3D / MeshInstance3D greyboxing and dark moody materials.



\## Build Phases (Complete Strictly in Order)



\- \[ ] \*\*Phase 1: Dark Corridor + Player Controller + Flashlight\*\*

&#x20; - Build `res://scenes/main.tscn` with WorldEnvironment (pitch black ambient, dark volumetric fog) and a long L-shaped test corridor with walls, floor, ceiling, and 1 flickering overhead fluorescent light.

&#x20; - Player (`res://scenes/player.tscn`): WASD movement, mouse look (captured cursor, ESC to toggle), Shift to sprint (with stamina bar + louder noise level), Ctrl to crouch (slower, lower camera height, quiet), subtle walking head-bob.

&#x20; - Flashlight (`SpotLight3D` attached to camera): Toggle with `F`, drains battery slowly, subtle hand-sway lag when turning the camera.



\- \[ ] \*\*Phase 2: Jump Scare Trigger System\*\*

&#x20; - Create a reusable `res://scenes/scare\_trigger.tscn` (`Area3D`) that fires ONCE when the player enters.

&#x20; - Support exportable scare types: `LIGHT\_BLOWOUT` (kills nearby light + spark sound), `DOOR\_SLAM` (slams a door behind player), `SHADOW\_FLASH` (brief dark silhouette darting across hallway for 0.4s + camera shake + stinger audio hook).

&#x20; - Place 2 working triggers inside the test corridor.



\- \[ ] \*\*Phase 3: Sound-Driven Stalker Monster AI\*\*

&#x20; - Add `NavigationRegion3D` to the map and create `res://scenes/monster.tscn` (placeholder tall dark humanoid mesh with glowing dim eyes until real 3D model is swapped in).

&#x20; - 3-State Machine: `PATROL` (walks waypoints with heavy 3D spatial footsteps), `INVESTIGATE` (moves to where player sprinted or made noise), `CHASE` (triggered on line-of-sight or flashlight beam; plays screech, chases fast, triggers game-over jumpscare if it catches player).

&#x20; - Flashlight automatically flickers rapidly when the monster is within 12 meters.



\- \[ ] \*\*Phase 4: Survival Loop (Keys, Generator, Scarce Defense, Escape)\*\*

&#x20; - Interaction raycast (`E` key) with minimal HUD prompt ("Press E to pick up").

&#x20; - Goal: Find 3 Fuse items hidden in rooms, insert them into the Generator to power the Exit Elevator, and escape.

&#x20; - Add 1 limited stun tool (e.g., 4 flare/pistol shots total on the map) that stuns the monster for 4 seconds.



