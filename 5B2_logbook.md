# 5B2 Logbook - Programmable FIR Filter for Tiny Tapeout (SKY130)

## Setup
- Tile size: 161.00 x 111.52 um, 16,493.3 um^2 core area.
- Clock 20 ns (50 MHz) default.
- Running on Vulkos (LibreLane, sky130A).
- For each individual run, the results will be recorded in a table and compared to the previous results.
- Setup slack is taken at the slow corner (max_ss), hold slack at the fast corner (min_ff).
- config.json: Vulkos default settings, except the ones changed from Exp 18 on (one per experiment, given in each entry).
- Power is the tool's estimate with its default switching activity, so it is only for comparing runs.
- GitHub will be used for version control. **GitHub: https://github.com/JustWillHD/5b2-coursework** 

## Overview

| Exp | Design | Utilisation | Setup / hold WS | DRC / LVS | Status |
|---|---|---|---|---|---|
| 1 | v1 fixed 4-tap | 23.8 % | +7.83 / +0.11 ns | 0 / 0 | done |
| 3 | v2, first attempt | n/a | n/a | n/a | failed at Yosys checks (loop variable); fixed |
| 4 | ARCH 0 (direct), N = 2 | 78.3 % | +4.35 / +0.12 ns | 0 / 0 | passed |
| 5 | ARCH 0, N = 4 | 154 % | n/a | n/a | failed: does not fit (GPL-0301) |
| 6 | ARCH 1 (serial MAC), N = 2 | 68.0 % | +3.99 / +0.11 ns | 0 / 0 | passed |
| 7 | ARCH 1, N = 4 | 85.3 % | +0.18 / +0.11 ns | 0 / 0 | passed, almost no setup margin |
| 8 | ARCH 1, N = 6 | (95.4 % at CTS) | n/a | n/a | failed: detailed placement during CTS |
| 9 | ARCH 2 (rotating), N = 2 | 65.8 % | +4.18 / +0.11 ns | 0 / 0 | passed |
| 10 | ARCH 2, N = 4 | 78.1 % | +5.33 / +0.11 ns | 0 / 0 | passed |
| 11 | ARCH 2, N = 6 | (89.8 % before hold repair) | n/a | n/a | failed: detailed placement after hold repair |
| 12 | ARCH 3 (bit-serial), N = 2 | 51.8 % | +4.43 / +0.11 ns | 0 / 0 | passed |
| 13 | ARCH 3, N = 4 | 63.2 % | +4.26 / +0.11 ns | 0 / 0 | passed |
| 14 | ARCH 3, N = 6 | 81.6 % | +1.79 / +0.11 ns | 0 / 0 | passed |
| 15 | ARCH 3, N = 8 | **87.6 %** | +2.54 / +0.11 ns | 0 / 0 | passed (prediction was wrong) |
| 16 | ARCH 3, N = 8, rerun of Exp 15 | 87.6 % | +2.54 / +0.11 ns | 0 / 0 | identical: flow is deterministic |
| 17 | Exp 15 + GAIN pins synchronised | 89.3 % | +4.35 / +0.11 ns | 0 / 0 | worst path now reg-to-reg; slew up (484) |
| 18 | Exp 17 + post-global-routing repair (config) | 89.1 % | +5.63 / +0.11 ns | 0 / 0 | cap fixed, slew 484 -> 391, setup +1.28 ns |
| 19 | Exp 18 + post-routing slew margin 40 % (config) | 87.8 % | +5.66 / +0.12 ns | 0 / 0 | slew 391 -> 221 (tt clean), -206 um^2. |
| 20 | Exp 19 + post-placement slew margin 40 % (config) | 88.6 % | +5.66 / +0.11 ns | 0 / 0 | slew 221 -> 192 but worst slew and area worse, reverted |
| 21 | Exp 19 + routing limited to met4 (config) | 88.3 % | +5.69 / +0.12 ns | 0 / 0 | no met5 |
| 22 | Exp 21 + post-routing slew margin 50 % (config) | 88.0 % | +5.63 / +0.11 ns | 0 / 0 | tt clean, ss slew 247 -> 103. **FINAL DESIGN** |
| 23 | ARCH 3, N = 10 (confirm tap limit) | n/a | n/a | n/a | failed (job ca9f43fc); no results kept |

---

# Part A: First Design of the 4-TAP FIR Filter: 

