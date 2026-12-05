# Shesha

**Opportunistic In-network Acceleration of Asynchronous Distributed Reinforcement Learning**

Shesha reduces model staleness in asynchronous distributed reinforcement learning by merging incoming model updates with compatible updates already waiting in a network queue. Updates continue toward the parameter server without waiting for a synchronization round.

**Paper** · Nehal Baganal Krishna, Anam Tahir, Firas Khamis, Mina Tahmasbi Arashloo, Michael Zink, and Amr Rizk. *Proceedings of the ACM on Networking*, CoNEXT'26, Article 39, September 2026. [DOI 10.1145/3830394](https://doi.org/10.1145/3830394)

**Hardware** · The accelerator runs in the AMD OpenNIC shell’s **250 MHz user logic box** (`box_250mhz`) on an **AMD Alveo U55C**. The box contains the Verilog SheshaQueue between two Vitis Networking P4 stages connected by 512-bit AXI4-Stream links. [OpenNIC Shell](https://github.com/Xilinx/open-nic-shell) · [Alveo U55C](https://www.amd.com/en/products/accelerators/alveo/u55c/a-u55c-p00g-pq-g.html)

**Artifact scope** · This repository contains the [`shesha_agg` Verilog development snapshot](rtl/shesha_agg.v) and its [debug testbench](sim/shesha_test.v). The snapshot uses flow-keyed integer averaging and a small queue. The paper’s hardware results come from the FP32 prototype described in Section 7 and Appendix A.4. The P4 source is maintained separately.

## System overview

- **Accelerator Engine** uses P4 stages and the Verilog SheshaQueue to aggregate compatible updates for the same cluster and model segment as they wait in the queue. A newer update can also replace a pending, unaggregated update from the same worker.
- **Transmission Control** uses queue status carried in returning acknowledgments to decide when workers send their next model update. Workers can continue collecting experience while deferring transmissions during congestion.
- **Formal Verifier** uses an offline SMT model to check whether worker transmission parameters keep Age-of-Model (AoM) degradation within a specified bound when training clusters share the bottleneck.

The paper reports a 100 Gb/s FPGA prototype, hardware replay emulating 2,000 workers, live training with 81 workers, and a multi-tier ns-3 evaluation. The [evaluation guide](docs/evaluation.md) maps the setups, metrics, and results to the paper.

## Repository

```text
Shesha/
├── README.md
├── CITATION.cff
├── LICENSE
├── NOTICE
├── docs/
│   ├── architecture.md
│   ├── evaluation.md
│   └── fpga-integration.md
├── rtl/
│   ├── README.md
│   └── shesha_agg.v
└── sim/
    └── shesha_test.v
```

- [Architecture](docs/architecture.md) follows packets through the P4 and Verilog stages and describes when the queue aggregates, replaces, forwards, or drops them.
- [FPGA integration](docs/fpga-integration.md) identifies the shell interface, toolchain dependencies, and information needed to build or simulate the design.
- [Evaluation](docs/evaluation.md) summarizes the hardware and simulation experiments and what is needed to reproduce them.
- [RTL](rtl/) documents the snapshot’s top-level ports, defaults, and debug simulation.

## Run the RTL debug simulation

From the repository root, use Icarus Verilog and `vvp`.

```bash
sim_image=$(mktemp -t shesha.XXXXXX)
iverilog -g2012 -s sheshae_debug_testbench -o "$sim_image" rtl/shesha_agg.v sim/shesha_test.v &&
  vvp "$sim_image"
```

The testbench uses a 100 MHz simulation clock and prints the serialized stimulus before finishing. It is a debug bench with no result assertions. See the [RTL guide](rtl/README.md) for what the run covers.

## License

Shesha is distributed under a dual-licensing model.

### Non-Commercial Research License

The original Shesha implementation, including its Verilog and testbench, and the repository documentation are licensed under the [Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International License (CC BY-NC-SA 4.0)](LICENSE).

Researchers are welcome to use, study, modify, and extend Shesha for noncommercial research and education under the terms of the license. If you share copies or adaptations, credit Shesha, indicate your changes, and apply the ShareAlike terms to any adaptation you share. [Attribution notice](NOTICE) · [Creative Commons license deed](https://creativecommons.org/licenses/by-nc-sa/4.0/)

### Commercial Licensing

Commercial use outside the permissions granted by the public license requires a separate written agreement with the authorized rights holders. For commercial licensing inquiries, please contact the Shesha project maintainers.

### Academic Citation

If you use or extend Shesha in your research, please cite our CoNEXT'26 paper. GitHub's **Cite this repository** menu uses [CITATION.cff](CITATION.cff). [Paper DOI 10.1145/3830394](https://doi.org/10.1145/3830394)

```bibtex
@article{baganal2026shesha,
  title={Shesha: Opportunistic In-network Acceleration of Asynchronous Distributed Reinforcement Learning},
  author={Baganal Krishna, Nehal and Tahir, Anam and Khamis, Firas and Arashloo, Mina Tahmasbi and Zink, Michael and Rizk, Amr},
  journal={Proceedings of the ACM on Networking},
  volume={4},
  number={CoNEXT3},
  pages={1--24},
  year={2026},
  publisher={ACM, New York, NY, USA}
}
```

The published paper is available under [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/).

### Third-Party Components

Third-party components included in or required by Shesha remain subject to their respective licenses. See the [FPGA integration guide](docs/fpga-integration.md) for the OpenNIC Shell and AMD Vitis Networking P4 dependencies.
