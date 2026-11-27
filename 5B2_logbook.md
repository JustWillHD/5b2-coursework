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