## Experiment 01:  Job 2fb68602 - PASSED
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
| Total Power (Internal and Switching) | 0 mW (no report) | 
| Routed Wirelength | 6582 um |
| Clocks Per Sample | 1 |

Utilisation at 23.8% means that most of the tile is empty. At the slow corner, the setup time is limited and hold at the fast corner. Next would be to test programmable coefficients, testbench for verification and scale up the number of taps.

## Experiment 02: Testbench and version 2 of the RTL
- Second version of the RTL include signed 8-bit samples, coefficients which are loaded over the pins, handshake, 2 FF synchronisers on the strobes, then round, 2-bit gain and saturate.
- `ARCH` will allow us to pick one of the four architectures using a `generate` block. `NTAPS` allows us to select the tap count.
- ARCH 0: Direct form, N multiplier
- ARCH 1: Serial MAC, 1 multiplier + N:1 muxes
- ARCH 2: Rotating Registers, 1 multiplier, no muxes
- ARCH 3: Rotating Registers + Bit-serial multiplier, 1 adder
- Testbench `test/tb_fir.v` (Icarus): The pins are driven and checks every output against a model of the filter.
- Tests: Reset step, impulse, random at all 4 gains, saturation.
- Run in `test/`: `iverilog -g2012 -o sim -P tb_fir.ARCH=X -P tb_fir.NTAPS=X tb_fir.v ../src/project.v ../src/fir_core.v` then `vvp sim`

| ARCH | N = 2 | N = 4 | N = 6 | N = 8 |
|---|---|---|---|---|
| 0 direct | PASS (97) | PASS (109) | PASS (121) | PASS (133) |
| 1 serial MAC | PASS (97) | PASS (109) | PASS (121) | PASS (133) |
| 2 rotating | PASS (97) | PASS (109) | PASS (121) | PASS (133) |
| 3 bit-serial | PASS (97) | PASS (109) | PASS (121) | PASS (133) |

- Then I deliberately broke a copy of the `fir_core.v` and tested the testbench.

Bug : MSB Partial Product added instead of subtracted 
- Result showed FAIL, 78 of 133 checks failed

Bug : Rounding removed
- Result showed FAIL, 24 of 133 checks failed

Bug : Saturation removed 
- Result showed 40 of 133 checks failed when only the +127 clamp is removed. When both clamps are removed, results showed 70 of 133 checks failed.

All 78 errors comes from the impulses and random tests. 

## Experiment 03: First Run using Programmable FIR Filter: job 09b6b3eb - FAILED
- Multiple Yosys check errors, conflicting drivers on `fir_core.k[31:0]`. `integer k` was used as the loop index in multiple `always` blocks.
- Fixed by using local `integer k` for each named `always` block.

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

## Experiment 08: ARCH = 1, NTAPS = 6:  job a27cc8a0 - FAILED
- As predicted, the experiment failed at NTAPS = 6.

| Metric | Value |
| --|-- |
| ERROR | [DPL-0036] Detailed placement failed. |
| Utilisation by step | 81.5 % after global placement, 88.7 % after slew/fanout repair, 95.4% with the clock tree |

- Clock tree used up the rest of the area after placement of logic and repair buffers, prediction correct.
- We conclude that for ARCH = 1, the best we can achieve is NTAPS = 4.
- Next architecture, 2, we will get rid of the N:1 MUX and replace with rotating registers past the multiplier (ARCH 2)
 
## Experiment 09: ARCH = 2, NTAPS = 2:  job dfef6e2c - PASSED
- Instead of using the N:1 multiplexer to choose the sample and coefficients, we use a rotating registers as two rings past one fixed multiplier input. 
- Prediction is that this will use less area than ARCH 1 slightly.

| Metric | Value |
| --|-- |
| Utilisation (std_cell) | 65.8% (10855.4 um^2) |
| Standard Cells | 1198 |
| Flip Flops | 83 |
| Timing Repair Buffers (area) and Hold | 112 (1114.82 um^2), 37 |
| Clock Tree Buffers (area) | 30 (342.83 um^2) |
| Setup Slack (worst, max_ss) | +4.18 ns, +5.75 ns R-R |
| Hold Slack (worst, min_ff) | +0.11 ns |
| Max Cap and Fanout Violations | 0, 1 |
| Max Slew Violations (max_ss, tt) | 266, 0 |
| DRC, LVS, Antenna Errors | 0, 0, 0 |
| Total Power (Internal and Switching) | 0.712 mW (0.466, 0.247) |
| Routed Wirelength | 19034 um |
| Clocks Per Sample | N + 1 = 3 |

