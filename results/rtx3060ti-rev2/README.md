# RTX 3060 Ti 8 GB (Ampere, sm_86) - rev 2 re-run

Re-run of the rev-1 card (`results/rtx3060ti/`) on **rig rev 2**
(see `../../rig-config.md`): same CPU (E5-2660 v3, 20 threads), new board
unit, **dual-channel 64 GB DDR4-2133** (2 x 32 GB RDIMM), NVMe 990 PRO 1 TB,
driver **620.73.04**, engine Strata 0.2.24 (build 0.1.72). Same model files
(Qwen3.8-Flash-Next, IQ3_S / IQ2_XS packs) and profiles as every other card.
Client-side wall rates; the engine's own `done` lines are authoritative.

This re-run resolves the comparability note in `rig-config.md`: it separates
"card gain" from "host memory gain" for the 3060 Ti.

Basalt arms are **not available on this card**: the engine requires sm_120
(refusal log from the rev-1 session: `../rtx3060ti/basalt/basalt-sm86-refusal.log`).

## Strata, ctx 64k ladder

| arm | prefill 4k/32k/64k (tok/s mixed) | warm decode 4k/32k/64k | pure decode (300 tok) |
|---|---|---|---|
| stock IQ3_S | 44 / 284 / 429 | 9.0 / 9.3 / 8.9 | 7.9 |
| tuned IQ3_S (resident+prior) | 93 / 546 / 715 | 26.9 / 30.6 / 28.5 | 22.5 |
| IQ2_XS tuned | 136 / 632 / 945 | 53.3 / 53.9 / 54.1 | 40.1 |
| IQ2_XS tuned + tail-skip | 159 / 680 / 937 | 62.3 / 53.8 / 56.4 | **41.7** |

All four arms passed the correctness probe. Warm probes are client-side totals
including reasoning tokens.

Delta vs rev 1 (same card, single-channel 32 GB, older driver):

| arm | pure decode rev 1 -> rev 2 | prefill @64k rev 1 -> rev 2 |
|---|---|---|
| stock IQ3_S | 9.2 -> 7.9 (noise; experts streamed from RAM either way) | 352 -> 429 |
| tuned IQ3_S | 14.1 -> **22.5 (+60%)** | 353 -> 715 (2x) |
| IQ2_XS tuned | 30.7 -> **40.1 (+31%)** | 633 -> 945 |
| IQ2_XS + tail-skip | 33.2 -> **41.7 (+26%)** | 594 -> 937 |

## Context depth (IQ2_XS + tail-skip recipe)

| probe | ctx 128k | ctx 256k |
|---|---|---|
| CTX~40k cold / warm | 36.5k tok in 39.2 s (931 tok/s), warm 48.5 | - |
| CTX~100k cold / warm | 94.8k tok in 77.1 s (1 229 tok/s), warm 57.6 | 94.8k tok in 93.9 s (1 009 tok/s), warm 44.7 |
| CTX~200k cold / warm | - | 194.4k tok in 122.0 s (1 594 tok/s), warm 58.7 |
| needle recall | 92-token probe **found at 91.9k depth** (27.7 s); the deeper ~94.8k probe variant returned empty (thinking-budget artifact, same as rev 1 - see needle file) | **found at 224.7k depth, cold, 49.0 s** |

## Power and memory (1 Hz telemetry)

| arm | GPU W avg/peak | VRAM MiB avg/peak | RAM peak MiB | swap peak | NVMe read MB/s avg/peak |
|---|---|---|---|---|---|
| stock IQ3_S | 88 / 160 | 7 273 / 7 713 | 9 930 | 0 | 284 / 1 767 |
| tuned IQ3_S | 108 / 168 | 7 324 / 7 695 | 23 306 | 0 | 349 / 1 769 |
| IQ2_XS tuned | 119 / 179 | 7 446 / 7 715 | 22 836 | 0 | 271 / 1 561 |
| IQ2_XS + tail-skip | 124 / 176 | 7 450 / 7 715 | 22 838 | 0 | 260 / 1 727 |
| IQ2_XS 128k | 149 / 181 | 7 639 / 7 703 | 24 301 | 0 | 87 / 1 680 |
| IQ2_XS 256k | 158 / 185 | 7 684 / 7 743 | 25 979 | 0 | 59 / 1 683 |

Zero swap in every arm - the 64 GB dual-channel host holds the expert stream
with room to spare (rev 1's 32 GB single-channel box peaked at ~3 GB swap).

## 5-minute sustained thermal soak (IQ2_XS + tail-skip, 3 parallel streams)

300 s continuous generation, 1 Hz capture (`load-rtx3060ti-rev2.jsonl`),
15 requests / 18 000 tokens, zero errors.

| sensor | avg | max |
|---|---|---|
| GPU temperature | 61.2 C | 66.2 C |
| GPU power | 151.5 W | 189.8 W |
| SM clock | 1 919 MHz | 1 935 MHz (no thermal throttle) |
| fan | 43.5 % | 46 % |
| GPU utilization | 93.8 % | 100 % |
| CPU package | 46.3 C | 51.0 C |
| NVMe | 39.5 C | 41.9 C |

Throughput under soak: 60.0 tok/s aggregate across 3 streams. The card runs
this workload cool and silent.

## Verdict

- **41.7 tok/s pure decode is the best standard-matrix result published in
  this park so far** (previous matrix record 40.1, RTX 5060 Ti rev 2; the
  hand-built-engine version experiment reached 42.3 - see
  `results/rtx5060ti-v0225/`).
- The rev-1 -> rev-2 gain is the host, not the card: dual-channel 64 GB RAM
  lifted tuned IQ3_S decode +60% and IQ2_XS +26-31%, and doubled tuned
  prefill @64k. Stock IQ3_S on 8 GB remains unusable (7.9 tok/s) - experts
  stream over PCIe from RAM regardless of the host.
- 256k context fits with KV spilling to RAM like every other 8 GB card;
  needle found at 224.7k depth, cold.
- Thermals: 66 C max under 5-minute soak, SM pinned at 1 935 MHz, no
  throttle; peak board power ~185 W.