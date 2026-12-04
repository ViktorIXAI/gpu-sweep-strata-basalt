# Qwen4-35B-A3B on llama.cpp (non-Strata engine)

Strata 0.2.25 cannot serve Qwen4 GGUFs (`native experts: expert geometry
is not whole blocks`; the `q4-lite` shape engine is not shipped yet — see
parent README). This arm proves the model DOES run on llama.cpp master.

## Setup
- Engine: `ghcr.io/ggml-org/llama.cpp:server-cuda` (master, builds up to b12973).
  Note: the pinned `server-cuda-b4738` image fails — `unknown model
  architecture: 'qwen4exp'`. Architecture support needs current master.
- Weights: `Qwen4-35B-A3B-UD-IQ4_XS` (32.0 GB, 2 shards; same files as the
  failed Strata attempts — no repack needed).
- Flags: `-c 131072 --flash-attn auto --cache-type-k q4_0 --cache-type-v q4_0`
  (no `-ngl`: the server's auto-fit places ~6.8 GB of weights+KV on the
  8 GB card, experts live in system RAM).
- Host: same machine as the Strata stand (rev 2, 64 GB dual-channel), Strata
  container stopped during measurement to free the GPU.
- n_ctx_slot 131072 accepted; KV unified.

## Results (bench101en / bench_long, identical harness to Strata arms)
| metric | llama.cpp + Qwen4 IQ4_XS |
|---|---|
| answer correctness probe | correct (11.4 s) |
| DECODE 300 tok @ ~4k | **32.0 tok/s** |
| warm decode @4k / 32k / 64k | 32.0 / 29.5 / 27.0 |
| prefill+decode mixed 40k | 343 tok/s (106.3 s) |
| prefill+decode mixed 100k | 573 tok/s (165.2 s) |
| warm decode @ ~95k ctx | 14.0 tok/s |
| needle recall @ ~94.8k | **found** (171.4 s total) |

## Vs Strata Flash-Next on this same card (IQ2_XS + tuned + tail-skip, 0.2.25)
| metric | Strata Qwen3.8 Flash-Next | llama.cpp Qwen4 |
|---|---|---|
| decode @4k | 42.3 tok/s | 32.0 tok/s |
| 40k cold | 35.8 s (1019 tok/s) | 106.3 s (343 tok/s) |
| 100k cold | 66.4 s (1427 tok/s) | 165.2 s (573 tok/s) |
| deep needle | found @224.7k in 54 s | found @94.8k in 171 s |

Verdict: llama.cpp is a working fallback for Qwen4 today (~3x slower than
the tuned Strata Flash-Next baseline, prefill is the weak spot), but for a
fair Qwen4 speed story we still wait for Strata's `q4-lite` engine.

## MTP acceleration module + vision (mmproj), same card
`--mmproj mmproj-F16.gguf` and `-md MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf
--spec-type draft-mtp --spec-draft-n-max 3`:
- **MTP makes it slower here: DECODE 300@4k = 15.0 tok/s** (vs 32.0 plain),
  draft acceptance 0.35 / mean len 2.0 — with experts offloaded to RAM the
  multi-token verification costs more than it wins. Recommendation: run
  WITHOUT MTP on 8 GB cards; retest when the model fits VRAM.
- **Vision works**: synthetic pixel-art test (5 blocky digits, image sent as
  base64 PNG via chat completions) was parsed with visible reasoning over
  the pixel grid; it answered "8676" for truth "82764" — pipeline proven,
  OCR of crude synthetic glyphs imperfect (needs larger token budget for
  its chain-of-thought: 300-1200 reasoning tokens before the answer).
- Both helper files were corrupted by curl resume-on-redirect (HTML stub
  prepended); repaired by splicing the missing 1156-byte GGUF head from a
  ranged fetch. When downloading unsloth files with `-C -`, always verify
  `head -c 4 == GGUF`.

## Reproduce
`bench-llamacpp.txt` (short-ctx arm) and `bench-llamacpp-128k.txt`
(depth arm) are the raw outputs of the standard harnesses.
