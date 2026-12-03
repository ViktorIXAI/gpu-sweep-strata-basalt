# RTX 3060 Ti 8 GB (Ampere, sm_86) — results

Same rig as every card (E5-2660 v3, 31 GiB DDR4, NVMe Gen3), same model
files and profiles as `results/rtx5050/`. Client-side wall rates.

Basalt arms are **not available on this card**: Basalt v0.6.2 refuses to
load — "GPU 0 (RTX 3060 Ti) is sm_86; the main card must be sm_120"
(raw error in `basalt/basalt-sm86-refusal.log`). Per operator decision,
Basalt runs only on the 50-series cards.

## Strata, ctx 64k

| arm | prefill 4k/32k/64k (tok/s mixed) | warm decode 4k/32k/64k | pure decode (300 tok) |
|---|---|---|---|
| stock IQ3_S | 43 / 252 / 352 | 12.2 / 13.0 / 13.4 | 9.2 |
| tuned IQ3_S (resident+prior) | 51 / 286 / 353 | 17.8 / 20.3 / 20.6 | 14.1 |
| IQ2_XS tuned | 115 / 374 / 633 | 45.0 / 42.0 / 41.7 | 30.7 |
| IQ2_XS tuned + tail-skip | 109 / 305 / 594 | 41.7 / 49.5 / 48.3 | **33.2** |

## Context depth (IQ2_XS + tail-skip)

| probe | ctx 128k | ctx 256k |
|---|---|---|
| CTX~40k cold / warm | 36.5k tok in 64.5 s (566 tok/s), warm 35.6 | — |
| CTX~100k cold / warm | 94.8k tok in 122.3 s (775 tok/s), warm 53.0 | 94.8k tok in 146.4 s (648 tok/s), warm 34.4 |
| CTX~200k cold / warm | — | 194.4k tok in 181.9 s (1 069 tok/s), warm 40.3 |
| needle recall | found at 91.9k (41.8 s, prompt-cache warm) — 40-token probe variant returned empty (thinking-budget artifact, see needle file) | **found at 224.7k depth, cold, 74.7 s** |

Warm probes are client-side totals including reasoning tokens; the engine's
own `done` lines in the engine logs are the authoritative rates.

## Power and memory (1 Hz telemetry)

| arm | GPU W avg/peak | VRAM MiB avg/peak | RAM peak | swap peak | NVMe read MB/s avg/peak |
|---|---|---|---|---|---|
| stock IQ3_S | 65 / 131 | 7 076 / 7 665 | 8 444 | 6 372 | 505 / 1 623 |
| IQ2_XS tuned + tail-skip | 87 / 149 | 7 410 / 7 731 | 22 493 | 2 976 | 787 / 1 599 |
| IQ2_XS 128k | 103 / 149 | 7 572 / 7 689 | 23 450 | 3 462 | 1 174 / 1 655 |
| IQ2_XS 256k | 108 / 155 | 7 656 / 7 743 | 24 636 | 3 333 | 1 245 / 1 644 |

## 5-minute sustained thermal soak (IQ2_XS + tail-skip, 3 parallel streams)

300 s continuous generation, 1 Hz capture (`load-rtx3060ti.jsonl`).

| sensor | avg | max |
|---|---|---|
| GPU temperature | 61.8 °C | 65.7 °C |
| GPU power | 138 W | 171 W |
| SM clock | 1 921 MHz | 1 935 MHz (boost ceiling ~1 965 — no thermal throttle) |
| fan | 44 % | 46 % |
| GPU utilization | 94.6 % | 100 % |
| CPU package | 61.9 °C | 65.0 °C |
| NVMe | 47 °C | 47 °C |

Throughput under soak: 52 tok/s aggregate across 3 streams, 13 requests,
zero errors, zero swap. The card runs this workload cold and silent.

## Verdict

The 3060 Ti beats the RTX 5050 on every Strata arm on this rig
(decode 33.2 vs 31.4 at the best config, +6%; IQ3_S tuned 14.1 vs 12.9,
+9%). The bottleneck is PCIe streaming of routed experts from RAM, not GPU
compute — Ampere and Blackwell are equally matched here, so older cards
remain fully competitive for this workload. 256k context fits with KV
spilling to RAM exactly like the 5050.

Caveat: arms ran back-to-back with warm OS page cache, same as the 5050
session; the first (cold) arm of the session is the stock IQ3_S one.
