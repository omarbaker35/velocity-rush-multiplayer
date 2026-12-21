# Recording gameplay and AI demos

## What exists

`landing/public/media/gameplay.mp4` (2:30, 1920×540, H.264) is two separate windows of the
**exported macOS build**, each recorded by Godot's Movie Maker and placed side by side with ffmpeg.
Both racers were driven by the game's built-in bot (`--demo-bot`) so it could be recorded without a
person. Everything else is the shipped game. Covered: LAN room screen, joining, four races
(Solar Shores 1–2, Neon Abyss 1–2), independent cameras/HUDs, results.

Not in it: main menu, character select, a human player. The AI assistant is recorded separately
as `landing/public/media/ai-demo.mp4`. Human-played footage can still be recorded by hand
(checklist below).

## Reproduce the automated recording

```bash
APP="/Applications/Velocity Rush.app/Contents/MacOS/Velocity Rush"   # or: godot --path game
"$APP" --resolution 960x540 --fixed-fps 30 --write-movie /tmp/p1.avi --quit-after 4800 -- \
  --lan-host --code=RUSH --port=17795 --player-name=Player1 --character=bolt --demo-bot --realtime-pace=30 &
sleep 3
"$APP" --resolution 960x540 --fixed-fps 30 --write-movie /tmp/p2.avi --quit-after 4700 -- \
  --lan-join=127.0.0.1:17795 --code=RUSH --player-name=Player2 --character=umbra --demo-bot --realtime-pace=30
ffmpeg -ss 2.5 -i /tmp/p1.avi -i /tmp/p2.avi -filter_complex "[0:v]scale=960:540[a];[1:v]scale=960:540[b];[a][b]hstack[v]" \
  -map "[v]" -map 0:a -t 150 -c:v libx264 -crf 27 -pix_fmt yuv420p -movflags +faststart -c:a aac gameplay.mp4
```

`--realtime-pace=30` is required. Movie Maker turns off wall-clock sync, which would make a window
run faster than the room server. Do not click inside the windows while recording; they are live.
(A stray click once made window 2 leave and rejoin the room mid-recording.)
`-ss 2.5` aligns the two clips because window 2 started later. Check the race timers match.

## Manual gameplay checklist (OBS / QuickTime, 1–3 min)

1. Boot screen → main menu (show both racers).
2. Character select: Bolt, then Umbra.
3. Multiplayer → LAN / LOCAL → HOST GAME (room code visible).
4. OPEN 2ND GAME WINDOW (or second computer: JOIN GAME with address + code). Arrange windows side by side.
5. Both pick racers, READY, host START RACE. Countdown.
6. Play both windows (or with a friend): show each camera following only its own racer and the other racer visible in the world.
7. Use abilities: Overdrive Boost and Charge Roll (Bolt), Rift Dash (Umbra), springs, a checkpoint.
8. Finish → results screen in both windows → automatic return to the room.
9. Optional: host presses LEAVE ROOM and window 2 shows "The host closed the room."

## AI demo (recorded)

`landing/public/media/ai-demo.mp4` is a real in-game recording of the demo coach. ORBIT answers
with no account, email, or backend. The landing AI section plays this file.

Optional live Claude recording (needs credentials, not required for the demo):

1. Backend with Anthropic credentials: `ant auth login` or `export ANTHROPIC_API_KEY=…`, then
   `cd backend && npm run dev`.
2. Start the game from source (`godot --path game`) so it uses the dev backend at `127.0.0.1:8080`.
   Release builds use `config/production.cfg`; pass `--backend=http://127.0.0.1:8080` to an exported build.
3. Profile → sign in with a real online account if you want the live coach.
4. Main Menu → AI ASSISTANT. Ask "How do I pull off a Charge Roll?" and record the streamed answer.