- We find a small decrease in area, 65.8% vs 68% for ARCH 1. This is small because the MUX was only 2:1 for NTAPS = 2, so we will see if using larger NTAPS with ARCH 2 will optimise the area to a higher extent.
- Fewer hold buffers
- Worst slack is no longer the register to register. It is now the GAIN input which is not synchronised yet (to be fixed).
- We are using more power than ARCH 1, 0.7122 vs 0.631 mW as every ring register toggles on each rotation.
- Trying NTAPS = 4 for next run.

## Experiment 10: ARCH = 2, NTAPS = 4:  job 9f44f84e - PASSED
- We predict a similar utilisation to ARCH 1 but slightly less.

| Metric | Value |
| --|-- |
| Utilisation (std_cell) | 78.1% (12882.4 um^2) |
| Standard Cells | 1374 |
| Flip Flops | 118 |
| Timing Repair Buffers (area) and Hold | 178 (1777 um^2), 86 |
| Clock Tree Buffers (area) | 27 (320.31 um^2) |
| Setup Slack (worst, max_ss) | +5.33 ns, +5.52 ns R-R |
| Hold Slack (worst, min_ff) | +0.11 ns |
| Max Cap and Fanout Violations | 0, 1 |
| Max Slew Violations (max_ss, tt) | 361, 0 |
| DRC, LVS, Antenna Errors | 0, 0, 0 |
| Total Power (Internal and Switching) | 0.892 mW (0.582, 0.310) |
| Routed Wirelength | 25903 um |
| Clocks Per Sample | N + 1 = 5 |

- Compared to ARCH 1, we have 78.1 % vs 85.3 %, since removing the 4:1 MUX saved a good amount of area (amount saved grows by N).
- Much larger R-R slack so we can say that the MUX caused the ARCH1's timing problems.
- We do have a lot of slew violations (361) as each ring-enable net drives 32 flip flops.
- Next we try NTAPS = 6, unsure if it will fail or not.

## Experiment 11: ARCH = 2, NTAPS = 6:  job 05d80d03 - FAILED

| Metric | Value |
| --|-- |
| ERROR | [DPL-0036] Detailed placement failed. |
| Utilisation by step | 76.5 % after global placement, 83.2 % after slew/fanout repair and 89.8% after clock tree synthesis |

- The rings are made out of shift registers. Many short paths need hold buffers so they are added after clock tree synthesis when the tile is already almost full.
- We conclude that for ARCH = 2, the best we can achieve is NTAPS = 4.
- Next architecture, 3, we will remove the array multiplier and apply Horner's rule to build each product one bit per clock with an adder (ARCH 3).

## Experiment 12: ARCH = 3, NTAPS = 2:  job 439238b4 - PASSED

- In this architecture, we replaced the multiplier with an adder. Product is built one coefficient bit per clock.
- (Horner: `p = 2p +/- (c[b] ? x : 0)`, MSB subtracted), 8 clocks per tap.

| Metric | Value |
| --|-- |
| Utilisation (std_cell) | 51.8% (8540.7 um^2) |
| Standard Cells | 957 |
| Flip Flops | 102 |
| Timing Repair Buffers (area) and Hold | 119 (1186.1 um^2), 67 |
| Clock Tree Buffers (area) | 27 (320.3 um^2) |
| Setup Slack (worst, max_ss) | +4.43 ns, +7.94 ns R-R |
| Hold Slack (worst, min_ff) | +0.11 ns |
| Max Cap and Fanout Violations | 0, 1 |
| Max Slew Violations (max_ss, tt) | 86, 0 |
| DRC, LVS, Antenna Errors | 0, 0, 0 |
| Total Power (Internal and Switching) | 0.545 mW (0.399, 0.146) |
| Routed Wirelength | 15072 um |
| Clocks Per Sample | 8N + 1 = 17 |

- Big decrease in area, 51.8 % vs 65.8 % for ARCH 2. This is because one multiplier array which we got rid of costs around 14% of the entire core.
- Lowest switching power and slew so far. Adder doesn't glitch like array multiplier.
- Trade-off is the 17 clocks per sample and more flip flops.
- NTAPS = 4 next.

