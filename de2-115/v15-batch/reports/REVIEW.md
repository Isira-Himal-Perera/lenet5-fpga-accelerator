# V15 Platform Designer build review

The supplied Quartus Lite 23.1 build for EP4CE115F29C7 finished with 0 errors and 151 warnings. The summaries are from the original user build after the component-directory correction. The regenerated script uses the same search path. No new Quartus build was run here.

## Timing scope
Worst reported internal clk50 setup and hold margins were +2.755 ns and +0.101 ns. The slow 85 C clock frequency summary reported 57.99 MHz for clk50. This does not qualify the memory interface at any frequency.

The timing report lists 34 unconstrained inputs and 51 unconstrained outputs for setup and hold. These include 32 bidirectional data lines, 13 address lines, two bank selects and three command outputs. Remaining entries are reserved test ports. The dram50 clock has a pulse-width check. External delays are missing. Determine min/max read and write constraints from the actual memory speed grade, relative board delays and inverted forwarded clock. Check command, address, data and bus turnaround margins in Timing Analyzer and verify drive strength and slew assignments against the board. Avoid blanket false paths. Test memory patterns across banks, refresh and replay before relying on board results.

## Resource and warning review
Fitter totals are in platform.fit.summary. Physical M9K usage is 188 of 432. The inference core accounts for 186 blocks and all 454 multiplier equivalents. The supervisor includes its processor and uses 1,392 logic cells and two memory blocks. The memory controller uses 184 logic cells. Hierarchy totals overlap.

The four byte masks, clock enable and active-low chip select match the constant assignments in board.sv. Eight command-width warnings in dram.sv concern integer constants 0 through 7 fitting three bits. Other warnings include unused processor features, inferred memory behavior and connectivity diagnostics. Retain detailed reports for follow-up. Simulation and fitting alone do not establish physical accuracy or throughput.
