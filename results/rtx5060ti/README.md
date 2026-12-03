# RTX 5060 Ti 8 GB (Blackwell, sm_120) — results

First card measured on **rig rev 2** (see `../../rig-config.md`): same CPU
(E5-2660 v3), new board unit, and **dual-channel 64 GB DDR4-2133** instead
of single-channel 32 GB. These rows are therefore NOT directly comparable
with the rev-1 rows (RTX 5050 / 3060 Ti / 3050); both RAM upgrades directly
feed this workload's expert streaming.

Full protocol: 6 arms + 128k/256k depth + 5-min thermal soak. Basalt ran
again (sm_120 supported).

## Decode (pure generation, 300 tok at ctx 4k)

| arm | decode tok/s |
|---|---|
| Strata IQ3_S stock | 15.1 |
| Strata IQ3_S tuned | 21.3 |
| Basalt IQ3_XXS | 24.9 |
| Strata IQ2_XS tuned | 37.1 |
| Basalt IQ2_XS | 26.1 |
| Strata IQ2_XS tuned + tail-skip | **40.1** — park record |

Prefill ladder (mixed tok/s at 4k/32k/64k): stock 67/400/543; tuned
88/480/641; IQ2_XS 132/607/966; t2 154/660/1010; Basalt IQ3_XXS
66/589/694; Basalt IQ2_XS 124/497/542.

## Context depth (IQ2_XS + tail-skip)

| probe | ctx 128k | ctx 256k |
|---|---|---|
| CTX~40k cold / warm | 36.5k tok in 35.8 s (**1 019 tok/s**), warm 48.4 | — |
| CTX~100k cold / warm | 94.8k tok in 66.4 s (**1 428 tok/s**), warm 64.1 | 94.8k tok in 87.9 s (1 079 tok/s), warm 48.8 |
| CTX~200k cold / warm | — | 194.4k tok in 114.3 s (**1 700 tok/s**), warm 60.8 |
| needle recall | found at 91.9k in 16.9 s (clean probe; 40-token variant again returned empty thinking-budget artifact) | **found at 224.7k depth in 54.1 s** |

## 5-minute thermal soak (IQ2_XS + tail-skip, 3 streams)

| sensor | avg | max |
|---|---|---|
| GPU temperature | 52.2 °C | 65.4 °C |
| GPU power | 92 W | 128 W |
| SM clock | 2 751 MHz | 2 782 MHz (no throttle) |
| fan | 25 % | 33 % |
| CPU package | 45.8 °C | 50.0 °C |
| NVMe | 42 °C | 42 °C |

Soak: 60 tok/s aggregate over 3 streams, 15 requests, 0 errors, 0 swap.
Coolest-running card of the park and its CPU is ~15 °C cooler than on rev 1
(both channels feeding memory instead of one).

## Power and memory (1 Hz telemetry)

| arm | GPU W avg/peak | VRAM MiB avg/peak | RAM peak | swap peak | NVMe read MB/s avg/peak |
|---|---|---|---|---|---|
| Strata stock IQ3_S | 52 / 95 | 7 309 / 7 480 | 10 434 | 0 | 352 / 1 702 |
| Basalt IQ3_XXS | 57 / 93 | 7 158 / 7 160 | 54 790 | 0 | 6 / 62 |
| Strata tuned IQ3_S | 64 / 105 | 7 335 / 7 500 | 24 126 | 0 | 328 / 1 680 |
| Strata IQ2_XS | 73 / 131 | 7 279 / 7 542 | 23 178 | 0 | 269 / 1 540 |
| Basalt IQ2_XS | 59 / 81 | 7 148 / 7 150 | 46 591 | 0 | 5 / 45 |
| Strata IQ2_XS + t2 | 79 / 131 | 7 275 / 7 542 | 23 300 | 0 | 261 / 1 716 |
| Strata IQ2_XS 128k | 97 / 133 | 7 574 / 7 634 | 24 614 | 0 | 108 / 1 653 |
| Strata IQ2_XS 256k | 100 / 134 | 7 630 / 7 672 | 26 354 | 0 | 61 / 1 653 |

## Verdict

**40.1 tok/s best-config decode — a new park record**, and the only card
that never touched swap. The 64 GB dual-channel host changes the game for
both engines: Basalt's resident-expert packs (46–55 GB) now stay fully
RAM-resident — its disk traffic collapses to near zero and its IQ2_XS
decode nearly doubles versus its 32 GB single-channel run on the 5050
(26.1 vs 15.6). Strata keeps the lead (40.1 vs 26.1) and prefill doubles
too (100k prompt in 66 s vs 110–174 s on rev 1). To isolate the card
contribution, re-running the rev-1 cards on rev 2 is recommended — the
3060 Ti at 33.2 single-channel is the obvious candidate.
