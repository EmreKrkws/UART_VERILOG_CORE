# uart_top.sdc
#
# Timing constraints for the UART core (SmartTime / Synplify SDC syntax,
# used by Libero SoC). Adjust the clock period and port names to match
# your target design before adding this file to the "Constraints" tab in
# Libero.
#
# Replace `clk` below with the actual top-level clock port/net name if
# uart_top is instantiated inside a larger design rather than used as the
# design root.

# 50 MHz system clock -> 20.000 ns period. Change to match your PLL/clock
# source (period_ns = 1e9 / CLK_FREQ_HZ, matching the CLK_FREQ_HZ
# parameter passed to uart_top).
create_clock -name {clk} -period 20.000 [get_ports {clk}]

# rx_serial/tx_serial cross into/out of this clock domain from an
# external device with no fixed phase relationship to clk. The 2-flop
# synchronizer in uart_top.v handles metastability, so these paths can be
# excluded from setup/hold analysis.
set_false_path -from [get_ports {rx_serial}]
set_false_path -to   [get_ports {tx_serial}]
