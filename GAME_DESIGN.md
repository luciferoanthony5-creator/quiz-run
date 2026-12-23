# Last One Standing: a quiz race

One direction, settled 2026-12-23. New ideas have to serve this loop, not replace it.

## The loop

1. In the lobby, players vote for the next quiz by standing on its pad. Then everyone lines
   up at the start of one straight course. A player on their own races one bot; with two or more players there are none.
2. A question appears. Racers run regular parkour, and the question is built into it: the
   course forks into four parkour lanes, one for each answer. You answer by jumping down a
   lane, then the regular parkour carries on.
3. Where you are when time runs out is your answer. Wrong lanes
   drop out from under you, or turn red-hot and kill on touch where the parkour has hot
   bars. No answer yet, and you are flung off the course.
4. The right bay opens onto the next stage. Nine questions, getting harder and faster.
5. The last stage has no question: first over the finish line is the last one standing.

## Principles

- **Your feet answer.** No answer buttons, ever.
- **Parkour costs time, the quiz costs the race.** A fall sends you to the start of the
  stage; only a wrong or late answer, or losing the sprint, puts you out.
- **The reveal is one moment.** Wrong lanes act only when time runs out, so nobody can wait
  and copy whoever survived.
- **Always exactly one winner.** If nobody is right, everybody moves on.
- **The server decides.** Clients never receive the right answer before the bays lock.
- **Look:** a bright low-poly valley, straight ahead, through five worlds: Meadow, Desert,
  Blossom, Snow, Twilight. Two stages each.

Tuning lives in `src/shared/Config.luau`, questions in `src/server/Questions/`,
sounds in `src/shared/Sounds.luau`.
