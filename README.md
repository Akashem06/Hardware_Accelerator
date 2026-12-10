# Hardware Accelerator [WIP]

This is a mega project I really wanted to take on. I think the future of hardware/embedded will be in hardware acceleration.

The target is a W8A16 inference engine on a Zynq FPGA that runs small neural networks inside real-time control
loops (a neural guitar amp first, then neural MPC for a motor current loop), with a compiler that turns PyTorch
models into programs for it.

- Design: [docs/architecture.md](docs/architecture.md)
- Phases and deliverables: [docs/roadmap.md](docs/roadmap.md)
- The first CPU-style design (custom ISA, systolic array) is in git history at commit `62ea839`.

## Layout

```
core/common/   shared defines and leaf datapath modules
test/          one Verilator testbench per module, shared rules in test/verilator.mk
compiler/      accelc, the Python model compiler
autogen/       testbench scaffolding for new modules
tools/docs/    pinned TerosHDL documenter used by make docs
```

## Build

Needs Linux (WSL is fine): `sudo apt install verilator doxygen graphviz python3-venv`, plus Node.js for the docs.

```sh
make all                          # scaffold missing testbenches, build and run every module
make run_one TEST=adder32         # one module
make lint                         # verilator --lint-only -Wall on every module
make docs                         # build/docs/html/index.html
make pytest                       # compiler tests
make list                         # list modules
```

Resources:
ECE320 Waterloo Notes + Textbook
