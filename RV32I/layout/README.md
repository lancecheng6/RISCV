# RV32I Single-Cycle CPU — ASIC Implementation

A 32-bit RISC-V (RV32I base integer instruction set) single-cycle processor designed in Verilog and implemented in **SkyWater 130nm** CMOS technology via OpenLane.

## Overview

This is a single-cycle RV32I CPU that executes one instruction per clock cycle. It supports the full RV32I base integer instruction set (40 instructions):

- **ALU operations**: ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND
- **Immediate operations**: ADDI, SLTI, SLTIU, ANDI, ORI, XORI, SLLI, SRLI, SRAI
- **Memory access**: LB, LH, LW, LBU, LHU, SB, SH, SW
- **Branches**: BEQ, BNE, BLT, BGE, BLTU, BGEU
- **Jumps**: JAL, JALR
- **Upper immediate**: LUI, AUIPC
- **Synchronization**: FENCE
- **System**: ECALL, EBREAK

## Architecture

The CPU is partitioned into 4 major modules:

```
                    ┌─────────────────┐
                    │  Instruction    │
                    │  Memory (ROM)   │ ← External plugin
                    └────────┬────────┘
                             │ 32-bit Instruction
                             ▼
┌─────────────────────────────────────────────────────┐
│  ┌─────────────────────────────────────────────────┐│
│  │            Decoder_Control                      ││
│  │  ┌────────────┐ ┌──────────┐ ┌──────────────┐  ││
│  │  │ Main       │ │ ALU      │ │ ImmGen       │  ││
│  │  │ Control    │ │ Control  │ │ (Immediate)  │  ││
│  │  └────────────┘ └──────────┘ └──────────────┘  ││
│  └─────────────────────────────────────────────────┘│
└──────────────────────┬──────────────────────────────┘
                       │ Control signals + Immediate
                       ▼
┌─────────────────────────────────────────────────────┐
│             Reg_ALU_Core                             │
│  ┌──────────────┐  ┌──────────────┐  ┌───────────┐  │
│  │ Register File│  │ ALU Operand │  │    ALU    │  │
│  │ (32×32-bit)  │  │ Muxes       │  │           │  │
│  └──────────────┘  └──────────────┘  └───────────┘  │
└────────┬─────────────────────────────────┬───────────┘
         │ ALUResult /                     │ MemWriteData
         │ PC+4                            │
         ▼                                 ▼
┌────────────────────┐           ┌────────────────────┐
│    MEM_WB_Stage    │           │   Data RAM         │
│  ┌──────────────┐  │           │   (External)       │
│  │ Write-back   │  │           └────────────────────┘
│  │ Mux          │  │                      │
│  └──────────────┘  │                      │ MemData
└────────┬───────────┘                      │
         │                                  │
         └────────────────┬─────────────────┘
                          ▼
                    Reg_ALU_Core.Register_File (write-back)
```

### Module Descriptions

| Module | Function | Key Components |
|--------|----------|---------------|
| **IF_Stage** | Instruction Fetch | PC register, PC+4 adder, branch target adder, 3-input next-PC mux |
| **Decoder_Control** | Decode & Control | Main Control (opcode decoder), ALU Control (funct3/funct7 decoder), ImmGen (5 immediate formats) |
| **Reg_ALU_Core** | Execute | Register File (32×32-bit, x0 hardwired to 0), ALU operand muxes, ALU (11 operations) |
| **MEM_WB_Stage** | Memory & Write-back | 3-input write-back mux (ALU result / RAM data / PC+4) |

## RTL Verification

The design was verified through progressive testbenches:

