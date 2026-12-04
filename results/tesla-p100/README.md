Tesla P100-PCIE-16GB on P1001 rig rev2, driver 580.196.11 (620 does not support Pascal).
Strata 0.2.27 control 0.1.74.2 + stock engine 0.1.73 cuda12 variant (feed lists sm_60): iq2_xs-64k-res stock: DECODE 29.8, CORRECT 3.9s, warm 41.6/44.6/44.2, mixed 99/325/371.
llama.cpp master Qwen4 IQ4_XS 128k: DECODE 29.7, warm 29.6/27.2/26.9, mixed 92/339/363; 40k 117.9s, 100k 281.7s, warm@100k 18.1, needle found 489s.
q4-lite unavailable on Pascal (Blackwell-only kernels); Qwen4 on Strata not possible on this card.

Strata iq2_xs-128k-res on P100 (first pass): 40k cold 52.9s (691), 100k cold 202.6s (468), warm@100k 20.4;
NEEDLE@94.8k returned EMPTY text (not a wrong answer) - retry pass pending.
Retry pass: needle@94.8k EMPTY again (49.7s) - reproducible on P100 with the 128k profile;
64k profile unaffected. Likely KV/host-offload gap in the Pascal (cuda12) build at >64k.
