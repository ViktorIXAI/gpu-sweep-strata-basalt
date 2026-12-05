# Tesla P100-PCIE-16GB — consolidated card report (P1001, 2026-12-05)

Full history of everything measured on this card, in one place: card-level
arms (`results/tesla-p100/`), the Qwen4-35B-A3B module sweep on Strata 0.2.28
(`experiments/qwen4-35b-a3b/strata-q4lite/p100-module-sweep-0228/`), verdicts
and the live service state.

## 1. Rig

| Component | Value |
|---|---|
| Host | P1001, rev 2 |
| Board / CPU | Supermicro Z10PA-U8 / Xeon E5-2660 v3 (20 threads) |
| RAM | 64 GB DDR4-2133, dual-channel (2x32 GB, slots A1+C1) |
| GPU | Tesla P100-PCIE-16GB (GP100, sm_60), HBM2 16 GB |
| Disk | NVMe Samsung 990 PRO 1 TB |
| Driver | 580.196.11 (the nvidia 620 branch does NOT bind Pascal; rollback assets saved on the host before the swap) |

Rig note: expert streaming for MoE is RAM-bandwidth-bound. Cross-revision
comparisons are not direct (see `rig-config.md`).

## 2. Engine versions used on this card

| Engine | Version | Image / build | Models served |
|---|---|---|---|
| Strata stock engine | 0.1.73 (cuda12 variant) | hand-built `strata-local:0.2.27-cuda12`, control 0.1.74.2 | Qwen3.8-Flash-Next iq2_xs |
| Strata q4-lite shape engine | 0.1.74 (cuda12, archs 60/61/70/75/80/86/89/120) | `strata-local:0.2.28-q4`, control 0.2.28 (build 0.1.75.0) | Qwen4-35B-A3B UD-IQ4_XS |
| llama.cpp | master (`server-cuda`) | container fallback | Qwen4-35B-A3B UD-IQ4_XS |
| Basalt | n/a | refuses sm_60 (Blackwell sm_120 only) | — |

The stock cuda12 engine rejects Qwen4 (`native experts: expert geometry is not
whole blocks`) for both the plain native path and the split-trunk +
compat-bf16 pack. Only the separate q4-lite shape loads Qwen4 weights on
Pascal — that is why the Qwen4 phase below runs on Strata 0.2.28 + q4-lite.

## 3. Model family: Qwen3.8-Flash-Next (Strata iq2_xs, stock engine)

### 3.1 Ladder (iq2_xs-64k-res, stock arm)

- CORRECT probe: 3.9 s
- DECODE @4k: **29.8 tok/s**
- WARM decode: **41.6 / 44.6 / 44.2 tok/s** @4k / 32k / 64k (best warm decode in the park at the time)
- Mixed rate: **99 / 325 / 371 tok/s** @4k / 32k / 64k

### 3.2 128k profile (iq2_xs-128k-res)

- 40k cold: 52.9 s (691 tok/s mixed); second pass 40.4 s (904 tok/s mixed)
- 100k cold: 202.6 s (468 tok/s mixed); warm @100k: 20.4 / 41.2 tok/s
- **Defect (cuda12 stock build): needle @94.8k returned EMPTY text twice —
  reproducible; the 64k profile is unaffected.** Suspected KV/host-offload
  gap above 64k in the Pascal cuda12 build. Workaround: stay on the 64k
  profile, or serve Qwen4 via q4-lite (section 4), where the wall is gone.
- KV ceiling: iq2_xs-128k-res with KV q8 fails on a 16 GB card
  (`KV budget 34 GiB needed`) → stock-engine ceiling on this card = 64k profile.

## 4. Model family: Qwen4-35B-A3B UD-IQ4_XS (Unsloth, 2 shards)

### 4.1 Phase A — llama.cpp master fallback (before q4-lite existed for Pascal)

First pass (128k ctx, fa auto, kv q4_0; ~15.2 GB of the 16 GB card used, experts in RAM):

- DECODE @4k: **29.7 tok/s**; rerun with published flags: **28.6 tok/s** (within ~4% — arm reproducible)
- WARM decode: 29.6 / 27.2 / 26.9 tok/s @4k / 32k / 64k (rerun: 29.8 / 28.0 / 26.8)
- Mixed rate: 92 / 339 / 363 tok/s @4k / 32k / 64k
- Long context (published summary): 40k 117.9 s, 100k 281.7 s, warm @100k 18.1 tok/s, needle found (489 s)
- Prefill-only estimates (rerun): ~183 / ~444 / ~409 tok/s @4k / 32k / 64k

### 4.2 Phase B — Strata 0.2.28 + q4-lite 0.1.74 cuda12 (native, module sweep 0228)