## Experiment 13: ARCH = 3, NTAPS = 4:  job 4121c31e - PASSED

| Metric | Value |
| --|-- |
| Utilisation (std_cell) | 63.2% (10426.2 um^2) |
| Standard Cells | 1131 |
| Flip Flops | 137 |
| Timing Repair Buffers (area) and Hold | 171 (1676.6 um^2), 106 |
| Clock Tree Buffers (area) | 24 (297.8 um^2) |
| Setup Slack (worst, max_ss) | +4.26 ns, R-R |
| Hold Slack (worst, min_ff) | +0.11 ns |
| Max Cap and Fanout Violations | 0, 1 |
| Max Slew Violations (max_ss, tt) | 104, 0 |
| DRC, LVS, Antenna Errors | 0, 0, 0 |
| Total Power (Internal and Switching) | 0.654 mW (0.484, 0.169) |
| Routed Wirelength | 18603 um |
| Clocks Per Sample | 8N + 1 = 33 |

- Compared to all other architectures, this area usage is by far the lowest. Switching power is also half of ARCH 1's.
- Slightly lower reg-reg slack compared to ARCH 2 (+4.26 vs +5.52 ns) since on the last bit of a tap, the Horner will add and then accumulate happens in the same clock.
- NTAPS = 6 next (failed for all other architectures).

## Experiment 14: ARCH = 3, NTAPS = 6:  job 646b5142 - PASSED

| Metric | Value |
| --|-- |
| Utilisation (std_cell) | 81.6% (13459.2 um^2) |
| Standard Cells | 1342 |
| Flip Flops | 172 |
| Timing Repair Buffers (area) and Hold | 241 (2407.3 um^2), 166 |
| Clock Tree Buffers (area) | 61 (1136.1 um^2) |
| Setup Slack (worst, max_ss) | +1.79 ns GAIN input path, R-R is +5.62 ns |
| Hold Slack (worst, min_ff) | +0.11 ns |
| Max Cap and Fanout Violations | 0, 1 |
| Max Slew Violations (max_ss, tt) | 272, 0 |
| DRC, LVS, Antenna Errors | 0, 0, 0 |
| Total Power (Internal and Switching) | 1.21 mW (0.91, 0.29) |
| Routed Wirelength | 32907 um |
| Clocks Per Sample | 8N + 1 = 49 |

- This run again passed because without the multiplier, there is room for the hold buffers and the clock tree. 
- We just encountered the worst setup path, GAIN pin `uio_in[2]` which round/saturate `dout`. GAIN is also unsynchronised so there is metastability risk. Will fix. 
- Large no. of clock tree buffer jump from 24 to 61. Power also jumped from 0.65 to 1.21 mW. 
- Try NTAPS = 8 next but predict it will fail. 

## Experiment 15: ARCH = 3, NTAPS = 8: e390d065 job - PASSED

| Metric | Value |
| --|-- |
| Utilisation (std_cell) | 87.6% (14455 um^2) |
| Standard Cells | 1457 |
| Flip Flops | 204 |
| Timing Repair Buffers (area) and Hold | 286 (2852.7 um^2), 197 |
| Clock Tree Buffers (area) | 29 + 1 inverter (432 um^2) |
| Setup Slack (worst, max_ss) | +2.54 ns GAIN input path, R-R is +4.56 ns |
| Hold Slack (worst, min_ff) | +0.11 ns |
| Max Cap and Fanout Violations | 0, 12 |
| Max Slew Violations (max_ss, tt) | 341, 0 |
| DRC, LVS, Antenna Errors | 0, 0, 0 |
| Total Power (Internal and Switching) | 1.010 mW (0.73, 0.28) |
| Routed Wirelength | 40804 um |
| Clocks Per Sample | 8N + 1 = 65 |

- Surprisingly, the design for NTAPS = 8 fitted the tile. Prediction was wrong because NTAPS = 6's clock tree buffer was the outlier (61 buffers vs 30 at N=8).
- Area grows almost linearly without the clock tree.
- However we have the hardest placement and route so far. Density warning, 12 fanout and 341 slew violations, timing was met. 
- This is therefore our final configuration. 10 taps will not fit (confirmed by Exp 23). 
- Next test the same run to see if the results are identical for making sure.

