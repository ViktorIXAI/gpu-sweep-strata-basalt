# RTX 3050 8 GB (Ampere, sm_86) — results

Same rig, same model files, same protocol as `results/rtx5050/` and
`results/rtx3060ti/`. Client-side wall rates. One anomaly handled: an
accidental double-chain on this card invalidated the first attempt; those
artifacts were deleted and every number here comes from the clean
single-chain pass (marker timeline is strictly sequential).

Basalt arms are **n/a**: v0.6.2 requires sm_120 (see
`results/rtx3060ti/basalt/basalt-sm86-refusal.log` for the engine error on
the same architecture).

## Strata, ctx 64k

| arm | prefill 4k/32k/64k (tok/s mixed) | warm decode 4k/32k/64k | pure decode (300 tok) |
|---|---|---|---|
| stock IQ3_S | 41 / 217 / 290 | 10.6 / 12.6 / 12.1 | 8.4 |
| tuned IQ3_S (resident+prior) | 45 / 239 / 286 | 15.8 / 16.8 / 19.4 | 12.5 |
| IQ2_XS tuned | 83 / 321 / 500 | 36.6 / 34.0 / 32.5 | 24.3 |
| IQ2_XS tuned + tail-skip | 89 / 260 / 478 | 33.1 / 32.9 / 36.9 | **25.7** |

## Context depth (IQ2_XS + tail-skip)

| probe | ctx 128k | ctx 256k |
|---|---|---|
| CTX~40k cold / warm | 36.5k tok in 70.9 s (515 tok/s), warm 28.1 | — |
| CTX~100k cold / warm | 94.8k tok in 143.6 s (660 tok/s), warm 39.5 | 94.8k tok in 174.2 s (544 tok/s), warm 27.2 |
| CTX~200k cold / warm | — | 194.4k tok in 230.6 s (843 tok/s), warm 31.1 |
| needle recall | found at 91.9k in 49.5 s (clean needle file; the 40-token probe variant again returned empty — thinking-budget artifact, not a miss) | **found at 224.7k depth, 96.0 s** |

## 5-minute sustained thermal soak (IQ2_XS + tail-skip, 3 streams)

| sensor | avg | max |
|---|---|---|
| GPU temperature | 55.6 °C | 63.5 °C |
| GPU power | 87.5 W | 109.8 W |
| SM clock | 1 983 MHz | 1 987 MHz (no throttle) |
| fan | 25 % | 34 % |
| GPU utilization | 94.1 % | 100 % |
| CPU package | 54.8 °C | 59.0 °C |
| NVMe | 42.5 °C | 43.9 °C |

Soak throughput: 36 tok/s aggregate, 9 requests, 0 errors, 0 swap.

## Power and memory (1 Hz telemetry)

| arm | GPU W avg/peak | VRAM MiB avg/peak | RAM peak | swap peak | NVMe read MB/s avg/peak |
|---|---|---|---|---|---|
| stock IQ3_S | 55 / 93 | 7 312 / 7 665 | 8 499 | 6 038 | 468 / 1 613 |
| IQ3_S tuned | 60 / 86 | 7 384 / 7 695 | 22 746 | 3 396 | 573 / 1 722 |
| IQ2_XS tuned | 72 / 108 | 7 489 / 7 747 | 20 804 | 2 590 | 584 / 1 573 |
| IQ2_XS + tail-skip | 70 / 108 | 7 492 / 7 733 | 22 506 | 2 550 | 682 / 1 448 |
| IQ2_XS 128k | 84 / 103 | 7 645 / 7 703 | 22 054 | 2 574 | 1 190 / 1 566 |
| IQ2_XS 256k | 86 / 104 | 7 686 / 7 741 | 23 974 | 3 338 | 1 001 / 1 589 |

## Verdict

The 3050 is the slowest 8 GB card so far but the coolest and cheapest to
run: best config decode 25.7 tok/s (vs 31.4 on the 5050, 33.2 on the
3060 Ti) while pulling only 70–110 W and never exceeding 64 °C with the
fan at a third. 256k context fits the same way (KV spills to RAM). For a
budget inference box this card gives ~80% of the flagship result at
~60% of the power draw.
