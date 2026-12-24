## Development Log

### 2026-12-24 — Milestone 1: Environment Setup and Component Verification

#### Objective

The first milestone verifies that the three hardware components
provided by taxi operate correctly with the interface widths
required by MyCPU.

Before integrating these components into the SoC, I tested each
component independently to isolate potential configuration and
interface compatibility issues.

#### 1. Development Environment

The project builds on my existing MyCPU implementation.

| Component | Version |
|---|---|
| Operating System | Ubuntu 24.04.5 LTS (WSL) |
| MyCPU working revision | decab2e |
| Python | 3.12.3 |
| Verilator | 5.054 |
| cocotb | 2.0.1 |
| cocotb-test | 0.2.6 |
| pytest | 8.3.4 |
| cocotbext-axi | 0.1.28 |
| cocotbext-eth | 0.1.28 |
| scapy | 2.8.0 |

The Python virtual environment is located at `build/eth/venv`.

Running `python -m pip check` reported no broken requirements.

#### 2. External Dependency Management

I extended the top-level Makefile with four fetch targets
using the existing `scripts/fetch-repo.sh` mechanism.

| Component | Commit | Make Target |
|---|---|---|
| taxi | cc70b27 | fetch-taxi |
| FreeRTOS-Kernel | 8959280 | fetch-freertos-kernel |
| FreeRTOS-Plus-TCP | b86ad08 | fetch-freertos-tcp |
| libslirp | 73e7e5f | fetch-libslirp |

```bash
make fetch-taxi
make fetch-freertos-kernel
make fetch-freertos-tcp
make fetch-libslirp
```

Each dependency is fetched using its full commit SHA to
ensure reproducibility across different development environments.

I verified the checked-out revisions using `git rev-parse`.

#### 3. Hardware Interface Configuration

The planned Ethernet datapath consists of three taxi components.

```mermaid
flowchart TD
    A["GMII Interface"] <-->|8-bit| B["Ethernet MAC"]
    B <-->|32-bit AXI-Stream| C["AXI DMA"]
    C <-->|32-bit AXI4| D["AXI Adapter"]
    D <-->|32-bit AXI4-Lite| E["MyCPU Interconnect"]
    E <--> F["RAM"]
```

The diagram shows the planned integration. At this milestone,
the three taxi components were tested independently.

##### Ethernet MAC

The default MAC testbench uses an 8-bit AXI-Stream interface.
I changed `PARAM_AXIS_DATA_W` to 32 to match the DMA data width.

The GMII interface transfers one byte per cycle, while a
32-bit AXI-Stream transfer can carry four bytes per beat.

```bash
make -C externals/taxi/src/eth/tb/taxi_eth_mac_1g_fifo \
    PARAM_AXIS_DATA_W=32
```

##### AXI DMA

The default DMA testbench uses 16-bit addresses.

MyCPU RAM occupies the address range from `0x80000000`
to `0x803FFFFF`. A 16-bit address cannot represent this range.

I therefore configured the DMA testbench to use 32-bit
AXI addresses.

```bash
make -C externals/taxi/src/dma/tb/taxi_axi_dma \
    PARAM_AXI_ADDR_W=32
```

##### AXI4-to-AXI4-Lite Adapter

The DMA engine uses AXI4, while the existing MyCPU
interconnect uses AXI4-Lite.

The adapter converts AXI4 transactions into AXI4-Lite
transactions, allowing the DMA to access MyCPU RAM.

```bash
make -C externals/taxi/src/axi/tb/taxi_axi_axil_adapter
```

#### 4. Build Artifact Isolation

During the initial MAC test, the default build configuration
generated the following files inside the taxi repository:

- `sim_build/`
- `results.xml`
- `__pycache__/`

These generated files prevented the taxi working tree from
satisfying the project's cleanliness requirement.

I redirected the simulation outputs into `build/eth/`
using the following environment variables.

| Variable | Purpose |
|---|---|
| PYTHONDONTWRITEBYTECODE | Prevent Python bytecode generation |
| SIM_BUILD | Specify the simulation build directory |
| COCOTB_RESULTS_FILE | Specify the XML result path |

For example, the MAC test was executed as follows:

```bash
export PYTHONDONTWRITEBYTECODE=1
set -o pipefail

SIM_BUILD="$PWD/build/eth/sim-mac" \
COCOTB_RESULTS_FILE="$PWD/build/eth/results-mac.xml" \
make -C externals/taxi/src/eth/tb/taxi_eth_mac_1g_fifo \
    PARAM_AXIS_DATA_W=32 \
    2>&1 | tee build/eth/taxi-mac.log
```

The same output isolation strategy was applied to
the DMA and adapter tests.

#### 5. Test Results

| Component | Tests | Passed | Failed | Skipped | Exit Code |
|---|---:|---:|---:|---:|---:|
| Ethernet MAC | 8 | 8 | 0 | 0 | 0 |
| AXI DMA | 8 | 8 | 0 | 0 | 0 |
| AXI Adapter | 28 | 28 | 0 | 0 | 0 |
| Total | 44 | 44 | 0 | 0 | |

| Component | Simulation Time (ns) | Wall-clock Time (s) |
|---|---:|---:|
| Ethernet MAC | 2579896.01 | 26.12 |
| AXI DMA | 1848900.01 | 27.26 |
| AXI Adapter | 8628320.03 | 206.34 |

The test logs are stored at:

- `build/eth/taxi-mac.log`
- `build/eth/taxi-dma.log`
- `build/eth/taxi-adapter.log`

I verified the cleanliness of the external repository using:

```bash
git -C externals/taxi status --porcelain --ignored
```

The command produced no output.

#### 6. Findings and Limitations

All 44 standalone test cases passed with the required
interface configurations.

These results establish a functional baseline for the
individual hardware components.

The following properties still require integration testing:

- Correct data transfer between the MAC and DMA.
- Correct AXI4-to-AXI4-Lite transactions through the adapter.
- Unaligned memory accesses.
- DMA error propagation.
- DMA write throughput under the target RAM timing.

#### 7. Next Step

Milestone 2 will implement a SystemVerilog wrapper that
connects the three taxi components and exposes flat ports
for integration with Chisel.

The first integration test will receive a 1,514-byte
Ethernet frame through GMII, transfer it into a RAM model
using DMA, and verify the received data byte by byte.