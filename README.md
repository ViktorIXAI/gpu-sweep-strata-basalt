# GPU sweep: Strata vs Basalt, one rig, one card at a time

All cards below were tested in the **same machine** (E5-2660 v3, 20 threads,
31 GiB DDR4, NVMe Gen3) with the **same model files** (Qwen3.8-Flash-Next;
Strata GGUF IQ3_S / IQ2_XS packs, Basalt UD IQ3_XXS / IQ2_XS packs), the
same profiles, the same client-side probes (wall clock, English prompts),
and 1 Hz telemetry (GPU watts/clock/temp, VRAM, NVMe, RAM, swap, CPU temp).
The only variable is the card. Swap order and downtime are logged.

See `rig-config.md` for host revisions (rev 2 = dual-channel 64 GB RAM,
new board, from the RTX 5060 Ti onward).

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

Plus a **5-minute sustained thermal soak** on the best config (IQ2_XS +
tail-skip, 3 parallel streams) with 1 Hz capture of GPU temp/power/clock/fan,
CPU package and NVMe temperatures (protocol added on card #2; the RTX 5050
session predates it).

## Matrix (pure decode tok/s at 4k ctx — the "how fast does it type" number)

| card | IQ3_S Strata (stock→tuned) | IQ3_XXS Basalt | IQ2_XS Strata (→+tail-skip) | IQ2_XS Basalt | 5-min soak GPU max | verdict |
|---|---|---|---|---|---|---|
| RTX 5050 8G | 8.5 → 12.9 | 12.4 | 26.6 → **31.4** | 15.6 | — (predates soak) | best config 31 tok/s; 256k context works (KV spills to RAM) |
| RTX 3060 Ti 8G | 9.2 → 14.1 | n/a — engine needs sm_120 | 30.7 → **33.2** | n/a | 65.7 °C @ 171 W, no throttle | beats the 5050 on every Strata arm; cool and silent under load |
| RTX 3060 Ti 8G (rev 2 re-run) | 7.9 -> **22.5** | n/a - engine needs sm_120 | 40.1 -> **41.7** | n/a | 66.2 C @ 190 W, no throttle | rig rev 2 (64 GB dual-channel): tuned IQ3_S decodes 2.4x faster than rev 1; IQ2_XS +26%; context ladder to 256k with needle recall at 224.7k | 
| RTX 3060 12G | pending | | | | | |
| RTX 3050 8G | 8.4 → 12.5 | n/a — engine needs sm_120 | 24.3 → **25.7** | n/a | 63.5 °C @ 110 W, no throttle | slowest of the 8 GB set, but ~80% of the 5050 result at 60% of its power; 256k fits too |
| RTX 5060 Ti 8G | 15.1 → 21.3 | 24.9 | 37.1 → **40.1** | 26.1 | 65.4 °C @ 128 W, no throttle | **park record**; measured on rig rev 2 (64 GB dual-channel) — see rig-config.md |
| Tesla P100 16G | pending | | | | | |

Deeper per-card numbers (prefill ladder, warm decode, needle recall, power
and thermals) live in `results/<card>/` with the card's own README.

## Results folders

- `results/rtx5050/` — complete, see its README for full tables.
- `results/rtx3060ti/` — complete (Basalt arms n/a, engine requires sm_120).
- `results/rtx3050/` — complete (Basalt arms n/a; double-chain anomaly discarded, clean pass published).
- `results/rtx5060ti/` — complete on rig **rev 2**; full Basalt pass; new park record 40.1 tok/s.
- `results/rtx3060ti-rev2/` - re-run on rig rev 2 after card swap; driver 620.73.04; see its README.
