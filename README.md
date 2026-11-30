# 5B2 Coursework - Programmable FIR Filter for Tiny Tapeout

## Author: William Sun, MPhil EEE, University of Cambridge, 2026

This repo contains the full design for a programmable FIR filter that fits and adheres to the rules for Tiny Tapeout, on SKY130. The commits stamps the bottom-up approach to maximise the level of logical output of the design and optimisations in fixing various violations. The inputs are signed 8-bit samples, Q1.7 coefficients which are loaded over the pins. This final design considering all trade-offs and optimisations consists of using rotating registers and a bit-serial multiplier. Vulkos was used to run the chip builds using Librelane.

| Path | Description |
| --|-- |
| `5B2_logbook.md` | Logbook depicting the logical bottom-up approach of the design. Every experiment, resulty and reasoning |
| `test/tb_fir.v` | Testbench ran using Icarus Verilog |
| `src` | RTL (`project.v` top level, `fir_core.v` filter core with ARCH 0-3) and `config.json` |
| `info.yaml` | Tiny Tapeous project file |
| `Experiment 1-22 folders` | Results (metrics) for the runs for various architectures and optimisations |
| `FIR Architecture.pdf` | Explanations of the 4 different types of architectures used |

To run the testbench:
Run in `test/`: 
`iverilog -g2012 -o sim tb_fir.v ../src/project.v ../src/fir_core.v`  
`vvp sim`

For controlling the configurations:
add `-P tb_fir.ARCH=<0-3> -P tb_fir.NTAPS=<n>` to the `iverilog` line

This repository was set up again at the end of the project to provide a clean history for one commit per design in logical steps. (Same order as the logbook). The RTL was split by architecture to improve readability and understanding of the design (the runs on Vulkos were made with the combined RTL as the separate architecture were only verified in simulation).