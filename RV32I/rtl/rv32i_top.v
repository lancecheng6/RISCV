// =============================================================================
// RV32I Single-Cycle CPU — Top Module Skeleton
// 定義：四大模組之間的 wire 與實例化連線，不含內部邏輯
// =============================================================================
`timescale 1ns/1ps

module rv32i_top (
    // ---- Global ----
    input  wire        Clk,
    input  wire        Rst,

    // ---- Instruction Memory Interface (ROM, external) ----
    output wire [31:0] imem_addr,     // Address to ROM
    input  wire [31:0] imem_data,     // Instruction from ROM

    // ---- Data Memory Interface (RAM, external) ----
    output wire [31:0] dmem_addr,     // Address to RAM
    output wire [31:0] dmem_wdata,    // Write data to RAM
    input  wire [31:0] dmem_rdata,    // Read data from RAM
    output wire        dmem_we        // Write enable to RAM (1=write)
);

    // =========================================================================
    // Wire Declarations
    // =========================================================================

    // ---- IF_Stage ----
    wire [31:0] PC;                   // Current Program Counter → imem_addr
    wire [31:0] PC_Plus4;             // PC + 4 (for JAL/JALR writeback)

    // ---- Decoder_Control ----
    wire [31:0] Instruction;          // Current instruction (alias: imem_data)
    wire        RegWrite;             // Register file write enable
    wire        ALUSrc;               // ALU operand B: 0=rs2, 1=Imm
    wire        ALUSrcA;              // ALU operand A: 0=rs1, 1=PC (for AUIPC)
    wire [ 1:0] MemtoReg;             // Write-back: 00=ALU, 01=dmem_rdata, 10=PC+4
    wire        MemWrite;             // Data memory write enable (→ dmem_we)
    wire        Branch;               // Branch instruction flag
    wire        Jump;                 // Jump instruction flag (JAL or JALR)
    wire        JALR;                 // JALR specific (target via ALUResult → IF_Stage)
    wire [ 3:0] alu_ctrl;             // ALU operation select
    wire [31:0] Imm;                  // Generated immediate value

    // ---- Reg_ALU_Core ----
    wire [31:0] ALUResult;            // ALU computation result
    wire [31:0] MemWriteData;         // Data to write to RAM (rs2 value)
    wire        Zero;                 // ALU zero flag (result == 0)
    wire        Less;                 // Signed less-than (rs1 < rs2, for BLT/BGE)
    wire        LessU;                // Unsigned less-than (rs1 < rs2, for BLTU/BGEU)
    // Register addresses (extracted from Instruction bits)
    wire [ 4:0] rs1_addr;
    wire [ 4:0] rs2_addr;
    wire [ 4:0] rd_addr;

    // ---- MEM_WB_Stage ----
    wire [31:0] WB_Data;              // Final write-back data to Register File

    // ---- Branch Condition Decoder (Top-level) ----
    wire [ 2:0] funct3;               // From instruction[14:12]
    wire        branch_taken;          // Condition met for this branch type

    // =========================================================================
    // Instruction Bit Field Extraction
    // =========================================================================
    assign rs1_addr   = Instruction[19:15];
    assign rs2_addr   = Instruction[24:20];
    assign rd_addr    = Instruction[11:7];
    assign funct3     = Instruction[14:12];

    // =========================================================================
    // Branch Condition Decode
    // =========================================================================
    // 根據 funct3 解碼 6 種條件分支的比較結果
    assign branch_taken =
        (funct3 == 3'b000) ? Zero          :  // BEQ
        (funct3 == 3'b001) ? ~Zero         :  // BNE
        (funct3 == 3'b100) ? Less          :  // BLT  (signed)
        (funct3 == 3'b101) ? ~Less         :  // BGE  (signed)
        (funct3 == 3'b110) ? LessU         :  // BLTU (unsigned)
        (funct3 == 3'b111) ? ~LessU        :  // BGEU (unsigned)
        1'b0;

    // =========================================================================
    // PCSrc Generation (computed in Top from Branch/Jump + condition)
    // =========================================================================
    wire PCSrc;
    assign PCSrc = (Branch & branch_taken) | Jump;

    // =========================================================================
    // Memory Interface Assignments
    // =========================================================================
    assign imem_addr    = PC;
    assign Instruction  = imem_data;
    assign dmem_addr    = ALUResult;
    assign dmem_wdata   = MemWriteData;
    assign dmem_we      = MemWrite;

    // =========================================================================
    // Module Instantiations
    // =========================================================================

    // ---- IF_Stage (取指大模組) ----
    //   Inputs : Clk, Rst, Imm, PCSrc, ALUResult (for JALR)
    //   Outputs: PC, PC_Plus4
    //   next_PC = JALR ? ALUResult : (PCSrc ? PC+Imm : PC+4)
    IF_Stage u_if (
        .Clk       (Clk),
        .Rst       (Rst),
        .PCSrc     (PCSrc),
        .JALR      (JALR),          // NEW: JALR → use ALUResult as jump target
        .Imm       (Imm),
        .ALUResult (ALUResult),     // NEW: for JALR jump target
        .PC        (PC),
        .PC_Plus4  (PC_Plus4)
    );

    // ---- Decoder_Control (解碼與控制大模組) ----
    //   Inputs : Instruction (from ROM)
    //   Outputs: control signals + alu_ctrl + Imm
    Decoder_Control u_dec (
        .Instruction (Instruction),
        .RegWrite    (RegWrite),
        .ALUSrc      (ALUSrc),
        .ALUSrcA     (ALUSrcA),      // NEW: select rs1 (0) or PC (1) for ALU op A
        .MemtoReg    (MemtoReg),     // CHANGED: now [1:0]
        .MemWrite    (MemWrite),
        .Branch      (Branch),
        .Jump        (Jump),
        .JALR        (JALR),         // NEW: JALR specific
        .alu_ctrl    (alu_ctrl),
        .Imm         (Imm)
    );

    // ---- Reg_ALU_Core (運算核心大模組) ----
    //   Inputs : Clk, Rst, control signals, rs1/rs2/rd addr, Imm, WB_Data, PC
    //   Outputs: ALUResult, MemWriteData, Zero, Less, LessU
    Reg_ALU_Core u_core (
        .Clk          (Clk),
        .Rst          (Rst),
        .RegWrite     (RegWrite),
        .ALUSrc       (ALUSrc),
        .ALUSrcA      (ALUSrcA),      // NEW: select ALU operand A source
        .alu_ctrl     (alu_ctrl),
        .rs1_addr     (rs1_addr),
        .rs2_addr     (rs2_addr),
        .rd_addr      (rd_addr),
        .Imm          (Imm),
        .PC           (PC),           // NEW: for AUIPC
        .WB_Data      (WB_Data),
        .ALUResult    (ALUResult),
        .MemWriteData (MemWriteData),
        .Zero         (Zero),
        .Less         (Less),         // NEW: signed less-than
        .LessU        (LessU)         // NEW: unsigned less-than
    );

    // ---- MEM_WB_Stage (訪存與寫回大模組) ----
    //   Inputs : ALUResult, PC_Plus4, MemData, MemtoReg[1:0]
    //   Outputs: WB_Data (to Register File)
    MEM_WB_Stage u_mem (
        .ALUResult (ALUResult),
        .PC_Plus4  (PC_Plus4),
        .MemData   (dmem_rdata),
        .MemtoReg  (MemtoReg),        // CHANGED: now [1:0]
        .WB_Data   (WB_Data)
    );

endmodule
