# FPGA integration

The paper prototype places the Shesha accelerator engine in the **250 MHz user logic box** (`box_250mhz`) of the **AMD OpenNIC Shell** on an **AMD Alveo U55C**. The datapath connects the two Vitis Networking P4 stages and the Verilog SheshaQueue through 512-bit AXI4-Stream links. [Shesha paper, Section 7](https://doi.org/10.1145/3830394)

## Platform and dependencies

| Component | Role | Reference |
| --- | --- | --- |
| AMD Alveo U55C | Target FPGA card used in the paper | [AMD Alveo U55C](https://www.amd.com/en/products/accelerators/alveo/u55c/a-u55c-p00g-pq-g.html) |
| AMD OpenNIC Shell | Provides the NIC shell and the 250 MHz user plugin boundary. Upstream names the U55C board target `au55c`. | [Shell build guide](https://github.com/Xilinx/open-nic-shell#how-to-build) |
| AMD Vivado and Vitis Networking P4 | Build the shell design and compile the two P4 programs into FPGA IP. Use tool versions compatible with the selected shell revision and P4 IP. | [Vitis Networking P4 user guide](https://docs.amd.com/r/en-US/ug1308-vitis-p4-user-guide) |
| Shesha Verilog | The development snapshot exposes a standalone queue and aggregation datapath. | [RTL module and interface](../rtl/README.md) |

## Interfaces to preserve when reusing the queue

- **Packet stream.** Carry data, valid bytes in the last beat, and packet boundaries across the AXI4-Stream interface. Honor ready/valid flow control so an output stall preserves both the packet and its metadata. Refer to the upstream shell for the 250 MHz box’s packet-size and sideband conventions. [OpenNIC Shell interface](https://github.com/Xilinx/open-nic-shell#shell-interface)
- **Metadata into the queue.** The first P4 stage identifies model-update packets and provides the worker and cluster identifiers, plus the cluster-and-segment lookup key for segmented traffic.
- **Metadata out of the queue.** The paper’s second P4 stage consumes queue utilization and the active-cluster count to mark acknowledgments. The development RTL’s 104-bit output metadata includes a cycle counter, active-flow count, pending-entry count, and aggregation count. See the [RTL guide](../rtl/README.md) for its bit layout.

## Standalone Verilog

Run the [Icarus Verilog debug simulation](../README.md#run-the-rtl-debug-simulation) to exercise the Verilog module with synthetic AXI4-Stream stimulus and flow metadata. The supplied Vivado project recorded Vivado 2024.2, FPGA part `xcu55c-fsvh2892-2L-e`, and top module `shesha_agg`. Those settings describe the standalone development project.

## Full OpenNIC integration

Building a complete design requires the OpenNIC plugin wrapper, both P4 programs or their generated IP, the match-action configuration, timing constraints, and the hardware build files. The supplied P4 sources stay separate under their AMD terms. The upstream shell guide describes how to register a plugin in `box_250mhz`. [OpenNIC user plugin integration](https://github.com/Xilinx/open-nic-shell#user-plugin-integration)

The paper build’s OpenNIC revision and Vitis Networking P4 version are unverified. The standalone RTL simulation uses the debug bench’s 100 MHz clock. Timing closure and 100 Gb/s operation apply to the prototype reported in the paper. [Shesha paper, Section 7](https://doi.org/10.1145/3830394)
