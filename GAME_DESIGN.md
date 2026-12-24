# Last One Standing: a quiz race

One direction, settled 2026-12-23. New ideas have to serve this loop, not replace it.

## The loop

1. In the lobby, players vote for the next quiz by standing on its pad. Then everyone lines
   up at the start of the course. A player on their own races one bot; with two or more players there are none.
2. A question appears, and everyone races through four segments of parkour to reach it: a
   fork into four parkour lanes, one for each answer. You answer by jumping down a lane, then
   the race to the next question starts.
3. Where you are when time runs out is your answer. Wrong lanes
   drop out from under you, or turn red-hot and kill on touch where the parkour has hot
   bars. No answer yet, and you are flung off the course.
4. The right bay opens onto the next stage. Nine questions, getting harder and faster.
5. The last stage has no question: first over the finish line is the last one standing.

## Principles

- **Your feet answer.** No answer buttons, ever.
- **Parkour costs time, the quiz costs the race.** A fall sends you to the last
  checkpoint (four a stage); only a wrong or late answer, or losing the sprint, puts you out.
- **The reveal is one moment.** Wrong lanes act only when time runs out, so nobody can wait
  and copy whoever survived.
- **Always exactly one winner.** If nobody is right, everybody moves on.
- **The server decides.** Clients never receive the right answer before the bays lock.
- **It feels like the "Run" games** (Run 1 to 3, Speed Run 4): fast, always forward, over
  chunky blocks standing in open water, holes, tunnels you run up the walls of, cracked tiles
  that fall behind you and boost pads. The course winds from side to side, climbs and dives
  (`src/shared/Track.luau`), so you see where you are going next. New parkour is laid for every race, harder with every stage.
- **Look:** a bright, wide low-poly valley of water and islands, through five worlds: Meadow, Desert,
  Blossom, Snow, Twilight. Two stages each.

Tuning lives in `src/shared/Config.luau`, questions in `src/server/Questions/`,
sounds in `src/shared/Sounds.luau`.
