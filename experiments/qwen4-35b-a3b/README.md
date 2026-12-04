# Qwen4-35B-A3B on Strata — first bring-up log (in progress)

Target: run `Qwen4-35B-A3B` UD-Q4_K_XL at 128k context on P1001 rig rev 2
(RTX 5060 Ti 8 GB, 64 GB dual-channel RAM), engine 0.1.73.

## Files

- Source: `unsloth/Qwen4-35B-A3B-GGUF` / `UD-Q4_K_XL`, two shards.
- Sizes verified byte-for-byte against the HF tree API:
  24,719,106,144 + 11,520,258,240 = **36,239,364,384 B (33.75 GiB)**.
- Landed at `models/Q4_K_XL/` on the rig; both `.done` markers set.

## What works already

- Engine 0.1.73 declares the family: `strata --families` →
  `qwen4exp qwen35moe hy_v4_flash` — the Qwen4 geometry is supported.
- Strata's catalog code knows the family (`setup.py` references
  `qwen4exp`); `shape_engine.py` documents shape engines like
  `strata-q4-lite` fetched through the signed feed; the v0.2.25 base feed
  ships with `models: {}` (no one-click catalog entry yet).

## Blocker found (this attempt)

Tokenizer pack build fails:

```
UnknownPreTokenizer: This model splits text with a rule Strata
doesn't have yet ('qwen4'), so it isn't loaded: running it with the
wrong rule would change what it reads.
```

Full log: `pack-q4.log` (iq_pack first hit `blk.*.weight is Q8_0, but the
engine requires BF16; use --compat-bf16` — fixed — then died in
`strata_tokenizer.py` on the unknown `qwen4` pre-tokenizer rule).

## Blocker 2 (found while serving)

After the pack built, serve died with the engine exiting code 2 on the line:

```
strata generate: native experts: expert geometry is not whole blocks
```

Findings from the v0.2.25 release + source:

- The main Strata engine (0.1.73) declares the family `qwen4exp`, but its
  native-expert tier rejects this GGUF's expert geometry.
- Qwen4 quantized shapes are meant for a dedicated SHAPE engine
  (`strata-q4-lite`, "engine compiled with -DSTRATA_GEOMETRY=q4_lite",
  family `qwen4exp_q4_lite`) — packaging docs describe it, but the v0.2.25
  update feed's `shape_engines` list carries only `hy4`, `inkling2`,
  `ling32`: **the q4-lite engine package is not published yet.**

## Workaround in flight

Trying `UD-IQ4_XS` (32.0 GB total: 20.5 + 11.5 GB shards) — plain-block
quantization instead of K-quant super-blocks, which the native-expert
loader may accept. Same 4-bit class the run asked for. Download started,
pack + profile + serve next, same 128k arm.

## Status

- [x] 4-bit quant downloaded + size-verified
- [x] engine family support confirmed
- [x] blocker identified and logged (tokenizer — patched+round-tripped;
      native-expert geometry — vendor gap, q4-lite shape engine pending)
- [ ] UD-IQ4_XS attempt → serve at 128k → first token/s figures
