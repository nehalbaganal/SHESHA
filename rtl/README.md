# Shesha accelerator RTL

[`shesha_agg.v`](shesha_agg.v) contains the `shesha_agg` top module from the standalone development project. It queues packets by flow ID, combines eligible pending packets using integer averages on 32-bit fields, and emits queue and aggregation metadata. The [paper architecture](../docs/architecture.md) describes the FP32 prototype that runs in the AMD OpenNIC shell’s 250 MHz user logic box on an Alveo U55C.

## Module interface

| Port group | Default interface |
| --- | --- |
| Clock and reset | External `clk_i` with active-low synchronous `resetn_i` |
| Ingress stream | 512-bit `s_axis_tdata_i_0`, 64-bit `s_axis_tkeep_i_0`, ready/valid handshake, and `s_axis_tlast_i_0` |
| Ingress metadata | 8-bit flow identifier on `s_axis_tuser_i_0`. The default flow tables have 16 entries, so use IDs 0–15. |
| Egress stream | 512-bit `m_axis_tdata_o_0`, 64-bit `m_axis_tkeep_o_0`, ready/valid handshake, and `m_axis_tlast_o_0` |
| Egress metadata | 104-bit `m_axis_tuser_o_0` with a separate `m_axis_tuser_valid_o_0` signal |

The default queue has 16 packet slots of four 512-bit beats each. The slot base addresses are initialized explicitly in the reset logic, so a change to the queue geometry requires revisiting that logic. The first input beat carries in-band control fields for acknowledgments, flow status, and timer and rate controls. The testbench shows how it serializes these fields.

| Bits of `m_axis_tuser_o_0` | Field with default parameters |
| --- | --- |
| 103:64 | Cycle counter |
| 63:32 | Active-flow count |
| 31:16 | Pending queue entries |
| 15:8 | Aggregation count |
| 7:0 | Send-back flag |

## Debug simulation

The [included testbench](../sim/shesha_test.v) is named `sheshae_debug_testbench`. It instantiates `shesha_agg`, drives synthetic packets and flow metadata, and logs serialized stimulus at a 100 MHz simulation clock. Run it from the repository root using the [Icarus Verilog commands](../README.md#run-the-rtl-debug-simulation).

The supplied bench runs to completion in Icarus Verilog and emits warnings about extra digits in some sized hexadecimal stimulus literals. It has no assertions or scoreboard, so a completed run confirms elaboration and execution of the stimulus. Use the [FPGA integration guide](../docs/fpga-integration.md) for the dependencies of a full OpenNIC build.