## Experiment 16: Rerun of Exp 15: 0527bee8 job - IDENTICAL
- Same RTL and config. Every metric was found to be identical.
- Flow is therefore deterministic so the differences in metrics outcome comes from only the design and not the tools.
- Next is to clean the final design and fix the violations. Try with synchroniser and GAIN pins. 


## Results - Comparison of all the Architectures with different number of taps
| N | ARCH 0 direct | ARCH 1 serial MAC | ARCH 2 rotating | ARCH 3 bit-serial |
|---|---|---|---|---|
| 2 | 78.3 % | 68.0 % | 65.8 % | 51.8 % |
| 4 | fail (154 %, Exp 5) | 85.3 % | 78.1 % | 63.2 % |
| 6 | - | fail at CTS (Exp 8) | fail after hold repair (Exp 11) | 81.6 % |
| 8 | - | - | - | **87.6 %** |
| 10 | - | - | - | fail (Exp 23) |
| **Max taps** | **2** | **4** | **4** | **8** |


---

# Part C: Final design optimisation and clean-up (ARCH 3, N = 8)

## Experiment 17: GAIN synchroniser: 8df47780 job - PASSED

| Metric | Exp 15 | Exp 17 | Change
| --|--|--|-- |
| Utilisation (std_cell) | 87.6% (14455 um^2) | 89.3% (14733 um^2) | +278 um^2 |
| Standard Cells | 1457 | 1492 | +35 |
| Flip Flops | 204 | 208 | +4 (Synchroniser) |  
| Timing Repair Buffers (area) and Hold | 286 (2852.7 um^2), 197 | 300 (2887.9), 210 | +14 buffers, +13 hold buffers |
| Clock Tree Buffers (area) | 29 + 1 inverter (432 um^2) | 33 + 2 inverters (505 um^2) | +4 buffers, +1 inverter (+73 um^2) |
| Setup Slack (worst, max_ss) | +2.54 ns GAIN input path, R-R is +4.56 ns | +4.35 ns, R-R |+1.81 ns, worst path now inside the design |
| Hold Slack (worst, min_ff) | +0.11 ns | +0.11 ns | same |
| Max Cap and Fanout Violations | 0, 12 | 1, 13 | worse (+1 cap and +1 fanout) |
| Max Slew Violations (max_ss, tt) | 341, 0 | 484, 11 | worse |
| DRC, LVS, Antenna Errors | 0, 0, 0 | 0, 0, 0 | same | 
| Total Power (Internal and Switching) | 1.010 mW (0.73, 0.28) | 1.075 (0.763, 0.312) | +6% |
| Routed Wirelength | 40804 um | 48689 um | +19% |
| Clocks Per Sample | 8N + 1 = 65 | 8N + 1 = 65 | same |

- The timing fix worked. The worst path is now inside the design between registers instead of the input path. The gain is safe from metastability. 
- Area increased by about +278 um^2 due to more hold buffers, a bigger clock tree and longer wires.
- Slew and cap got worse. Log shows "Repair Design (Post-Global Routing)" was skipped
- So in the next run we try to not skip this step by changing the parameter: `RUN_POST_GRT_DESIGN_REPAIR`.

## Experiment 18: Repair after Global Routing: 2846179c job - Partially worked
- In the config file, force the repair of slew and cap violations after routing to be `True`: `RUN_POST_GRT_DESIGN_REPAIR= True`.
- Hopefully will fix the single cap violation and reduce the slew violations.

| Metric | Exp 17 | Exp 18 | Change
| --|--|--|-- |
| Utilisation (std_cell) | 89.3% (14733 um^2) | 89.1% (14690 um^2) | -43 um^2 |
| Standard Cells | 1492 | 1490 | -2 |
| Flip Flops | 208 | 208 | 0 |  
| Timing Repair Buffers (area) and Hold | 300 (2887.9), 210 | 302 (2965.3 um^2), 210 | +2 cells, +77.4 um^2 |
| Clock Tree Buffers (area) | 33 + 2 inverters (505 um^2) | 33 + 2 inverters (505 um^2) | same | 
| Setup Slack (worst, max_ss) | +4.35 ns, R-R | +5.63, R-R | +1.28 ns | 
| Hold Slack (worst, min_ff) | +0.11 ns | +0.11 ns | same |
| Max Cap and Fanout Violations | 1, 13 | 0, 13 | cap fixed |
| Max Slew Violations (max_ss, tt) | 484, 11 | 391, 11 | -19 % | 
| DRC, LVS, Antenna Errors | 0, 0, 0 | 0, 0, 0 | same | 
| Total Power (Internal and Switching) | 1.075 (0.763, 0.312) | 1.073 mW (0.762, 0.310) | same pretty much |
| Routed Wirelength | 48689 um | 48196 um | -1 % |
| Clocks Per Sample | 8N + 1 = 65 | 8N + 1 = 65 | same |

