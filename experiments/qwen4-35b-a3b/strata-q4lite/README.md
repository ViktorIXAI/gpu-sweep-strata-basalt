# Qwen4-35B-A3B on Strata 0.2.26 (`strata-q4-lite`) — WORKING

Vendor closed the gap: Strata 0.2.26 (2026-12-04) ships `strata-q4-lite`
0.1.74 serving the Unsloth GGUFs natively. First Qwen4 arm on Strata, same
P1001 rig (RTX 5060 Ti 8 GB, 64 GB dual, E5-2660 v3).

## What it took (manual docker build, all pieces verified on this box)
1. Release assets: `strata-q4-lite-0.1.74-linux-x86_64-cuda-cuda13.tar.gz`
   + `strata-control-0.1.74-linux-x86_64.tar.gz`; image =
   `ghcr.io/niko1221/strata:latest-cuda13` base, terminal replaced with
   control 0.1.74, and the q4 package placed at
   `components/shapes/q4_lite/engine/0.1.74-linux-x86_64-cuda-cuda13/`
   (underscore in the shape name; one package folder inside `engine/`,
   `licenses/` INSIDE that package or the integrity check fails).
2. GGUF: `qwen4_split_gguf.py` (new tool) converts the merged llama.cpp
   file to the trunk view; then `iq_pack.py --compat-bf16`.
3. Run config: `exe=component:strata-q4-lite`, args
   `--pack … --native <trunk.gguf> --ple-gguf <shard2.gguf>
   --expert-cache auto --prefill auto --spec 4 --spec-min-p 0.5
   --max-context 131072 --kv q4_0 --kv-grow --pool-workers 12
   --memory-limit-mib 40960`.
4. The killer: startup verify needs a **profile-filled VRAM expert tier**.
   No profile ships; we generated a neutral ranking with the vendor tool:
   `make_profile.py --no-base --n-layer 40 --n-expert 256`
   (fetched from the repo main branch; 10240 pairs) and passed
   `--expert-profile /data/q4-profile.bin`. Without it the engine prints
   the verify notice and exits 1 — that was the whole wall.

## Numbers (standard harnesses; vs llama.cpp master on the same card/file)
| metric | Strata q4-lite | llama.cpp |
|---|---|---|
| correctness probe | correct, 0.8 s | correct, 11.4 s |
| DECODE 300 @ ~4k | **64.1 tok/s** | 32.0 |
| warm decode 4k / 32k / 64k | 73.5 / 56.1 / 55.3 | 32.0 / 29.5 / 27.0 |
| mixed 40k cold | 13.9 s (2618 tok/s) | 106.3 s (343) |
| mixed 100k cold | **28.5 s (3329)** | 165.2 s (573) |
| warm decode @ ~95k | 69.5 | 14.0 |
| needle @ ~94.8k | found, 7.5 s | found, 171.4 s |

Verdict: q4-lite is 2x decode and 5-6x prefill over llama.cpp with the
same 8 GB card and same IQ4_XS file. MTP (`--spec 4`) is a WIN here
(acceptance path in-engine), unlike the llama.cpp MTP arm which lost speed.
VRAM: 7188 MiB busy, experts stream from RAM over PCIe (6.9 GB/s probe).

## Files
`bench-q4lite.txt` — short-context arm; `bench-q4lite-128k.txt` — depth
arm (40k/100k + needle).
