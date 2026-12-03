# GPU sweep: Strata vs Basalt, one rig, one card at a time

All cards below were tested in the **same machine** (E5-2660 v3, 20 threads,
31 GiB DDR4, NVMe Gen3) with the **same model files** (Qwen3.8-Flash-Next;
Strata GGUF IQ3_S / IQ2_XS packs, Basalt UD IQ3_XXS / IQ2_XS packs), the
same profiles, the same client-side probes (wall clock, English prompts),
and 1 Hz telemetry (GPU watts/clock/temp, VRAM, NVMe, RAM, swap, CPU temp).
The only variable is the card. Swap order and downtime are logged.

Cards: RTX 3050 8G · RTX 3060 12G · RTX 3060 Ti 8G · RTX 5050 8G ·
RTX 5060 Ti 8G · Tesla P100 16G.

## Protocol per card (identical 8 runs)

| arm | engine | model | config |
|---|---|---|---|
| strata | Strata 0.1.72 | IQ3_S, ctx 64k | stock: mmap experts |
| basalt | Basalt | IQ3_XXS, ctx 64k | resident experts |
| strata-tuned | Strata | IQ3_S, ctx 64k | resident 16 GiB + route prior 1.5 + headroom 8 |
| strata-iq2xs | Strata | IQ2_XS, ctx 64k | same tuned recipe |
| basalt-iq2xs | Basalt | IQ2_XS, ctx 64k | resident experts |
| strata-iq2xs-t2 | Strata | IQ2_XS, ctx 64k | tuned + `STRATA_ROUTE_TAIL_SKIP=7` |
| strata-iq2xs-128k | Strata | IQ2_XS, ctx 128k | t2 recipe |
| strata-iq2xs-256k | Strata | IQ2_XS, ctx 256k | t2 recipe |

## Matrix (pure decode tok/s at 4k ctx — the "how fast does it type" number)

| card | IQ3_S Strata (stock→tuned) | IQ3_XXS Basalt | IQ2_XS Strata (→+tail-skip) | IQ2_XS Basalt | VRAM peak (256k arm) | RAM peak | verdict |
|---|---|---|---|---|---|---|---|
| RTX 5050 8G | 8.5 → 12.9 | 12.4 | 26.6 → **31.4** | 15.6 | 7 668 MiB | 23.1 GiB | best config 31 tok/s; 256k context works (KV spills to RAM) |
| RTX 3060 Ti 8G | in progress | n/a — Basalt 0.6.2 refuses sm_86 (needs sm_120) | in progress | n/a (same) | | | |
| RTX 3060 12G | pending | | | | | | |
| RTX 3050 8G | pending | | | | | | |
| RTX 5060 Ti 8G | pending | | | | | | |
| Tesla P100 16G | pending | | | | | | |

Deeper per-card numbers (prefill ladder, warm decode, needle recall, power
and thermals) live in `results/<card>/` with the card's own README.

## Results folders

- `results/rtx5050/` — complete, see its README for full tables.
