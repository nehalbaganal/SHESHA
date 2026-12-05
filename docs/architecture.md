# Shesha architecture

Shesha sits on the path between asynchronous reinforcement learning workers and their parameter server. Workers divide large gradient updates into consistently indexed segments. Shesha opportunistically combines packets for the same cluster and segment while they wait for the bottleneck link.

This page describes the published prototype. The checked-in development RTL uses an 8-bit flow identifier and integer averaging. Its interface and limits are documented in the [RTL guide](../rtl/README.md).

## FPGA packet path

All three stages run inside the AMD OpenNIC shell’s 250 MHz user logic box on the Alveo U55C. See the [FPGA integration guide](fpga-integration.md) for the shell interface and toolchain.

```mermaid
flowchart LR
    I[Packet ingress] --> P1["P4 ingress: classify and extract metadata"]
    P1 --> Q["SheshaQueue: Verilog"]
    Q --> P2["P4 egress: forward updates or mark ACKs"]
    P2 --> O[Packet egress]
```

| Stage | Role |
| --- | --- |
| First P4 stage | Recognizes worker and parameter-server traffic. It supplies the worker and cluster identifiers as AXI stream metadata. For segmented gradients, it extracts the segment identifier and derives the queue lookup key from the cluster and segment. |
| SheshaQueue (Verilog) | Stores model updates and modifies eligible entries in place. Acknowledgments and unrelated traffic bypass gradient aggregation. The queue supplies its status as metadata for returning acknowledgments. |
| Second P4 stage | Forwards updates toward the parameter server. It writes queue utilization and the active-cluster count into returning acknowledgments and multicasts them to the workers in the corresponding cluster. |

Model-update packets carry the mean reward, gradients, and aggregation count. The parameter server uses that count to normalize a combined update. Queue feedback lets workers continue collecting experience while deferring transmissions during congestion. The paper’s offline verifier uses a model of arrivals and departures to check Age-of-Model objectives across clusters. [Shesha paper, Sections 5–7](https://doi.org/10.1145/3830394)

## Queue behavior

| Incoming update | Queue action |
| --- | --- |
| No matching update can be modified | Enqueue at the tail if a slot is available. Drop when a new slot is needed and the queue is full. |
| An older unaggregated update from the same worker is eligible for replacement | Overwrite the pending update in its existing slot. |
| Other matching updates fall within the reward threshold | Aggregate in place and update the aggregation count. |
| Other matching updates have sufficiently different rewards | Retain the higher-reward update. |

The queue divides packet storage into fixed-size slots. It tracks free slots, departure order, and pending entries by cluster or cluster and segment. An in-place operation preserves departure order. Once the head entry is scheduled for departure or has begun streaming out, the queue locks it against modification. A new matching arrival can then occupy a separate slot. [Shesha paper, Sections 3–4 and Appendix A.1](https://doi.org/10.1145/3830394)

## Datapath and storage

The 512-bit datapath carries 64 bytes per beat. The paper’s 1,500-byte packet example occupies 24 beats, or 96 ns at 250 MHz when one beat transfers per cycle. The paper’s implementation adds gradients with 16 parallel pipelined FP32 lanes. Packet payloads occupy UltraRAM, while small FIFOs and metadata buffers use Block RAM. [Shesha paper, Appendices A.1 and A.4](https://doi.org/10.1145/3830394)