In Exp 17 the GAIN synchroniser made placement spread out, so wires got about 19 % longer. The routed wires ended up with more capacitance than the after-placement estimate assumed: that's the extra slew and the 1 cap violation. Re-running the repair with the routed wire lengths fixed the cap violation and gained 1.28 ns of setup slack.

- Adding this line into the config.json indeed fixed the cap violation. 
- Setup time increased by +1.28 ns and slew violations decreased but still quite high at 391.
- From the run.log file, I found that the slow nets are the reset and ring-enable fanout trees. These were built from the weak buffers, (`buf_1`, `clkdlybuf4s25_1`).
- The 13 violations for fanout are all due to clock-tree leaf buffers so these can be disregarded. 
- For the next run, the repair needs to be much stricter at ss: 0.75 / 1.59 ≈ 0.47, so the slew needs to fall by about 53 %. 40 % post-routing slew margin tried first.

By being stricter at the corner, the repair tool can hopefully apply more vigorous constraints to reduce the violations. 

## Experiment 19: 40% Post routing slew margin: job fd21a569 - PASSED (Best Result so far)
- Added to the config.json file with the line: `GRT_DESIGN_REPAIR_MAX_SLEW_PCT: 40`. Log confirms that this brings the slew margin assessed by the tools to 40 % (`-slew_margin 40.0`). 

| Metric | Exp 18 | Exp 19 | Change
| --|--|--|-- |
| Utilisation (std_cell) | 89.1% (14690 um^2) | 87.8 % (14484 um^2) | -206 um^2 |
| Standard Cells | 1490 | 1507 | +17 cells |
| Flip Flops | 208 | 208 | same |  
| Timing Repair Buffers (area) and Hold | 302 (2965.3 um^2), 210 | 319 (2758.9 um^2) / 210 | +17 cells, -206 um^2 (fanout buffers replaced) |
| Clock Tree Buffers (area) | 33 + 2 inverters (505 um^2) | 33 + 2 inverters (505 um^2) | same | 
| Setup Slack (worst, max_ss) | +5.63, R-R | +5.66 ns, R-R | same |
| Hold Slack (worst, min_ff) | +0.11 ns | +0.12 ns | same |
| Max Cap and Fanout Violations | 0, 13 | 0, 13 | same |
| Max Slew Violations (max_ss, tt) | 391, 11 | 221, 0 | -43 %, tt corner clean |
| DRC, LVS, Antenna Errors | 0, 0, 0 | 0, 0, 0 | same | 
| Total Power (Internal and Switching) | 1.073 mW (0.762, 0.310) | 1.070 mW (0.759, 0.310) | same |
| Routed Wirelength | 48196 um | 48075 um | negligible |
| Clocks Per Sample | 8N + 1 = 65 | 8N + 1 = 65 | same |

- The results are significant in reducing our slew violations, dropping by 43 % and the typical corner is clean. Area also went down and these were due to the repair swapping the slow `clkdlybuf4s25_1` fanout buffers (68 -> 16) for smaller `buf_1` / `buf_2`.
- The remaining 221 slew violations are found to be only at ss (around 22 nets). The worst is at 1.12 ns compared to the 1.5 ns threshold the cells are characterised to. This is acceptable as even though its over the flow's limit of 0.75 ns, it is under the 1.5 ns the cells are characterised to.
- For the next design, try the same 40% margin but applied on the repair after placement too.

## Experiment 20: 40% Post placement slew margin: job cfd05f89 - REVERTED
- Added to the config.json file with the line: `DESIGN_REPAIR_MAX_SLEW_PCT: 40` on top of Exp 19.
- Want to further drop the slew violations.

