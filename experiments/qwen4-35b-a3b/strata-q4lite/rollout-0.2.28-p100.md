# Strata 0.2.28 rollout + Qwen4 on Tesla P100 (2026-12-05)

## Control update 0.2.28 (build 0.1.75.0)

Rolled out to three fleet hosts via the release tarball
(`strata-control-0.1.75.0-linux-x86_64.tar.gz`, extracted under
`~/.local/share/strata/terminal/0.1.75.0/`, `current` symlink switched):

- Host A (brain host, RTX 3050 8 GB): `strata-qwen4.service` restarted on
  0.2.28 — health OK, `qwen4-35b-a3b-ud-iq4_xs` answers, 64k context.
- Host B (RTX 5090 Laptop): updated, GPU previously freed by archiving the
  Basalt brain (crontab lines commented `#ARCHIVED-BASALT#`, restore recipe
  kept in `~/basalt-archive/RESTORE.md`).
- Host C (RX 9070 gfx1200): updated to 0.2.28.

## Qwen4 on Tesla P100 via Strata — now possible

Previous blocker: the q4-lite engine shipped in image 0.2.27b was
`0.1.74-linux-x86_64-cuda-cuda13` (sm_75/86/89/120 only) and refused the
P100 (sm_60): "expert geometry is not whole blocks" on the native path.

Fix: release v0.2.26 also ships `strata-q4-lite-0.1.74-linux-x86_64-cuda-cuda12.tar.gz`
with `archs: 60;61;70;75;80;86;89;120` (CUDA 12.9). New image
`strata-local:0.2.28-q4` = control 0.1.75.0 + engine 0.1.73 cuda12 +
q4-lite 0.1.74 cuda12.

Result on Tesla P100 16 GB (served from image 0.2.28-q4, port 8085):

- health: OK, model `qwen4-35b-a3b-ud-iq4-xs-q4lite`, max_context 131072
- VRAM: 15.5 GiB used
- `17*23` -> `391` (correct), 16 tokens / 0.6 s (~26 tok/s incl. prefill)
- Profile: q4-lite pack + native trunk + PLE GGUF IQ4_XS shard,
  `--kv q4_0`, `--expert-cache auto`, `--spec 4`

Caveat: single short request; long-context and needle behavior on sm_60
still to be benched (earlier Pascal runs failed needles above ~94.8k tokens
on the cuda12 engine build from 0.2.27).

Update (2026-12-05): the long-context / needle validation landed — see `p100-module-sweep-0228/` (18 cells, needles found at 64k/128k/256k, `STRATA_SM60_PERF=1` worth +9.9% decode on Pascal).
