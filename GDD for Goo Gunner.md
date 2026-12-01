# **GDD for Goo Gunner**

# **Revision**

Version 1.0 \- 18/09/2026  
Version 1.1 \- 04/11/2026

# **Overview**

*Goo Gunner* is a 2D action-platformer that combines fast-paced movement, precise timing, and creative puzzle-solving. Players take control of **Jerkin**, who has just stolen a high-pressure goo gun from a secretive, multi-billion-dollar corporate government laboratory. With his wife held captive somewhere inside, Jerkin must fight and platform his way through the facility to rescue her.

The laboratory is filled with deadly security robots, hazardous environments, and challenging obstacles. Fortunately, Jerkin's new weapon is more than just a means of defence. The goo gun allows him to shoot enemies and interact with the environment, using its powerful blasts to propel himself through levels, overcome obstacles, and reach otherwise inaccessible areas. Mastering this mechanic is key to surviving the facility.

Goo Gunner takes inspiration from the two successful game *Celeste* and *Portal*. It will have a fast-paced platforming gameplay that is toned down to include physics-based puzzle-solving elements. Hence casual players of the two games will hopefully enjoy this game as well.

# **Development**

Game engine: Godot  
Art style: 2D pixel art, sci-fi lab  
Platform: PC with keyboard and mouse  
Genre: 2D platformer puzzle

# **Game design**

## **Game mechanics**

**Controls:**  
	Using WASD (or arrow keys) and Space, the player can move around and jump.  
	Goo gun is controlled by the mouse. Move the mouse around to aim and left click to shoot. Right click to grab entities near the player.

**Goo gun:**

* When shot, the gun spurts out white goo from the player position to the direction of the mouse and hits a floor/wall/ceiling/entity.  
* The shooting is hit-scan type, has a very short cooldown, and has unlimited ammo. The shot hit range is infinite, and has a small width to prevent wall clipping and give ease of aiming.  
* After each shot the player is propelled in the opposite direction of the aiming. The propelling is essentially a dash/speed up and can be chained to increase player speed indefinitely.  
* When the goo hits a surface, the surrounding area of the hit point becomes sticky. Entities contacting the sticky surface will become stationary, i.e. they stop moving in their desired direction and do not fall off the surface.  
* If the goo hits an entity, it gets pushed by the goo to some destination surface, or hits another entity along the way. A goo shot can hit an unlimited number of entities, after which they all get glued onto some surface the gun was aiming at.  
* A player may also be stuck on a goo surface, they cannot move but can jump/propel out of it.

## **Game progression**

* There will be 10 levels. Each level is placed next to each other so that the player can move between them. The exit of a level is on its left, right, top or bottom and leads to the entrance of the next level. The player moves to the next level in a linear fashion.  
* Game elements/features are introduced gradually so that the player has time to recognize each of them and what they do.  
* The player first learns the movement, then how to use the goo gun. However, the player already has the gun when they start the game, not after passing some checkpoint. Levels 1 and 2 are designed so they can be finished with movement and sticky surfaces only, and level 3 is the first level that requires propulsion.  
* For the last level, during the last part the player uses the gun to propel and reach the wife, then blast through some window, escape the lab and trigger the win screen.  
* The game focuses on puzzle solving and timings. As in, each level is a puzzle, and sometimes a step of solving the puzzle requires you to act quickly.  
* Core loop in each level: player navigates inside the level to find and read the puzzle \-\> player shoots the gun to self-propel or disable robots, or interacts with entities, to access new areas inside the level \-\> repeat until the puzzle room is solved, during which the player may backtrack to previous areas to re-use entities there.

## **Deaths and checkpoints**

The player dies when touching a running robot or being hit by a rocket, or by manual restart. On death, the screen flashes briefly and the player respawns at the last checkpoint, which is the start of the level. Respawning resets the room and the player to a clean state as if the player has just entered the level.  
The player can manually restart the level by pressing R. This is for unintentional softlocks, level practicing, or when the player is just confused by the level. There is no limit on the amount of retries nor time spent in each level, the player can try as many times as they want, as long as they want.  
There is no fall damage, wall crash damage or collision damage. The player dies when they touch a (living) robot/rocket once.

## **Entities**

* Things the player interacts with. Currently there’s a running robot type, a rocket-shooting robot type, door-and-button, and boxes.  
* The running robot hides inside the ground/wall/ceiling and waits until the player is near it to jump out and chase him. The robot is slightly faster than Jerkin. When it is hiding, there is a visual cue of its position. The robot does not go back into hiding mode after chasing the player.  
* The rocket-shooting robot is stationary and shoots rockets towards Jerkin when he is in its sight. It rests for a period of time before shooting, and the rocket is fast enough to (almost) always hit Jerkin when he’s walking, but not when he falls down or propels himself.  
* The door-and-button is for levels with timings. There is a door linked to a button placed close to/far away from the door. When the button is pressed, the door will be opened for a period of time before closing, this period is fixed throughout levels.  
* The boxes and robots can be shot or picked up by the player. When shot, they become immovable, and the robots die. They can be picked up after being shot at, after which they become movable again, though the robots remain dead.

## **Level content**