| Metric | Exp 19 | Exp 20 | Change
| --|--|--|-- |
| Utilisation (std_cell) | 87.8 % (14484 um^2) | 88.6 % (14609 um^2) | +125 um^2 |
| Standard Cells | 1507 | 1514 | +7 |
| Flip Flops | 208 | 208 | same |  
| Timing Repair Buffers (area) and Hold | 319 (2758.9 um^2), 210 | 327 (2880.3 um^2), 210 | +8 cells, +121.3 um^2 |
| Clock Tree Buffers (area) | 33 + 2 inverters (505 um^2) | 33 + 2 inverters (505 um^2) | same | 
| Setup Slack (worst, max_ss) | +5.66, R-R | +5.66 ns, R-R | same |
| Hold Slack (worst, min_ff) | +0.12 ns | +0.11 ns | same |
| Max Cap and Fanout Violations | 0, 13 | 0, 13 | same |
| Max Slew Violations (max_ss, tt) | 221, 0 | 192, 0 | -13 % |
| DRC, LVS, Antenna Errors | 0, 0, 0 | 0, 0, 0 | same | 
| Total Power (Internal and Switching) | 1.070 mW (0.759, 0.310) | 1.076 mW (0.761, 0.315) | +0.6 % |
| Routed Wirelength | 48075 um | 49031 um | +2 % |
| Clocks Per Sample | 8N + 1 = 65 | 8N + 1 = 65 | same |

- These results show that there was a -13% drop in slew violations however the worst slew got worse from 1.12 to 1.17 ns. The overall area also increased. This was due to the placement repair adding more of the slow delay buffers (28 from 16).
- Therefore, there is a trade-off however the decision is to revert to the original configuration. 
- We conclude experiment 19 is our final design (later replaced by Exp 22).

## REVERTED back to Experiment 19, Architecture 3, NTAPS = 8 with post routing slew margin and repair after global routing   
- Experiment 20 was reverted back to 19 due to the worst slack violation increasing in value and utilisation increasing.
- Done by reverting `config.json` back to the Exp 19 settings (job fd21a569)
- Results from `metrics.json` was compared again and all 323 metrics came out identical - netlist unchanged. 
- The reproduction runs were done in the previous commit, `jobs 81217ec5 and 1c1ae580`.

## Experiment 21: Routing restricted to met4: job 333972e0 - PASSED
- When reviewing the final Tiny Tapeout specification, I found that met5 must not be used in a design due to being used by Tiny Tapeout's power grid.
- The thick horizontal lines in the final GDS of Exp 19 show wires part of met5 in the lower part of the tile which must be removed. 
- In `resolved.json`, `RT_MAX_LAYER` was `met5` by default. `FP_PDN_MULTILAYER: 0` keeps the power grid on met4 however signal routing can still take place on met5.
- In this run, I added to config.json, `RT_MAX_LAYER: "met4"`.

| Metric | Exp 19 | Exp 21 | Change
| --|--|--|-- |
| Utilisation (std_cell) | 87.8 % (14484 um^2) | 88.3 % (14567 um^2) | +83 um^2 |
| Standard Cells | 1507 | 1515 | +8 |
| Flip Flops | 208 | 208 | same |  
| Timing Repair Buffers (area) and Hold | 319 (2758.9 um^2), 210 | 321 (2776.4 um^2), 213 | +2 cells, +3 hold |
| Clock Tree Buffers (area) | 33 + 2 inverters (505 um^2) | 32 + 3 inverters (556 um^2) | +51 um^2 | 
| Setup Slack (worst, max_ss) | +5.66, R-R | +5.69 ns, R-R | same |
| Hold Slack (worst, min_ff) | +0.12 ns | +0.12 ns | same |
| Max Cap and Fanout Violations | 0, 13 | 0, 12 | -1 fanout violation |
| Max Slew Violations (max_ss, tt) | 221, 0 | 247, 8 | tt slew no longer clean |
| DRC, LVS, Antenna Errors | 0, 0, 0 | 0, 0, 0 | same | 
| Total Power (Internal and Switching) | 1.070 mW (0.759, 0.310) | 1.103 mW (0.788, 0.315) | +3 % |
| Routed Wirelength | 48075 um | 50608 um | +5 % |
| met5 used | yes | no | fixed |
| Clocks Per Sample | 8N + 1 = 65 | 8N + 1 = 65 | same |

