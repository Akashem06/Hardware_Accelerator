# Architecture

Target design, revision 2 (2026-12-09). This replaces the first CPU-style pipeline and ISA, which
are in git history at commit `62ea839`. Phases and deliverables live in [roadmap.md](roadmap.md).

## 1. What the product is

A co-processor in the FPGA fabric of a Zynq SoC that runs small neural networks inside real-time loops (audio at
48 kHz, motor current loops at 10 to 50 kHz) with a fixed, cycle-exact latency. The ARM CPU loads models, tunes
and supervises, but it is never inside the fast loop.

| Item | Target |
|---|---|
| Board | PYNQ-Z2 class (Zynq-7020, 220 DSP slices, 140 BRAM36, on-board audio codec) |
| Clock | 150 MHz |
| Compute | 8 x 8 = 64 multiply-accumulates per cycle, 9.6 GMAC/s peak |
| Number format | int8 weights, int16 activations, 48-bit accumulation (W8A16) |
| On-chip model size | about 200 KB of weights (about 200k parameters) |
| Typical control net latency | about 1 us (estimate, measured in phase 5) |

## 2. System view

```mermaid
flowchart LR
  subgraph PS["ARM CPU, Linux (slow path)"]
    APP[Supervisor app] --> RT[Runtime] --> DRV[Driver]
  end
  subgraph PL["FPGA fabric (fast path)"]
    CSR[Registers, queue, loop program] --> SEQ[Sequencer]
    IN[Input adapter] --> ASR[Activation + state SRAM]
    WSR[Weight SRAM] --> MAC[8x8 MAC array]
    ASR --> MAC --> ACC[Accumulators] --> POST[Post-process] --> GRD[Safety guard] --> OUT[Output adapter]
    POST --> ASR
    IN -. trigger .-> SEQ
    SEQ -. issue .-> MAC
    DMA[DMA engine] --> WSR
    DMA <--> ASR
  end
  DRV <-->|AXI-Lite| CSR
  DRV --> DDR[(DDR)]
  DDR <-->|AXI HP| DMA
  PLANT[Plant: guitar signal or motor] --> IN
  OUT --> PLANT
```

The fast loop is `plant -> input adapter -> SRAM -> MAC array -> post-process -> guard -> output adapter -> plant`.
It never touches the CPU or DDR. DDR is used only to load models and, in host mode, for batch work.

## 3. Operating modes

| | Host mode | Loop mode |
|---|---|---|
| Started by | ARM writes `CTRL.start` | trigger: input adapter `sample_ready` or internal timer |
| Commands from | command queue (pushed by ARM) | loop program memory (on chip, written once at setup) |
| Uses DDR | yes, via DMA | no |
| Typical use | loading weights, batch CNNs, tests | audio effect, motor controller |
| Completion | `DONE` raises an interrupt | `LOOP_END` waits for the next trigger |

One loop iteration:

```
trigger --> IO_IN --> layer 1 --> layer 2 --> ... --> IO_OUT (through guard) --> LOOP_END --> idle
   |                                                      |
   +---- deadline counter starts                          +---- must arrive before DEADLINE cycles,
                                                                otherwise the guard outputs the fallback
```

## 4. Hardware blocks

| Group | File (`core/...`) | Job |
|---|---|---|
| control | `control/csr.sv` | AXI-Lite register bank |
| control | `control/cmd_queue.sv` | 16-entry FIFO of 128-bit descriptors (host mode) |
| control | `control/loop_mem.sv` | 256-descriptor loop program (loop mode) |
| control | `control/sequencer.sv` | picks the source, decodes, issues to units, tracks busy flags, deadline counter |
| control | `control/telemetry.sv` | cycle counts per run, worst case, miss counter, trace FIFO |
| memory | `memory/weight_sram.sv` | about 200 KB, 8 lanes x 64 bits, delivers 64 weights per cycle |
| memory | `memory/act_sram.sv` | 64 KB in two banks, ring buffers for history and state |
| memory | `memory/param_sram.sv` | biases, per-channel requant scales, activation lookup tables |
| dma | `dma/dma_engine.sv`, `dma/axi_master.sv` | strided 2-D copies between DDR and the SRAMs |
| compute | `compute/mac_row.sv` | 8 multipliers + 3-level adder tree |
| compute | `compute/mac_array.sv` | 8 rows sharing one broadcast input vector |
| compute | `compute/accumulator.sv` | 8 x 48-bit accumulators with bias add |
| compute | `compute/postproc.sv` | requantize, activation (ReLU, tanh, sigmoid via table), saturate |
| safety | `safety/guard.sv` | clamp, slew limit, deadline watchdog, latching fault logic |
| safety | `safety/fallback.sv` | bypass (audio) or fixed-point PI controller (motor) |
| io | `io/io_regs.sv` | common adapter interface (input and output windows, strobes) |
| io | `io/audio_i2s.sv` | I2S link to the on-board codec, 48 kHz |
| io | `io/adc_if.sv`, `io/pwm.sv` | phase-current ADC and 3-phase center-aligned PWM with dead time |
| top | `top/accel_top.sv` | AXI wrapper, clocking, interrupt |

