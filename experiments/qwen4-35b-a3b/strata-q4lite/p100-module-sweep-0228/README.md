# Qwen4-35B-A3B on Tesla P100 — module sweep, Strata 0.2.28 (2026-12-05)

Completes `../rollout-0.2.28-p100.md`: the long-context / needle validation
that was pending for Qwen4 on sm_60, plus the "which modules to toggle for
speed" question. 18 cells, 10 arms, contexts 32k/64k/128k/256k, one fresh
serve instance per cell (cold start each time).

## Rig and engine

- P1001 rev 2: E5-2660 v3 (20 threads), 64 GB DDR4-2133 dual-channel, NVMe 990 PRO 1 TB
- Tesla P100-PCIE-16GB (sm_60), driver 580.196.11
- Image `strata-local:0.2.28-q4`: control 0.2.28 (build 0.1.75.0) +
  q4-lite 0.1.74 **cuda12** (archs 60/61/70/75/80/86/89/120)
- Model: `Qwen4-35B-A3B` UD-IQ4_XS (Unsloth, 2 shards) → trunk split
  (`qwen4_split_gguf.py`) + `iq_pack.py --compat-bf16` + native PLE shard;
  expert profile 40 layers × 256 experts (`make_profile.py --no-base`)
- Base serve config: `--kv q4_0 --expert-cache auto --prefill auto --spec 4
  --spec-min-p 0.5 --kv-grow --prompt-cache-spread --pool-workers 12
  --memory-limit-mib 40960`; experts streamed from system RAM within the
  40 GiB cap; ~15.5 GiB VRAM used on the 16 GB card

## Method (`drivers/bench2.py`)

Synthetic word-soup prompts (seed 12345, 20-word vocabulary), tokens-per-unit
calibrated per run (9.11). Per cell: prefill probe at ctx−2048 tokens with
`max_tokens=16` → TTFT → prefill_tps; decode rate from the same streaming
request. Needle-in-a-haystack (code 73921 at 50% position, `max_tokens=512`)
for ctx ≥ 64k. temperature 0. Raw output: `results/<arm>.txt`; serve logs:
`drivers/progress.log`.

## Results (prefill tok/s / decode tok/s)

| Arm (diff from base) | 32k | 64k | 128k | 256k |
|---|---|---|---|---|
| base (`--spec 4`, kv q4_0, prefill auto) | 798 / 48.9 | 765 / 47.7 | 703 / 45.3 | 618 / 41.7 |
| spec2 (`--spec 2`) | 798 / 49.4 | 765 / 48.1 | — | 618 / 42.1 |
| mtp (`+--mtp <draft>`) | — | 763 / 46.1 | — | 618 / 44.8 |
| kvint8 (`--kv int8`) | — | 777 / 47.7 | — | 624 / 41.5 |
| prefill4096 (`--prefill 4096`) | — | 734 / 47.6 | — | 594 / 41.8 |
| conv0 (`--conversation-cache-mib 0`) | — | 765 / 47.9 | — | — |
| mcp (served without `--offline`, modules on) | — | 765 / 47.4 | — | — |
| noexpertcache (`--expert-cache 0`) | — | 765 / 47.7 | — | — |
| nopcs (no `--prompt-cache-spread`, no `--kv-grow`) | — | 765 / 47.6 | — | — |
| sm60perf0 (`STRATA_SM60_PERF=0`) | — | 765 / 43.4 | — | — |

Needle: 64k found exactly (code 73921) in **all** arms; 128k and 256k found
in base, spec2, mtp, kvint8, prefill4096. spec2 also found the 32k needle
(fit under the window); base 32k needle hit HTTP 400 (prompt+needle overflow
by tokenization jitter) and was not retried — 32k needle otherwise untested.

## Verdict

1. **sm_60 Qwen4 works end-to-end.** Needles found at 64k/128k/256k — the
   Pascal needle wall (>94.8k, cuda12 build from the 0.2.27 era) is gone with
   q4-lite 0.1.74 cuda12.
2. **`STRATA_SM60_PERF=1` is a real lever on Pascal**: decode +9.9%
   (47.7 vs 43.4 @64k). Keep it on (it is the default).
3. **MTP pays only at 256k**: decode +7.4% (44.8 vs 41.7); at 64k it costs
   −3.4% (46.1 vs 47.7). Enable MTP for long-context serving, skip it for
   short contexts.
4. **spec 2 ≈ spec 4**: +0.4–0.6 tok/s decode (~1%), within noise. Keep spec 4.
5. **KV int8 slightly beats q4_0**: prefill +1.0–1.5%, decode neutral, plus
   better KV quality. Reasonable default when the memory budget allows.
6. **`--prefill auto` beats fixed 4096** by 3.6–4.1%. Keep auto.
7. **Not levers on this rig**: conversation-cache size, MCP modules on/off,
   expert-cache on/off, prompt-cache-spread/kv-grow — all within ±0.5% at 64k.

## Context scaling (base arm)

- prefill: 798 → 765 → 703 → 618 tok/s (32k → 256k, −22.6%)
- decode: 48.9 → 47.7 → 45.3 → 41.7 tok/s (−14.7%)
- Same card, same IQ4_XS file, earlier llama.cpp harness (`../../llamacpp/`):
  decode 29.7 tok/s, warm decode ~95k 14.0 tok/s → q4-lite is 1.4–1.6× on
  cold decode and ~3.2× on long-context decode.

## Files

- `results/<arm>.txt` — raw bench output per arm (RESULT / NEEDLE lines)
- `profiles/<arm>-64k.json` — the 10 serve profiles at 64k (ctx variants
  differ only in `--max-context`); `base-64k.json` is the reference
- `drivers/sweep28.sh` — cell driver (docker, one serve per cell)
- `drivers/bench2.py` — bench harness
- `drivers/progress.log` — raw serve/launch log of every cell
