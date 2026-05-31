# RV32I Single-Cycle Processor

A 32-bit single-cycle RISC-V processor implementing the **RV32I base integer instruction set** (40 instructions), designed in Verilog and implemented in **SkyWater 130nm** CMOS technology.

## Project Scope

- Full RV32I ISA support: ALU (R-type), immediate (I-type), memory (load/store), branches (B-type), jumps (JAL/JALR), LUI/AUIPC
- 4-stage modular architecture: IF_Stage → Decoder_Control → Reg_ALU_Core → MEM_WB_Stage
- Single-cycle execution (1 CPI)
- Async-read / sync-write register file with x0 hardwired to 0
- Dedicated Zero / Less / LessU comparison flags for branch condition decoding
- 163 signal pins in the final layout

## Tools Used

| Tool | Purpose |
|------|---------|
| [Icarus Verilog](http://iverilog.icarus.com/) | RTL simulation and verification |
| [GTKWave](http://gtkwave.sourceforge.net/) | Waveform debugging and inspection |
| [OpenLane](https://github.com/The-OpenROAD-Project/OpenLane) | Full ASIC backend flow (synthesis → GDS) |
| [Yosys](https://yosyshq.net/yosys/) | RTL synthesis to gate-level netlist |
| [OpenROAD](https://theopenroadproject.org/) | Floorplanning, placement, CTS, STA, routing |
| [TritonRoute](https://github.com/The-OpenROAD-Project/TritonRoute) | Detailed routing |
| [Magic](http://opencircuitdesign.com/magic/) | GDS streaming, DRC, LEF generation |
| [KLayout](https://www.klayout.de/) | GDS visualization and XOR verification |
| [Netgen](http://opencircuitdesign.com/netgen/) | LVS (layout vs. schematic) comparison |
| [SkyWater 130nm PDK](https://github.com/google/skywater-pdk) | Open-source process design kit (sky130A) |
| [Docker](https://www.docker.com/) | Container runtime for OpenLane toolchain |
| [VcXsrv](https://sourceforge.net/projects/vcxsrv/) | X11 server for WSL GUI (GTKWave) |

## Directory Structure

```
/root/RISCV/RV32I
├── README.md                 # Project overview (this file)
├── rtl/                      # Verilog source code
│   ├── rv32i_top.v           # Top-level module
│   ├── IF_Stage.v            # Instruction fetch
│   ├── Decoder_Control.v     # Decode and control
│   ├── Reg_ALU_Core.v        # Register file and ALU
│   ├── MEM_WB_Stage.v        # Memory and write-back
│   ├── tb_rv32i_top.v        # Basic integration testbench
│   ├── tb_rv32i_top_full.v   # Full functional testbench
│   └── tb_rv32i_top_ctrl.v   # Control-flow testbench
└── layout/                   # ASIC output files
    ├── README.md             # Layout and pin mapping details
    └── rv32i_top.gds         # Final GDSII layout (22 MB)
```

## Verification Results

| Testbench | Tests | Result |
|-----------|:-----:|:------:|
| IF_Stage | 9 | ✅ All pass |
| Decoder_Control | 114 | ✅ All pass |
| Reg_ALU_Core | 40 | ✅ All pass |
| Top-level integration | 5 | ✅ All pass |
| Full functional (36 instructions) | 25 | ✅ All pass |
| Control flow (loop + subroutine) | 3 | ✅ All pass |

## ASIC Implementation

Final layout on SkyWater 130nm:

- **6,595** standard cells
- **492 × 492 µm** die size
- **0 DRC violations**
- **0 LVS errors**
- **0 antenna violations**
- GDS produced by Magic and KLayout (XOR match verified)

See `layout/README.md` for the complete I/O pin map and timing analysis.

## References

- [RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture](https://github.com/riscv/riscv-isa-manual)
- [OpenLane Documentation](https://openlane.readthedocs.io/)
- [SkyWater 130nm PDK](https://skywater-pdk.readthedocs.io/)