| Level | Main purpose | New mechanic / challenge |
| :---- | :---- | :---- |
| 1 | Movement tutorial | Movement and jumping |
| 2 | Gun tutorial | Shooting and propulsion |
| 3 | Intro to sticky surfaces | Sticky surfaces |
| 4 | Advanced movement | Chained propulsion |
| 5 | Enemy introduction | Running robot, Rocket robot & Boxes |
| 6 | Environmental puzzles | Using goo to manipulate objects |
| 7 | Timing puzzles | Door & Button |
| 8 | Combined challenges | Multiple enemy types |
| 9 | Advanced puzzles | Combining all mechanics |
| 10 | Finale | Reach wife, escape the lab |

Because there is no upper cap on player speed, the level also has to be designed so that it is extremely hard (but not necessarily impossible) for the player to speed up too much and break the game physics. At the same time, it should often provide space for the player to speed up and make them feel like they can move around freely, and has narrow sections where the player has to plan ahead and aim where to move/shoot.

## **Audio and UI**

	Since there is no health/time/status to be displayed, UI elements can be kept to a minimum: a pause button on the top left of the screen, and a timer on the top right corner.  
	Audio assets will be selected from free sources, which include button presses, basic movement, robot, rocket, goo gun shot, grabbing objects and player death.

## **Online Server**

	The game supports peer-to-peer servers. 2 players can create a room, choose a range of levels to play, and race against each other. The players do not interact with each other, they are in their own separate world and can only see the current position of the other one.

# **Implementation details**

## **Visual & Indicators**

The game takes place in a sci-fi lab so the color palette should follow that theme. The image below is from the game *“Portal: The Flash Version”*, and it shows how our game may look like.![][image1]

| Game element | Color | Reason/Note |
| :---- | :---- | :---- |
| Player | black | Note: can be any color |
| Robots | white/silver with one big red eye. When dead the eye is dark red. | To indicate they are deadly robots (or dead robots) |
| Boxes | white, with gray circle in the middle | Reference to companion cube |
| Ground, Wall, Ceiling, Door | dark blue, with thick horizontal bright cyan lines | Sci-fi lab theme Note: door is thin to differentiate from other wall types |
| Background | light gray | Note: can be generic lab-theme background |
| Button | off: dark red on: red | Note: is on wall, has dotted line connecting to its door |
| Exit | White glow | Exit is placed to the left, right, top or bottom of the level. |

For sizes, denote the base unit to be “block”. The player is 1.5 blocks tall and 1 block wide, the robot is 1x1, the box is 1.5x1.5, and the screen is 32x18.

## **Player’s speed, robot’s speed, and goo gun propulsion**

The numbers are rough estimates and will be changed.

| Speed type | Description | Note |
| :---- | :---- | :---- |
| Player walking speed | 2 blocks/sec | basis for other speed types |
| Player jump | Increase vertical speed by 8 blocks/sec | enough to jump over 1 robot but not 2 does not affect horizontal speed |
| Running robot run speed | 3 blocks/sec | slightly faster than the player |
| Rocket speed | 20 blocks/sec | can catch Jerkin when he is walking, hard to catch when falling, and cannot catch when propelling |
| Free fall | terminal velocity: 9 blocks/sec acceleration: 18 blocks/sec^2 | heavy, not floaty |
| Goo gun acceleration | v\_old: old player velocity v\_new: new player velocity v\_accel: 30 blocks/sec opposite to aim direction v\_new \= v\_old \+ v\_accel | can make player fall faster |
| Deceleration | Decrease horizontal speed 20 blocks/sec^2, until it reaches 10 blocks/sec | cannot be too large that the player cannot accumulate speed consistently |
| Player hits wall/ceil/ground | v\_ortho: player speed orthogonal to the surface v\_new \= v\_old \- 1.6\*v\_ortho  | bounce the player when they propel against the surface |
| Gun cooldown | 0.125 sec | player can click at no more than 8 cps |
| Rocket robot cooldown | 3 sec | 1 single robot can’t spam rocket to player |

## **Running Robot’s AI**

	The robot has 3 modes: wait mode, chase mode and dead mode. It starts at wait mode, switches to chase mode when the player is near it and there is no obstruction between them, and switches to dead mode when being shot at by the goo gun or rocket robot. During wait mode, it hides in the wall/ceil/ground and has a visual cue of its position. During dead mode, it does not do anything and can be grabbed by the player.  
During chase mode, it moves along the surface it is on such that the distance between it and the player always gets smaller. It can climb up/down a wall/ceil/ground/, but only if the distance gets smaller after doing so. It does not fall from the ceiling, nor jump from any surface.  
![][image2]![][image3]  
*Left: robot goes to the edge of the platform, gives up.*  
*Right: robot goes to the edge of the platform, climbs down, and goes to the player.*

# **MVP scope and milestones**

MVP: movement, the full goo gun (fire, stick, pin, propel), running robot, rocket robot, boxes, door-and-button, checkpoints, levels 1-7, win screen, and the 2-player race on built levels.

Full game: levels 8-10 and extra polish.

Milestones: (1) core-loop prototype for the mid-term playtest, (2) all entities working, (3) MVP levels playable, (4) online race working, (5) playtest, balance, build and README.