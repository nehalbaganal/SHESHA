# Evaluation and reproduction scope

The paper evaluates Shesha at three levels. Its hardware experiments place an Alveo U55C in the path to the parameter server. In the live setup, the Tofino switch forwards traffic and the U55C runs SheshaQueue at the bottleneck. Returning acknowledgments traverse the accelerator and carry queue feedback to workers. [Shesha paper, Section 8](https://doi.org/10.1145/3830394)

| Experiment | Published setup | Metrics | Paper |
| --- | --- | --- | --- |
| FPGA traffic replay | FPGA traffic generator emulates 2,000 workers at 100 Gb/s aggregate input. The output rate is varied to change congestion. | Packet drop rate, queueing delay, aggregation rate, and aggregate size | Section 8.1, Tables 1–2 |
| Live distributed training | 81 PPO workers, an Intel Tofino switch, a Shesha-enabled Alveo U55C, and a parameter server. | Wall-clock time to target reward and final reward | Section 8.2, Table 3 and Appendix A.3 |
| Multi-tier simulation | ns-3 topology with 10 clusters, two access switches, and a shared upstream bottleneck. Compares FIFO with Shesha with and without worker transmission control. | Percentage increase in AoM from standalone to shared operation and the degradation gap across groups | Section 8.3, Table 4 and Appendix A.5 |

## Live training workloads

| Workload | Target reward | Training horizon |
| --- | ---: | ---: |
| LunarLander-v3 | 200 | 180 min |
| HalfCheetah-v4 | 3,000 | 180 min |
| Atari Pong | 18 | 540 min |

The paper reports speedups in time to target reward of up to 1.5× over iSW-CA, 4.7× over the best fixed-window iSW configuration, and 8.5× over FIFO. If a configuration misses the target, the paper reports the training horizon and the reward achieved at that point. [Shesha paper, Section 8.2, Table 7 and Figure 5](https://doi.org/10.1145/3830394)

## FPGA resource usage

The paper reports these percentages for the Shesha accelerator engine on the Alveo U55C. UltraRAM use increases with queue depth because it stores packet payloads. [Shesha paper, Appendix A.4, Table 8](https://doi.org/10.1145/3830394)

| Queue depth (packets) | LUTs | Flip-flops | Block RAM | UltraRAM |
| ---: | ---: | ---: | ---: | ---: |
| 770 | 5.04% | 0.66% | 0.99% | 7.52% |
| 1,540 | 5.35% | 0.84% | 0.99% | 15.04% |
| 2,310 | 5.67% | 1.02% | 0.99% | 22.56% |
| 3,080 | 5.99% | 1.19% | 0.99% | 30.08% |
| 3,850 | 6.31% | 1.37% | 0.99% | 37.60% |

## What reproducing each comparison requires

- **Queue behavior** can be explored with the included development RTL and debug stimulus. Verifying the paper’s queue rules, FP32 arithmetic, and backpressure behavior requires the corresponding RTL and self-checking tests. See the [RTL guide](../rtl/README.md).
- **Hardware replay** additionally requires a built FPGA design, traffic generator and replay traces or an equivalent workload, baseline implementations, and matching ingress and egress rates. For congestion sweeps, the paper defines load as input rate divided by output rate.
- **Live training** additionally requires the worker and parameter-server programs, environment and PPO configuration, baseline designs, and the network setup from Section 8.2.
- **Multi-tier AoM measurements** require the ns-3 model, topology, workload parameters, and the shared and standalone scenarios described in Section 8.3. The paper’s SMT verifier is a separate analysis described in Section 6 and Appendix A.2.