### 4.1 MAC array

```
            x[k0..k0+7]  (8 x int16, broadcast to every row)
             |   |   |   |   |   |   |   |
 row 0  w -> x   x   x   x   x   x   x   x  -> adder tree -> acc[0]
 row 1  w -> x   x   x   x   x   x   x   x  -> adder tree -> acc[1]
  ...                                                         ...
 row 7  w -> x   x   x   x   x   x   x   x  -> adder tree -> acc[7]
        ^
        8 x int8 weights per row per cycle, from weight SRAM
```

- **Stream mode** (batch 1, loop mode): a new 8 x 8 weight block every cycle. All 64 multipliers busy even with a
  single input vector.
- **Hold mode** (batch M, host mode): one weight block is held while M input vectors stream past, one per cycle.
- Throughput is 64 MAC per cycle in both modes; pipeline latency is about 5 cycles.
- Each int8 x int16 multiply plus accumulate fits one DSP48E1 (25 x 18 multiplier, 48-bit accumulator), so the
  array uses 64 of 220 DSPs.

**Why not a systolic array.** A weight-stationary systolic array spends 15 cycles filling and draining per 8 x 8
tile. At batch 1 that dominates: the example motor network below takes about 1,440 cycles systolic versus about
120 cycles here. At 8 x 8 and 16 x 16 the broadcast wires and adder trees are cheap on an FPGA. A systolic layout
pays off at 32 x 32 and up, and can be swapped in later without changing the command set.

### 4.2 Memory

| Memory | Size | Organisation | BRAM36 (approx.) |
|---|---|---|---|
| Weight SRAM | about 200 KB | 8 lanes x 64-bit, 64 B per cycle | 56 |
| Activation + state SRAM | 64 KB | 2 banks (ping-pong in host mode) | 16 |
| Param SRAM | 16 KB | biases, scales, lookup tables | 4 |
| Loop program + queue | 4 KB + 256 B | 128-bit words | 2 |
| Trace FIFO | 16 KB | telemetry samples for the ARM | 4 |
| **Total** | | | **about 82 of 140** |

**Ring buffers.** `CONFIG` declares regions of the activation SRAM as rings. In loop mode each ring's write
pointer advances once per iteration, so commands address history relative to "now" (`ring0[-3]` is the sample
from three iterations ago). This holds dilated-convolution taps for audio and previous states for control.

### 4.3 Post-process

`acc (48-bit) + bias -> x scale (int32, per channel) -> >> shift with rounding -> activation -> saturate to int16`

Activations: none, ReLU, or tanh / sigmoid from a 256-entry table with linear interpolation.

### 4.4 Safety guard

Every value sent to an output adapter passes through the guard:

1. **Clamp** to `[OUT_MIN, OUT_MAX]`.
2. **Slew limit**: `|y - y_prev| <= SLEW_MAX`.
3. **Deadline watchdog**: if `IO_OUT` has not happened `DEADLINE` cycles after the trigger, output the fallback.
4. **Fallback**: dry input (audio) or a fixed-point PI controller on the current error (motor).
5. **Latch**: after `FAULT_LIMIT` consecutive faults, stay on fallback until the ARM clears it.

All limits are registers, set by the runtime from the model file.

### 4.5 I/O adapters

Every adapter implements `io_regs`: an input window of up to 16 x int16 with a `sample_ready` strobe, and an
output window of up to 8 x int16 with an `out_valid` strobe. The adapter is chosen when the FPGA image is built.

| Adapter | Inputs | Outputs | Trigger |
|---|---|---|---|
| Audio | codec ADC sample (24-bit, top 16 bits used) | codec DAC sample | every sample, 48 kHz |
| Motor | phase currents, bus voltage, encoder (optional) | 3 PWM duty cycles | PWM period, 10 to 50 kHz |
| Test | written by the ARM or the testbench | read back | timer |

## 5. Command set

Every command is one 128-bit descriptor.

| Bits | Field | Notes |
|---|---|---|
| 127:120 | opcode | |
| 119:112 | flags | per-command (mode, accumulate, activation, ring) |
| 111:96 | src | SRAM address of input |
| 95:80 | wgt | weight or param address |
| 79:64 | dst | SRAM address of output |
| 63:48 | M | rows (batch); 1 in loop mode |
| 47:32 | K | input size |
| 31:16 | N | output size |
| 15:0 | arg | command-specific |

`LOAD` and `STORE` reuse bits 111:80 as a 32-bit DDR address.