Method: synthetic word-soup prompts (seed 12345, calibrated 9.11 tokens/unit),
one fresh serve per cell (cold start), TTFT from a prefill probe at ctx−2048
with max_tokens=16, decode rate from the same streaming request, needle-in-a-
haystack (code 73921 at 50% position) for ctx ≥ 64k, temperature 0.
Base serve: `--kv q4_0 --expert-cache auto --prefill auto --spec 4
--spec-min-p 0.5 --kv-grow --prompt-cache-spread --pool-workers 12
--memory-limit-mib 40960`; experts streamed from system RAM within the 40 GiB
cap; ~15.5 GiB VRAM used on the 16 GB card.

Full ladder (prefill tok/s / decode tok/s, TTFT seconds):

| Arm | 32k | 64k | 128k | 256k |
|---|---|---|---|---|
| base (spec 4, kv q4_0, prefill auto) | 798 / 48.9 (TTFT 38.1) | 765 / 47.7 (82.0) | 703 / 45.3 (181.3) | 618 / 41.7 (415.8) |
| spec2 (`--spec 2`) | 798 / 49.4 (38.1) | 765 / 48.1 (82.0) | HTTP 400 | 618 / 42.1 (415.9) |
| mtp (`+--mtp <draft>`) | — | 763 / 46.1 (82.3) | — | 618 / 44.8 (416.1) |
| kvint8 (`--kv int8`) | — | 777 / 47.7 (80.8) | — | 624 / 41.5 (411.6) |
| prefill4096 (`--prefill 4096`) | — | 734 / 47.6 (85.5) | — | 594 / 41.8 (433.0) |
| conv0 (conversation-cache 0) | — | 765 / 47.9 (82.1) | — | — |
| mcp (modules on) | — | 765 / 47.4 (82.0) | — | — |
| noexpertcache (`--expert-cache 0`) | — | 765 / 47.7 (82.0) | — | — |
| nopcs (no prompt-cache-spread/kv-grow) | — | 765 / 47.6 (82.0) | — | — |
| sm60perf0 (`STRATA_SM60_PERF=0`) | — | 765 / **43.4** (82.0) | — | — |

Needles: 64k found in **all** arms; 128k and 256k found in base, spec2, mtp,
kvint8, prefill4096. (base 32k needle hit HTTP 400 from tokenization jitter
and was not retried.) The Pascal >94.8k needle wall from section 3.2 is GONE
with q4-lite 0.1.74 cuda12.

### 4.3 Module verdicts

1. **sm_60 Qwen4 works end-to-end** on Strata 0.2.28 + q4-lite: needles at
   64k/128k/256k.
2. **`STRATA_SM60_PERF=1` is a real lever on Pascal**: decode +9.9%
   (47.7 vs 43.4 @64k). Keep it on (default).
3. **MTP pays only at 256k**: +7.4% decode (44.8 vs 41.7); at 64k it costs
   −3.4% (46.1 vs 47.7). Enable for long-context serving, skip for short.
4. **spec 2 ≈ spec 4**: +0.4–0.6 tok/s (~1%), within noise. Keep spec 4.
5. **KV int8 slightly beats q4_0**: prefill +1.0–1.5%, decode neutral, better
   KV quality. Reasonable default when the memory budget allows.
6. **`--prefill auto` beats fixed 4096** by 3.6–4.1%. Keep auto.
7. **Not levers on this rig**: conversation-cache size, MCP on/off,
   expert-cache on/off, prompt-cache-spread/kv-grow — all ±0.5% at 64k.

### 4.4 Context scaling (base arm)

- prefill: 798 → 765 → 703 → 618 tok/s (32k → 256k, −22.6%)
- decode: 48.9 → 47.7 → 45.3 → 41.7 tok/s (−14.7%)
- vs llama.cpp on the SAME card and file: q4-lite is 1.4–1.6× on cold decode
  and ~3.2× on long-context decode (llama warm @~95k: 14.0 tok/s).

## 5. Live service state (2026-12-05)

- Container `q4s` (image `strata-local:0.2.28-q4`) serves Qwen4-35B-A3B
  UD-IQ4_XS (`qwen4-35b-a3b-ud-iq4-xs-q4lite`, status loaded) on host port
  **:8085** (NOT :8080 — check `docker ps` port mappings before concluding a
  service is dead).
- Context: **131072 (128k)**, max output 131064.
- Healthcheck: healthy (up 4 h at verification time); `/v1/models` returns the
  model; chat completions reply.
- Disk note: the host root filesystem was at 95% (19 GB free) at the time of
  this report — cleanup pending.

## 6. Card bottom line

A 2020 Pascal card still serves a 35B MoE at 256k context with verified
needle retrieval: 41.7 tok/s decode / 618 tok/s prefill at 256k, 48.9 / 798
at 32k, ~15.5 GiB VRAM with experts streamed from dual-channel DDR4. The
only real config levers are SM60_PERF (+9.9%) and MTP at 256k (+7.4%);
everything else is noise. Basalt never runs here (sm_120 only); llama.cpp
remains a working but ~1.5–3× slower fallback.