| Test | Scope | Results |
|------|-------|---------|
| IF_Stage | Reset, PC+4, branches, JALR | 9/9 PASS |
| Decoder_Control | All opcodes, imm formats, ALU control | 114/114 PASS |
| Reg_ALU_Core | RegFile read/write, x0 protection, all ALU ops, flags | 40/40 PASS |
| Top-level integration | 5-instruction data path (ADDI→ADD→SW→LW) | 5/5 PASS |
| Full functional | 36 instructions: all ALU ops, memory, branches | 25/25 PASS |
| **Control flow** | Loop (3+2+1 sum) + JAL subroutine + JALR return | **3/3 PASS** |

### Control Flow Test Trace

```
Cycle  PC    x1   x2   Action
───── ───── ─── ──── ────────────────────
  0    0x08   3    0   beq — x1≠0, not taken
  1    0x0C   3    3   add — x2 = 0+3
  2    0x10   2    3   addi — x1 = 3-1
  3    0x14   2    3   jal — jump back to 0x08
  ... (3 iterations of loop, x2 accumulates 3+2+1=6)
 12    0x08   0    6   beq — x1==0 → EXIT loop
 13    0x18  0x1C   6   jal x1,+8 → x1=0x1C, PC→0x20
 14    0x20  0x1C   6   addi x2,x2,0 (subroutine body)
 15    0x24  0x1C   6   jalr x0,0(x1) → PC→0x1C
 16    0x1C  0x1C   6   ★ sw x2,8(x0) → RAM[8]=6 ✅
```

## ASIC Layout Results

```
rv32i_top @ SkyWater 130nm — OpenLane v1.0.2
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  Synthesis           →  6,595 standard cells
  Die dimensions      →  492 × 492 µm = 0.242 mm²
  Core cell area      →  72,717 µm² (30% utilization)
  DRC violations      →  0  ✅
  LVS errors          →  0  ✅ (Netlists match uniquely)
  GDS XOR check       →  Clean (KLayout vs Magic)  ✅
  Antenna violations  →  0  ✅
  Hold slack          →  All MET (worst 0.39ns)  ✅
  Setup WNS           →  -1.13ns @ 10ns period
  Routing time        →  ~32 minutes
  GDS file size       →  22 MB
```

All 42 OpenLane steps completed successfully through signoff:

| Step | Tool | Status |
|------|------|--------|
| Linting | Verilator | 0 errors ✅ |
| Synthesis | Yosys | 6,595 cells ✅ |
| STA | OpenROAD | Multi-corner ✅ |
| Floorplanning | OpenROAD | 492×492µm ✅ |
| IO Placement | OpenROAD | 163 signal pins ✅ |
| PDN | OpenROAD | Power grid ✅ |
| Global/Detail Placement | OpenROAD | 30% density ✅ |
| Clock Tree Synthesis | OpenROAD | Clock tree ✅ |
| Global Routing | OpenROAD | Antenna repair ✅ |
| Detailed Routing | TritonRoute | 0 DRC violations ✅ |
| SPEF Extraction | OpenROAD | min/nom/max corners ✅ |
| GDS Streaming | Magic + KLayout | Both ✅ |
| LVS | Netgen | Match ✅ |
| DRC | Magic | 0 violations ✅ |
| ERC | OpenROAD | Pass ✅ |
| Antenna Check | OpenROAD | 0 violations ✅ |

### Timing Analysis

| Condition | Setup Slack | Hold Slack |
|-----------|:-----------:|:----------:|
| Worst path (max) | **-1.13ns** VIOLATED | 0.39ns MET ✅ |

The setup violation at 10ns (100 MHz target) is expected for a single-cycle CPU — the critical path spans instruction fetch → decode → register read → ALU → write-back. The design can reliably run at approximately **90 MHz** (11.13ns period) on Sky130. This is why real CPUs use pipelining.

## I/O Pin Map