| Op | Command | Does |
|---|---|---|
| `0x01` | `LOAD` | DMA from DDR into weight, activation or param SRAM (`flags` picks which) |
| `0x02` | `STORE` | DMA from activation SRAM to DDR |
| `0x03` | `MATMUL` | `dst[M x N] (+)= src[M x K] * W[K x N]`; `flags.stream`, `flags.acc`, `flags.bias` |
| `0x04` | `POST` | requantize and activate `N` accumulators into `dst` |
| `0x05` | `IO_IN` | copy the adapter input window into a ring |
| `0x06` | `IO_OUT` | send values through the guard to the adapter output window |
| `0x07` | `CONFIG` | rings, scale table base, activation table, guard limits |
| `0x08` | `FENCE` | wait until units in `flags` are idle |
| `0x09` | `LOOP_END` | end of loop program; wait for the next trigger |
| `0x0F` | `DONE` | host mode: set `STATUS.done`, raise the interrupt |

Opcodes `0x0A` to `0xFF` are free for extensions (vector ops, pooling, softmax).

Example loop program (motor controller, 20 kHz):

```
IO_IN     ring0                          ; i_d, i_q, i_d_ref, i_q_ref -> ring0
MATMUL    src=ring0[-2..0] w=L1 dst=h1   stream bias   ; 12 -> 64
POST      h1 relu
MATMUL    src=h1 w=L2 dst=h2             stream bias   ; 64 -> 64
POST      h2 relu
MATMUL    src=h2 w=L3 dst=y              stream bias   ; 64 -> 3
POST      y none
IO_OUT    y -> pwm[0..2]                 ; through the guard
LOOP_END
```

### Control registers (AXI-Lite)

| Offset | Name | Use |
|---|---|---|
| `0x00` | `CTRL` | start (host mode), loop enable, soft reset, interrupt enable |
| `0x04` | `STATUS` | busy, done, fault, on-fallback, queue full |
| `0x08` | `CMD_PUSH` | four 32-bit writes build one descriptor |
| `0x0C` | `LOOP_ADDR` / `0x10` `LOOP_DATA` | write the loop program |
| `0x14` | `TRIGGER` | source (adapter or timer) and timer period |
| `0x18` | `DEADLINE` | cycles from trigger to `IO_OUT` |
| `0x1C` to `0x28` | `OUT_MIN`, `OUT_MAX`, `SLEW_MAX`, `FAULT_LIMIT` | guard settings |
| `0x2C` | `LAST_CYCLES` | cycles of the last run |
| `0x30` | `MAX_CYCLES` | worst case since reset |
| `0x34` | `RUNS` / `0x38` `MISSES` | iteration and deadline-miss counters |
| `0x3C` | `VERSION` | array size, adapter type, feature bits |

## 6. Software

```mermaid
flowchart LR
  T[PyTorch model] --> Q[Quantize W8A16] --> X[ONNX] --> C[accelc compiler] --> F[.accel file] --> R[Runtime on ARM]
  G[Golden model, NumPy] -. checks .- Q
  G -. checks .- C
  G -. checks .- R
```

### Compiler passes (`compiler/accelc`)

| Pass | Does |
|---|---|
| import | ONNX to internal graph; rejects unsupported ops with a clear message |
| lower | Conv1D to MATMUL (im2col or ring taps), fold bias and activation into POST |
| tile | split into 8 x 8 blocks; pick stream or hold mode from batch size |
| allocate | place tensors and rings in SRAM; reuse dead space; fail if the model does not fit |
| schedule | order commands, overlap loads, insert only needed FENCEs |
| emit | pack descriptors and write the `.accel` file |

### `.accel` file

```
header    magic, format version, array size, required features, adapter type
weights   int8, laid out in 8 x 8 blocks in stream order
params    biases, scales, activation tables
setup     host-mode program: LOADs + CONFIG
loop      loop-mode program (optional)
io map    which input and output slots mean what, with scaling
quant     per-tensor scales, so the runtime can convert to and from real units
guard     default limits and fallback choice
```

### Runtime (`runtime/`)

```python
from accel import Accelerator

acc = Accelerator("/dev/uio0")
model = acc.load("amp.accel")            # checks VERSION, DMAs weights, writes loop program
model.start_loop(trigger="adapter", deadline_us=15, fallback="bypass")
print(acc.telemetry())                   # runs, misses, worst-case cycles
model.stop_loop()
```

A C library (`libaccel`) exposes the same calls for firmware-style use.

## 7. Budgets (estimates)

| Workload | MACs per run | Cycles (est.) | Time at 150 MHz | Budget |
|---|---|---|---|---|
| Motor neural MPC, 12-64-64-3 | about 5,100 | about 120 | about 0.8 us | 50 us (20 kHz) |
| Audio amp example, 10 layers of 32 x 32 | about 10,000 | about 260 | about 1.7 us | 20.8 us (48 kHz) |
| Fault-detect CNN, 128 positions | about 720,000 | about 13,000 | about 85 us | 1 ms window |

## 8. Extension points

| To add | Touch |
|---|---|
| New activation | a lookup table in param SRAM, one `POST` flag, one compiler mapping |
| New operation (pooling, softmax, LayerNorm) | a vector unit beside post-process, a new opcode, a compiler lowering |
| Bigger array | `ROWS` / `COLS` parameters; check DSP count and timing |
| New sensor or actuator | a new adapter behind `io_regs` |
| New board | a new `fpga/<board>/` project and constraints |
