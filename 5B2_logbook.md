# 5B2 Logbook - Programmable FIR Filter for Tiny Tapeout (SKY130)

## Setup 
- Tile Size: 161.00 x 111.52 um, 16493.3 um^2 Core Area.
- Clock 20 ns (50 MHz) default.
- Running on Vulkos (Librelane, sky130A).
- For each individual run, the4 results will be recorded in a table and compared to the previous results. 
- config.json currently uses Vulkos default settings.
- Github will be used for version controlling.

## Overview

| Exp | Design | Utilisation | Setup / hold WS | DRC / LVS | Status |
|---|---|---|---|---|---|
| 1 | v1 fixed 4-tap | 23.8 % | +7.83 / +0.11 ns | 0 / 0 | done |

# Part A: First Design of the 4-TAP FIR Filter: Job 2fb68602
- First ever run with the RTL describing simple 4-Tap FIR filter with fixed inputs and taps. 
- Design consists of 3-register delay, coefficients are fixed, divide by 4 with a bit slice. 

| Metric | Value |
| --|-- |
| Utilisation (std_cell) | 23.8% (3927.52 um^2) |
| Standard Cells | 579 |
| Flip Flops | 32 |
| Timing Repair Buffers (area) and Hold | 43 (427.91 um^2), 19 |
| Clock Tree Buffers (area) | 5 (125.12) |
| Setup Slack (worst, max_ss) | +7.828 ns |
| Hold Slack (worst, min_ff) | +0.111 ns |
| Max Cap and Fanout Violations | 0, 0 |
| Max Slew Violations (max_ss, tt) | 33, 0 |
| DRC, LVS, Antenna Errors | 0, 0, 0 |
| Total Power (Internal and Switching) | 0 mW |
| Routed Wirelength | 6582 um |
| Clocks Per Sample | 1 |

Utilisation at 23.8% means that most of the tile is empty. At the slow corner, the setup time is limited and hold at the fast corner. Next would be to test programmable coefficients, testbench for verification and scale up the number of taps.

## First Run using Programmable FIR Filter: job 09b6b3eb - FAILED
- Multiple Yosys check errors, conflicting drivers on `fir_core.k[31:0]`. `integer k` was used as the loop index in multiple `always` blocks.
- Fixed by using local `integer k` for each named `always` block.

---

# Part B: Architecture 

For the programmable FIR filter, multiple RTL architectures will be designed and evaluated using different numbers of taps. Each architecture `ARCH` will be ran with different number of `NTAPS` where N = 2, 4, 6, 8 until something fails. This allows a systematic bottom up approach.

## Experiment 04: ARCH = 0, NTAPS = 2:  Job 7e3c1e58 - PASSED
- Architecture uses one full 8x8 multiplier per tap. NTAPS is small so design fits on chip.

| Metric | Value |
| --|-- |
| Utilisation (std_cell) | 78.3% (12915 um^2) |
| Standard Cells | 1411 |
| Flip Flops | 64 |
| Timing Repair Buffers (area) and Hold | 120 (1183.64 um^2), 18 |
| Clock Tree Buffers (area) | 9 (225.22 um^2) |
| Setup Slack (worst, max_ss) | +4.35 ns |
| Hold Slack (worst, min_ff) | +0.12 ns |
| Max Cap and Fanout Violations | 0, 0 |
| Max Slew Violations (max_ss, tt) | 373, 0 |
| DRC, LVS, Antenna Errors | 0, 0, 0 |
| Total Power (Internal and Switching) | 0.555 (0.360, 0.195) mW |
| Routed Wirelength | 21672.3 um |
| Clocks Per Sample | 1 |

- Area utilisation increased significantly due to using two multipliers + adder tree. 
- The speed is fast as we have 1 clock per sample and fewest flip flops needed in this architecture so we require little hold buffers.  
- Large amounts of slew violations (373) due to large multiplier nets.
- Next run will test 4 taps, expect over 100% utilisation.

## Experiment 05: ARCH = 0, NTAPS = 4:  Job 463fe342 - FAILED
- As expected, 4 taps does not fit the core. 