- After adding to the `config.json` file, we find that met5 is no longer used in the design, DRC/LVS/Antenna remain all clean.
- The wires are 5 % longer, and timing still passes but tt corner no longer clean.
- Longer wires caused 8 new slew violations at the tt corner (max_tt), must be resolved.
- In the next run, try to resolve this by increase the post-routing slew margin from 40% to 50% allowing the repair tool to be more strict. 

## Experiment 22: met4 routing + 50 % post routing slew margin: job 36fbfdbe - PASSED (FINAL DESIGN)
- Changed `GRT_DESIGN_REPAIR_MAX_SLEW_PCT: 50` in config.json to make the tool implement a more stricter margin on the slew. 

| Metric | Exp 21 | Exp 22 | Change
| --|--|--|-- |
| Utilisation (std_cell) | 88.3 % (14567 um^2) | 88.0 % (14514 um^2) | -53 um^2 |
| Standard Cells | 1515 | 1512 | -3 |
| Flip Flops | 208 | 208 | same |  
| Timing Repair Buffers (area) and Hold | 321 (2776.4 um^2), 213 | 310 (2692.6 um^2), 213 | -11 cells, -84 um^2 |
| Clock Tree Buffers (area) | 32 + 3 inverters (556 um^2) | 32 + 3 inverters (556 um^2) | same |
| Setup Slack (worst, max_ss) | +5.69, R-R | +5.63 ns, R-R | -0.06 ns |
| Hold Slack (worst, min_ff) | +0.12 ns | +0.11 ns | same |
| Max Cap and Fanout Violations | 0, 12 | 0, 12 | same |
| Max Slew Violations (max_ss, tt) | 247, 8 | 103, 0 | -58 % (significant), tt clean again |
| DRC, LVS, Antenna Errors | 0, 0, 0 | 0, 0, 0 | same | 
| Total Power (Internal and Switching) | 1.103 mW (0.788, 0.315) | 1.101 mW (0.787, 0.314) | same |
| Routed Wirelength | 50608 um | 50155 um | -1 % |
| met5 used | no | no | same |
| Clocks Per Sample | 8N + 1 = 65 | 8N + 1 = 65 | same |

- The results are quite significant. With a stricter margin, we fixed the slew violations on the typical corner as well as reducing the slow corner violations by -58%. 
- Worst slew is now 1.04 ns which is even better than Exp 19 of 1.12 ns. This is due to fewer and smaller repair buffers needed. 
- Other metrics stayed roughly the same and the fanout violations remain to be from the clock tree leaf so can be disregarded. 
- Final design is our Exp 22. Clean, does not use met5 and has the least slew violations. 

## Experiment 23: ARCH = 3, NTAPS = 10: job ca9f43fc - FAILED
- Run confirming the tap limit for Arch 3, all config key same as Exp 22. Results were not kept, so there is no folder in `runs/`.
- Prediction confirmed as the run failed. 10 taps do not fit a 1x1 tile. 
- Final design remains Exp 22.

## Notes
- The entries in this logbook are grouped by architecture and the run number of taps used in logical order as a bottom up approach was used 
- Some combinations were never run in Vulkos (e.g. ARCH 0 at N = 6 and 8, since N = 4 already failed); they were only checked with the testbench (Exp 02 table).
- Each run and result was reran again and committed in logical order on Git so the commit dates are later than the run dates. The RTL was split for each architecture over the commits to improve readability. 
- The runs with all the architectures used the combined `fir_core.v`.


## Conclusions
1. We found that the main cost for area utilisation comes from the multiplier, which was around 14 % of the core each. As soon as this was replaced, we managed to fit more taps.
2. Max taps for each architecture: ARCH 0: 2, ARCH 1: 4, ARCH 2: 4, ARCH 3: 8 (N = 10 failed, Exp 23).
3. The runs which failed are mainly due to place-and-route additions such various buffers, not on the logic which was verified using the testbench. The flow is deterministic because running the same logic again untouched will give exact identical results for the metrics.
4. The final design has a trade-off with speed for area. (65 clocks per sample at N = 8). However FIR filter is widely used in audio applications so with our clock speed at 50 MHz, this is enough.
5. Final Design consists of Architecture 3, NTAPS = 8, 88.0 % utilisation, setup +5.63 ns , hold +0.11 ns, no DRC/LVS/Antenna violations, 1.10 mW and no met5 was used. Slew violation still present however only at ss corners (worst 1.04 ns) and the fanout violations are from clock trees so all are acceptable in our design.



