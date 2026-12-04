Qwen4-35B-A3B UD-IQ4_XS on RTX 3050 8GB (rig rev2), quick arms, 2026-12-04.
llama.cpp master (ctx 131072, KV q4_0): DECODE 25.0; warm 24.9/23.8/22.8 @4k/32k/64k; mixed 102/297/330.
Strata 0.2.26b q4-lite (ctx 131072, KV q4_0, MTP spec4, expert-profile): DECODE 48.8; CORRECT 1.0s;
 warm 56.0/47.9/45.5 @4k/32k/64k; mixed 292/843/932; 40k cold 33.5s (1090); 100k cold 69.4s (1366);
 warm decode @~95k 48.2; needle @94.8k found in 17.1s.
q4-lite is ~2x llama.cpp on Ampere too. On this card q4-lite (48.8) beats its 5060Ti decode? no - 5060Ti was 64.1; 3050 = 760f it.