```
  ┌──────────────────────────────────────────────────────┐
  │                    NORTH (Y=512µm)                    │
  │                 Rst (INPUT)  ◄──────                  │
  │                                                       │
  │   dmem_we ◄──                                        │
  │   (OUTPUT)                                            │
  │                                  imem_addr[31:0]  ►  │
  │                                  (OUTPUT)             │
  │                     EAST          imem_data[31:0]  ► │
  │                     (X=501µm)    (INPUT)              │
  │            ┌──────────────┐       dmem_addr[31:0]  ► │
  │            │              │       (OUTPUT)             │
  │   SOUTH    │  rv32i_top   │       dmem_rdata[31:0]  ►│
  │   (Y=2µm)  │              │       (INPUT)              │
  │            └──────────────┘       dmem_wdata[31:0]  ► │
  │                                      (OUTPUT)          │
  │   Clk (INPUT)  ──►                                    │
  │                                                       │
  └──────────────────────────────────────────────────────┘
```

| Signal | Direction | Pin# | Location (µm) | Description |
|--------|-----------|:----:|:-------------:|-------------|
| Clk | INPUT | 1 | (402.7, 2.0) S | Clock (positive edge) |
| Rst | INPUT | 2 | (241.7, 512.1) N | Reset (active-high, synchronous) |
| imem_addr[31:0] | OUTPUT | 3–34 | (501.4, Y varies) E | PC address → Instruction ROM |
| imem_data[31:0] | INPUT | 35–66 | (501.4, Y varies) E | Instruction ← Instruction ROM |
| dmem_addr[31:0] | OUTPUT | 67–98 | (501.4, Y varies) E | Address → Data RAM |
| dmem_rdata[31:0] | INPUT | 99–130 | (501.4, Y varies) E | Read data ← Data RAM |
| dmem_wdata[31:0] | OUTPUT | 131–162 | (501.4, Y varies) E | Write data → Data RAM |
| dmem_we | OUTPUT | 163 | (71.1, 2.0) S | Write enable → Data RAM |

**Notes:**
- Power pins (VPWR=VDD, VGND=VSS) are not listed in the signal table above.
- All bus pins (imem_*, dmem_*) are on the **EAST edge**, with bit index 0 at the bottom and bit 31 at the top.
- Clk is on the **SOUTH edge**; Rst is on the **NORTH edge**; dmem_we is on the **SOUTH edge**.
- Pin coordinates are in the DEF coordinate system (1 unit = 0.001 µm, so 501370 = 501.37 µm).
- The die size is approximately 502 × 512 µm.

## Design Files

```
/root/RISCV/rtl/
├── rv32i_top.v             # Top-level module (wire definitions + 4 module instantiations)
├── IF_Stage.v              # Instruction Fetch (PC reg + 2 adders + 3-input mux)
├── Decoder_Control.v       # Decode & Control (Main Ctrl + ImmGen + ALU Ctrl)
├── Reg_ALU_Core.v          # Execute (RegFile + ALU + operand muxes)
├── MEM_WB_Stage.v          # Write-back (3-way mux)
├── tb_rv32i_top.v          # Basic integration test (5 instructions)
├── tb_rv32i_top_full.v     # Full functional test (36 instructions, 25 checks)
└── tb_rv32i_top_ctrl.v     # Control flow test (loop + subroutine call/return)
```

## GDS Layout

The final GDSII file (22 MB) is available at:
```
layout/rv32i_top.gds
```

Open with **KLayout** for visual inspection.

## How to Interface

To use this CPU on a test board:

1. **Connect Clk** (SOUTH edge) to your clock source (~90 MHz max for timing closure)
2. **Connect Rst** (NORTH edge) — drive high, then low to start execution
3. **Wire imem_addr[31:0]** (EAST edge) to your Instruction ROM address bus
4. **Drive imem_data[31:0]** (EAST edge) with instructions from your ROM
5. **Wire dmem_addr/dmem_wdata/dmem_we** (EAST/SOUTH edge) to your Data RAM
6. **Drive dmem_rdata** (EAST edge) with data read from your RAM

## License

This project is for educational purposes. See the RISC-V Instruction Set Manual for ISA specification details.
