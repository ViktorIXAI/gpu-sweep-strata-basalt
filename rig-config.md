# Rig configuration log (P1001)

Every card in this sweep runs in the same machine. This file versions the
machine itself, so any hardware change is visible next to the numbers it
affects.

## rev 1 — cards RTX 5050, RTX 3060 Ti, RTX 3050 (Oct 2026)

| item | value |
|---|---|
| CPU | Intel Xeon E5-2660 v3 (20 threads, 2.6/3.1 GHz) |
| board | ASUSTeK Z10PA-U8 (previous unit; MAC changed at swap) |
| RAM | 1 × 32 GB DDR4-2133 RDIMM (Hynix) — single channel, ~17 GB/s |
| boot/data disk | 1 TB NVMe |
| GPU | the card under test (all three: 8 GB) |

## rev 2 — from RTX 5060 Ti onward (Dec 2026)

| item | value | delta |
|---|---|---|
| CPU | Intel Xeon E5-2660 v3 (unchanged, verified via lscpu) | — |
| board | ASUSTeK Z10PA-U8 Series (new unit, new MAC `34:97:f6:5b:10:a1`) | replaced |
| RAM | 2 × 32 GB DDR4-2133 RDIMM (Hynix HMA84GR7AFR4N) in DIMM_A1 + DIMM_C1 — **dual channel**, 64 GB total | was 1×32 single channel |
| boot/data disk | Samsung 990 PRO 1 TB | same class |
| LAN IP | changed with the board | — |
| GPU under test | RTX 5060 Ti 8 GB (sm_120, driver 620.73.04) | — |

**Comparability note:** this workload streams model experts from system RAM
over PCIe. rev 2 doubles both RAM capacity (64 vs 32 GB) and memory
bandwidth (dual vs single channel). The 5060 Ti rows therefore measure a
strictly better host; they are not directly comparable with the rev-1 rows
of the 5050 / 3060 Ti / 3050. Re-running rev-1 cards on rev 2 is planned to
separate "card gain" from "memory gain".
