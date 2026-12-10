# Roadmap

Phases, outputs and exit criteria for the accelerator. The design itself is in [architecture.md](architecture.md).

## What ships at the end

1. **FPGA images** for the PYNQ-Z2: one with the audio adapter, one with the motor adapter.
2. **`accelc`**, a pip-installable compiler: PyTorch or ONNX model in, `.accel` file out.
3. **Runtime**: Python package and C library for the ARM side.
4. **Two demos**: a real-time neural guitar amp, and a neural MPC motor current controller with a hardware PI
   fallback.
5. **Benchmark report**: latency, jitter, deadline misses, resource use and power, against the ARM alone and a
   classic PI controller.
6. **Docs site**: one HTML site from `make docs` (TerosHDL for RTL, Doxygen for C++ and Python, plus these docs).

## Phase overview

| Phase | Name | Output you can run | Depends on |
|---|---|---|---|
| 0 | Foundation | `make all`, `make lint`, `make docs` | |
| 1 | Compute core | MAC array bit-exact against NumPy | 0 |
| 2 | Host-mode core | a hand-written command file runs a 2-layer MLP in simulation | 1 |
| 3 | Compiler | PyTorch MLP and 1-D CNN compile and match in simulation | 2 |
| 4 | Loop mode + safety | closed-loop simulation with a plant model and fault injection | 3 |
| 5 | Board bring-up | phase 3 and 4 tests pass on the FPGA | 4 |
| 6 | Demo A: neural amp | 48 kHz audio through the board, zero deadline misses | 5 |
| 7 | Demo B: motor MPC | real motor, beats PI on tracking, fallback proven | 5 |
| 8 | Stretch | batch fault detection, 16 x 16 array, mini transformer | 6, 7 |

## Phase details

### Phase 0: Foundation

- Reinstall Verilator in WSL; add `make lint` (`verilator --lint-only -Wall`).
- Restructure `core/` into `common/ control/ memory/ dma/ compute/ safety/ io/ top/`; make the Makefile
  wildcard recursive.
- Remove the first CPU-style design (fetch, cache, pipeline, ISA). It stays in git history at `62ea839`.
- Docs pipeline: `//!` comments on existing modules, `teroshdl-hdl-documenter` to Markdown, Doxygen over
  everything, `make docs`.
- Python environment for `compiler/` with pytest.

**Outputs:** new `core/` layout, `test/verilator.mk`, `Doxyfile`, `tools/docs/` (pinned TerosHDL documenter),
`make docs`, `make lint`, `make pytest`, `compiler/pyproject.toml`.
**Exit:** `make all`, `make lint`, `make docs` and `make pytest` all succeed from a clean clone.

### Phase 1: Compute core

- `mac_row.sv`, `mac_array.sv`, `accumulator.sv`, `postproc.sv` with stream and hold modes.
- `compiler/accelc/golden.py`: bit-exact NumPy model of MATMUL and POST.
- Vector generator writes random cases to files the C++ testbench reads.

**Outputs:** four RTL modules with tests, golden model with pytest.
**Exit:** 1,000 random W8A16 cases per mode match the golden model bit for bit, including saturation edges.

### Phase 2: Host-mode core

- `csr.sv`, `cmd_queue.sv`, `sequencer.sv`, `weight_sram.sv`, `act_sram.sv`, `param_sram.sv`.
- DMA engine with a C++ DDR model in the testbench (real AXI comes in phase 5).
- Descriptor decoder (the old `instruction_decoder` at `62ea839` is a starting point).

**Outputs:** command-driven core, `test/system/` harness that loads a command file and a DDR image.
**Exit:** a hand-written command file runs a 2-layer MLP and matches the golden model.

### Phase 3: Compiler

- All six passes and the `.accel` format; `accelc compile model.onnx -o model.accel`.
- System tests run compiled files in Verilator and compare every layer.

**Outputs:** `compiler/accelc/`, example models in `models/`.
**Exit:** an MLP and a 1-D CNN from PyTorch compile, run in simulation, and match; the compiler refuses a model
that does not fit with a clear message.

### Phase 4: Loop mode + safety

- `loop_mem.sv`, trigger logic, ring buffers, `IO_IN` / `IO_OUT`, test adapter.
- `guard.sv`, `fallback.sv` (bypass and PI), `telemetry.sv`.
- Closed-loop testbench: a C++ plant model (first-order motor current model) driven by the accelerator at 20 kHz.
- Fault injection: forced deadline miss, out-of-range output, stuck sequencer.

**Outputs:** loop-mode RTL, `test/loop/` closed-loop harness.
**Exit:** the simulated plant tracks its reference; every injected fault switches to fallback within one period
and is counted in telemetry.

### Phase 5: Board bring-up

- `top/accel_top.sv` with AXI-Lite slave, AXI master, interrupt.
- Vivado project from Tcl in `fpga/pynq-z2/`, timing closure at 150 MHz (fall back to 100 MHz if needed).
- `runtime/`: UIO driver glue, DMA buffers, Python and C APIs.

**Outputs:** bitstream, runtime package, on-board test script.
**Exit:** phase 3 and phase 4 tests pass on the board; `LAST_CYCLES` matches simulation within a few cycles.

### Phase 6: Demo A, neural amp

- `audio_i2s.sv` adapter for the on-board codec.
- `apps/audio_amp/`: capture script (input and amp output recordings), training, export, compile.
- Listening test and latency measurement.

**Outputs:** audio FPGA image, trained model, demo recording.
**Exit:** an hour at 48 kHz with zero deadline misses; output matches the PyTorch model within quantization error;
blind A/B against the real amp.

### Phase 7: Demo B, motor MPC

- `adc_if.sv`, `pwm.sv` adapters; motor kit with 3-phase driver and current sensing.
- `apps/motor_mpc/`: plant simulation, MPC teacher, imitation training, comparison against the PI baseline from
  your motor controller library.
- Hardware-in-the-loop first (plant simulated on the ARM), then the real motor.

**Outputs:** motor FPGA image, trained controller, benchmark tables.
**Exit:** better current tracking or lower ripple than PI on the same motor; fallback proven by deliberately
breaking the model at runtime.

### Phase 8: Stretch

- Fault detection CNN in host mode, running beside the loop.
- 16 x 16 array on a larger part (Kria KV260).
- Vector unit for softmax and LayerNorm, then a mini transformer.

## Final repo layout

```
core/        common/ control/ memory/ dma/ compute/ safety/ io/ top/
test/        per-module tests, system/ (command files), loop/ (closed loop)
compiler/    accelc/ (passes, format, golden.py), tests/
runtime/     libaccel (C), accel (Python), driver glue
fpga/        pynq-z2/ (Tcl, constraints, block design per adapter)
apps/        audio_amp/, motor_mpc/
models/      shared training utilities and example models
docs/        architecture.md, roadmap.md, generated site in build/docs/
```

## Definition of done for any module

1. RTL with `//!` header and port comments.
2. Unit test in `test/<module>/` that passes.
3. Matches the golden model where it computes anything.
4. `make lint` has no warnings for it.
5. Appears in `make docs`.

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Timing at 150 MHz | lower throughput | adder-tree pipeline registers; 100 MHz still meets both budgets |
| Model too big for on-chip weights | loop mode impossible | compiler checks size; keep control nets under 200k parameters |
| int16 activations too coarse for audio | audible noise | measure SNR in phase 6; 24-bit accumulator path for the last layer |
| Linux interferes with the board demo | jitter | it cannot: loop mode never involves the CPU |
| Motor hardware damage | lost time and parts | HIL first, current limits in the guard, low-voltage kit |
