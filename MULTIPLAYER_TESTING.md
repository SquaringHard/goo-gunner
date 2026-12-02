# Multiplayer (online race): how to test

The online mode is a two-player race. Each player plays their own normal single-player game. Neither player can affect the other's world. You see the opponent only as a see-through **ghost**. The first player to escape with the wife wins.

The five phases are committed separately on `main`, so you can test them one by one, or roll a single phase back with `git revert <commit>`:

| Commit | Phase |
|---|---|
| `8f9dfd5` | 1. Lobby (host / join) |
| `4530ab8` | 2. Race start: Start button, 3-2-1 countdown, no pause |
| `d738331` | 3. Opponent ghost |
| `e67ec1c` | 4. Finish times and win/lose screen |
| `a2b7b9e` | 5. Edge cases: opponent leaves, join timeout |

I tested every phase by running two copies of the game against each other on one machine, without windows. I haven't tested with the mouse and keyboard, or with two computers.

---

## Before you start

- **Reload the scenes in Godot.** If `levels/main.tscn`, `ui/hud.tscn` or `ui/lobby.tscn` are open in the editor, use **Scene → Reload Saved Scene** on each, or **Project → Reload Current Project**. Otherwise the editor may save its old copy over the changes.
- **Check the startup scene.** The game now starts on the menu (`ui/menu.tscn`), not the level. In single player, **Start** still goes straight into the level, as before.

## Run two players on one computer

1. In Godot, open **Debug → Customize Run Instances…**
2. Tick **Enable Multiple Instances** and set the count to **2**.
3. Press **Play**. Two game windows open.
4. In window A, press **Multiplayer → Host**. It shows *"Hosting. Waiting for opponent..."*
5. In window B, press **Multiplayer**, leave the IP as `127.0.0.1`, and press **Join**.
6. Both windows should show **Connected!** Window A also shows a **Start** button.
7. Press **Start** in window A. Both windows load the level and count down **3, 2, 1, GO!** together.

You only have one mouse and keyboard, so click into the window you want to control. The other window keeps running in the background, and you can watch your movement appear there as the ghost.

To turn this off later, untick **Enable Multiple Instances**.

## Test checklist

### Phase 1: Lobby
- [ ] Host, then Join: both show **Connected!**
- [ ] While hosting or joining, the Host and Join buttons are greyed out.
- [ ] **Back** returns to the menu, and the other window shows *"Opponent left"* or *"Host left"*.
- [ ] Close one window while connected: the other window's status updates, and its buttons work again.
- [ ] After *"Opponent left"*, the host has to press **Host** again. That's expected.

### Phase 2: Race start
- [ ] Only the host sees **Start**. The joiner sees *"Waiting for the host to start..."*
- [ ] Both windows count down at the same moment, and both show **GO!**
- [ ] During the countdown nothing moves: not the player, robots or anything else. The timer stays at `00:00.00`.
- [ ] The timer starts at GO.
- [ ] **Esc** does nothing during an online race, and the pause button is hidden.

### Phase 3: Ghost
- [ ] Move in window A: a half-transparent copy of your player moves the same way in window B, and the other way round.
- [ ] The ghost's walk and jump frames and its facing direction match.
- [ ] The ghost is drawn behind your own player.
- [ ] When the opponent dies, the ghost disappears, then jumps straight to the spawn when they respawn.
- [ ] The ghost doesn't interact with anything: you walk through it, and robots ignore it.
- [ ] The ghost only shows when you're both in the same level. Each player's camera follows only their own player.

### Phase 4: Finish
- [ ] Finish (wife in the win zone) in window A first. A shows **You win!**, your time, and *"Opponent: still racing..."*
- [ ] Then finish in window B: B shows **You lose!** with both times. A's screen updates to show B's time.
- [ ] **R** on the result screen returns to the menu.
- [ ] In single player, **R** on the win screen still restarts the level, as before.

### Phase 5: Edge cases
- [ ] Close one window mid-race. The other shows **"Opponent left"** at the top for 3 seconds, and the ghost disappears.
- [ ] Keep playing after that. Finishing shows **You win!** with *"Opponent: left the race"*.
- [ ] Join with nobody hosting. After about 7 seconds it shows **"Couldn't connect"**, and you can try again.
- [ ] Type nonsense into the IP box and press Join. It shows an error instead of crashing.

## Playing on two computers

- **Same home network:**
  1. On the host computer, find its local IP, e.g. `192.168.1.23`. On Linux, run `ip addr`; on Windows, run `ipconfig`.
  2. The joiner types that IP and presses Join.
  3. If it doesn't connect, allow the game, or **UDP port 7777**, through the host's firewall.
- **Over the internet:**
  1. The host forwards **UDP port 7777** on their router to their computer.
  2. The joiner uses the host's public IP.

  A relay or matchmaking service that avoids port forwarding would be a separate, bigger feature.
- **Exported builds:** both players need the same version of the game.

---

## How it works (short)

- **`net/net.gd`** is loaded at startup as `Net` and holds all the networking. Port, ghost update rate, smoothing and the join timeout are constants at the top of the file.
- **Messages sent:** only three kinds go over the network.
  - *start the race* (host to both)
  - *my player's sprite position, frame, facing and visibility* (20 times a second, OK to drop)
  - *I finished in X seconds*
- **What runs locally:** robots, boxes, goo, doors and everything else run only in each player's own game, so nothing else needs syncing.
- **Who wins:** each player's own timer starts at GO, so the lower time wins.
- **UI:**
  - `ui/lobby.tscn` and `ui/lobby.gd`: the lobby screen.
  - `ui/hud.gd` and `ui/hud.tscn`: the countdown, the no-pause rule, the *"Opponent left"* notice and the race results. They use the new `Countdown` and `Notice` labels.

## Numbers you might want to tune

| Where | What | Now |
|---|---|---|
| `ui/hud.gd` `COUNTDOWN` | countdown length | 3 s |
| `ui/hud.gd` `GO_SHOWN` | how long "GO!" stays up | 0.6 s |
| `ui/hud.gd` `NOTICE_TIME` | how long "Opponent left" stays up | 3 s |
| `net/net.gd` `GHOST_ALPHA` | ghost transparency | 0.5 |
| `net/net.gd` `GHOST_SEND_TIME` | time between ghost updates | 0.05 s (20/s) |
| `net/net.gd` `GHOST_SMOOTH` | how fast the ghost catches up | 15 |
| `net/net.gd` `JOIN_TIMEOUT` | how long joining waits | 5000 ms |
| `net/net.gd` `PORT` | network port | 7777 |

## Known limits and things to decide later

- **Load time can shift the start.** The countdown starts as soon as each game finishes loading the level. On one computer both hit GO together; I measured that. On two machines, a slower one could start slightly later, but its own timer also starts later, so the times stay fair.
- **The ghost only shows the player sprite.** The carried box, the wife and the goo shots don't appear on it.
- **No mid-race progress.** You don't see the opponent's level, and nothing happens on your screen when they finish first; you find out on your result screen. You asked for no progress display.
- **No rematch.** You go back to the menu, and the host hosts again.
- **Pausing is impossible online.** Esc and the pause button do nothing in a race.

## Not related to multiplayer, but pending

- **Uncommitted work:** `levels/main.tscn` (the 10 template levels), plus your art and scene changes and several deleted files, are still uncommitted. Commit them when you're happy with them.
- **`robot1.png` isn't committed** while `enemies/enemy.gd` already uses it, so a fresh checkout of the repo would be missing that picture.