| Metric | Value |
| --|-- |
| ERROR | [GPL-0301] Utilization 154.283 % exceeds 100%. |

- Effective utilization: 1.310, so 131 % used at floorplan, 154% at global placement. Therefore, logic alone needs 131 % meaning no placement settings can fix this.
- For architecture 0, max number of taps = 2, multiplier simply too large, must be shared for more taps.
- Next architecture will be one multiplier shared by all taps. (one tap per clock - ARCH 1)

## Experiment 06: ARCH = 1, NTAPS = 2:  job 0863fe8c - PASSED
- New architecture uses one shared multiplier, `idx` counter + 2:1 operand muxes. One tap multiplied per clock.
- Predict that the utilisation % will be roughly one multiplier lower than that of Exp 4.

| Metric | Value |
| --|-- |
| Utilisation (std_cell) | 68.0% (11209.5 um^2) |
| Standard Cells | 1229 |
| Flip Flops | 83 |
| Timing Repair Buffers (area) and Hold | 143 (1403 um^2), 73 |
| Clock Tree Buffers (area) | 30 (343 um^2) |
| Setup Slack (worst, max_ss) | +3.99 ns R-R |
| Hold Slack (worst, min_ff) | +0.11 ns |
| Max Cap and Fanout Violations | 0, 1 |
| Max Slew Violations (max_ss, tt) | 187, 0 |
| DRC, LVS, Antenna Errors | 0, 0, 0 |
| Total Power (Internal and Switching) | 0.631 (0.424, 0.207) mW |
| Routed Wirelength | 19192 um |
| Clocks Per Sample | N + 1 = 3 |

- We can see an area utilisation decrease from 78.3% to 68.0% from architecture 0. Sharing the multiplier saved about 1705 um^2.
- The latency increased, from 1 clock per sample to 3. More FFs were used so therefore more hold buffers and a bigger clock tree. 
- Next test NTAPS = 4.

## Experiment 07: ARCH = 1, NTAPS = 4:  job d1b67e48 - PASSED
- Predict that the logic fits as there is still just one multiplier

| Metric | Value |
| --|-- |
| Utilisation (std_cell) | 85.3% (14074 um^2) |
| Standard Cells | 1512 |
| Flip Flops | 118 |
| Timing Repair Buffers (area) and Hold | 209 (2031 um^2), 120 |
| Clock Tree Buffers (area) | 27 (320.31 um^2) |
| Setup Slack (worst, max_ss) | +0.18 ns R-R |
| Hold Slack (worst, min_ff) | +0.11 ns |
| Max Cap and Fanout Violations | 0, 1 |
| Max Slew Violations (max_ss, tt) | 225, 22 |
| DRC, LVS, Antenna Errors | 0, 0, 0 |
| Total Power (Internal and Switching) | 0.974 (0.606, 0.368) mW |
| Routed Wirelength | 35184 um |
| Clocks Per Sample | N + 1 = 5 |

- Major reduction in utilisation compared to ARCH 0. 154 % down to 85.3 %.
- Setup slack went from +3.99 to +0.18 ns. This is because the critical path contains a 4 to 1 MUX, multiplier, accumulation (adder) in 20 ns clock.
- There is a high switching power (0.368 mW) and we have a first slew violation at tt (22).
- Next, we will test the absolute limit by running NTAPS = 6, expect to fail.

## Experiment 07: ARCH = 1, NTAPS = 6:  job a27cc8a0 - FAILED
- As predicted, the experiment failed at NTAPS = 6.

| Metric | Value |
| --|-- |
| ERROR | [GPL-0301] Detailed placement failed. |
| Utilisation by step | 81.5 % after global placement, 88.7 % after slew/fanout repair, 95.4% with the clock tree |

- Clock tree used up the rest of the area after placement of logic and repair buffers, prediction correct.
- We conclude that for ARCH = 1, the best we can achieve is NTAPS = 4.
- Next architecture, 2, we will get rid of the N:1 MUX and replace with rotating registers past the multiplier (ARCH 2)
 