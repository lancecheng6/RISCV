// =============================================================================
// IF_Stage — Instruction Fetch Stage (取指大模組)
//
// 內含元件：
//   - PC 暫存器（同步重置，Active-High）
//   - PC+4 加法器
//   - 分支目標加法器（PC + Imm）
//   - 下一條 PC 多工器（3 輸入優先編碼）
//
// 下一條 PC 優先級（由高至低）：
//   1. JALR → ALUResult & 32'hFFFFFFFE（來自 ALU 的 rs1+imm，LSB 清 0）
//   2. PCSrc → PC + Imm（分支 / JAL）
//   3. 預設  → PC + 4
// =============================================================================
`timescale 1ns/1ps

module IF_Stage (
    // ---- Global ----
    input  wire        Clk,          // Clock (positive edge)
    input  wire        Rst,          // Synchronous reset, active-high (1 = reset)

    // ---- Control ----
    input  wire        PCSrc,        // 0 = PC+4, 1 = branch/JAL target
    input  wire        JALR,         // JALR flag: use ALUResult as target (higher priority than PCSrc)

    // ---- Inputs for target calculation ----
    input  wire [31:0] Imm,          // Immediate from Decoder_Control (for PC + Imm)
    input  wire [31:0] ALUResult,    // ALU result from Reg_ALU_Core (for JALR target)

    // ---- Outputs ----
    output reg  [31:0] PC,           // Current PC → instruction memory
    output wire [31:0] PC_Plus4      // PC + 4 → MEM_WB_Stage (for JAL/JALR return address)
);

    // =========================================================================
    // Internal Wires
    // =========================================================================
    wire [31:0] next_pc;             // Next PC value (from mux)
    wire [31:0] branch_target;       // PC + Imm (for branches and JAL)
    wire [31:0] pc_plus_4;           // PC + 4
    wire [31:0] jalr_target;         // ALUResult & ~1 (for JALR)

    // =========================================================================
    // PC + 4 Adder (Combinational)
    // =========================================================================
    assign pc_plus_4 = PC + 32'd4;

    // =========================================================================
    // Branch Target Adder (Combinational): PC + Imm
    // =========================================================================
    // Imm comes from Decoder_Control.ImmGen, sign-extended per RISC-V spec.
    // Handles forward (+Imm) and backward (-Imm) branches correctly via 2's complement.
    assign branch_target = PC + Imm;

    // =========================================================================
    // JALR Target: (rs1 + imm) & ~1
    // =========================================================================
    // ALUResult already contains rs1 + imm (computed by Reg_ALU_Core).
    // Clear LSB per RISC-V unprivileged spec §2.5.1:
    //   "setting the least-significant bit of the result to zero"
    assign jalr_target = ALUResult & 32'hFFFFFFFE;

    // =========================================================================
    // Next PC Multiplexer (3-input, priority-encoded)
    // =========================================================================
    // Priority (highest first):
    //   1. JALR   → use ALUResult & ~1
    //   2. PCSrc  → use PC + Imm (branches / JAL)
    //   3. default → use PC + 4
    assign next_pc = JALR  ? jalr_target   :
                     PCSrc ? branch_target :
                             pc_plus_4;

    // =========================================================================
    // PC Register (Sequential)
    // =========================================================================
    // Synchronous active-high reset: Rst=1 loads 0 into PC.
    // On every positive clock edge when Rst=0, PC updates to next_pc.
    always @(posedge Clk) begin
        if (Rst) begin
            PC <= 32'd0;             // Reset to address 0
        end else begin
            PC <= next_pc;
        end
    end

    // =========================================================================
    // Output Assignments
    // =========================================================================
    assign PC_Plus4 = pc_plus_4;

endmodule
