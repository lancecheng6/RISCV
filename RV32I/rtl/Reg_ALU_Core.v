// =============================================================================
// Reg_ALU_Core — 運算核心大模組
//
// 內含元件：
//   - Register File (32 × 32-bit, async read, sync write, x0 hardwired 0)
//   - ALU Operand A Mux (rs1 vs PC, 由 ALUSrcA 控制)
//   - ALU Operand B Mux (rs2 vs Imm, 由 ALUSrc 控制)
//   - ALU (11 種運算，由 alu_ctrl[3:0] 控制)
//
// alu_ctrl 編碼：
//   0000 = ADD      0101 = XOR
//   0001 = SUB      0110 = SRL (邏輯右移)
//   0010 = SLL      0111 = SRA (算術右移)
//   0011 = SLT      1000 = OR
//   0100 = SLTU     1001 = AND
//                    1111 = PASS_B (LUI, 直接輸出 Imm)
// =============================================================================
`timescale 1ns/1ps

module Reg_ALU_Core (
    // ---- Global ----
    input  wire        Clk,              // Clock (positive edge)
    input  wire        Rst,              // Synchronous reset, active-high

    // ---- Control Signals ----
    input  wire        RegWrite,         // Register file write enable
    input  wire        ALUSrc,           // ALU operand B: 0 = rs2, 1 = Imm
    input  wire        ALUSrcA,          // ALU operand A: 0 = rs1, 1 = PC (AUIPC)
    input  wire [ 3:0] alu_ctrl,         // ALU operation select

    // ---- Register File Addresses ----
    input  wire [ 4:0] rs1_addr,         // Source register 1 address
    input  wire [ 4:0] rs2_addr,         // Source register 2 address
    input  wire [ 4:0] rd_addr,          // Destination register address

    // ---- Data Inputs ----
    input  wire [31:0] Imm,              // Immediate value (from Decoder_Control)
    input  wire [31:0] PC,               // Current PC (for AUIPC)
    input  wire [31:0] WB_Data,          // Write-back data (from MEM_WB_Stage)

    // ---- Outputs ----
    output wire [31:0] ALUResult,        // ALU computation result
    output wire [31:0] MemWriteData,     // rs2 value for Store instructions → RAM
    output wire        Zero,             // ALU zero flag (result == 0)
    output wire        Less,             // Signed less-than (for BLT/BGE)
    output wire        LessU             // Unsigned less-than (for BLTU/BGEU)
);

    // =========================================================================
    // Register File — 32 × 32-bit
    // =========================================================================
    reg [31:0] rf [0:31];               // Registers x0 through x31

    // ── Asynchronous Read (Combinational) ──
    // x0 is always 0; reading any other register returns its stored value.
    wire [31:0] read_data1 = (rs1_addr == 5'b0) ? 32'b0 : rf[rs1_addr];
    wire [31:0] read_data2 = (rs2_addr == 5'b0) ? 32'b0 : rf[rs2_addr];

    // ── Synchronous Write (Clock Edge) ──
    // Write happens when RegWrite=1, Rst=0, and rd is not x0.
    // Writing to x0 is silently ignored (x0 is always 0).
    always @(posedge Clk) begin
        if (Rst) begin
            // Register file content is NOT reset — PC is reset in IF_Stage.
            // x0 is always enforced as 0 by the read logic above regardless
            // of what is stored in rf[0].
        end else if (RegWrite && (rd_addr != 5'b0)) begin
            rf[rd_addr] <= WB_Data;
        end
    end

    // =========================================================================
    // ALU Operand Muxes (Combinational)
    // =========================================================================
    // Operand A: ALUSrcA = 0 → rs1, ALUSrcA = 1 → PC (AUIPC)
    wire [31:0] alu_op_a = ALUSrcA ? PC : read_data1;

    // Operand B: ALUSrc = 0 → rs2, ALUSrc = 1 → Imm
    wire [31:0] alu_op_b = ALUSrc  ? Imm : read_data2;

    // =========================================================================
    // ALU — 算術邏輯單元 (Combinational)
    // =========================================================================
    reg [31:0] alu_result_r;
    reg        zero_r;
    reg        less_r;
    reg        less_u_r;

    always @(*) begin
        // ── Always compute comparison flags from ALU inputs ──
        less_r   = ($signed(alu_op_a) < $signed(alu_op_b));  // signed comparison
        less_u_r = (alu_op_a < alu_op_b);                     // unsigned comparison

        // ── ALU result based on alu_ctrl ──
        case (alu_ctrl)
            4'b0000: alu_result_r = alu_op_a + alu_op_b;                              // ADD
            4'b0001: alu_result_r = alu_op_a - alu_op_b;                              // SUB
            4'b0010: alu_result_r = alu_op_a << alu_op_b[4:0];                         // SLL
            4'b0011: alu_result_r = {31'b0, less_r};                                   // SLT
            4'b0100: alu_result_r = {31'b0, less_u_r};                                 // SLTU
            4'b0101: alu_result_r = alu_op_a ^ alu_op_b;                               // XOR
            4'b0110: alu_result_r = alu_op_a >> alu_op_b[4:0];                         // SRL (logical)
            4'b0111: alu_result_r = $signed(alu_op_a) >>> alu_op_b[4:0];               // SRA (arithmetic)
            4'b1000: alu_result_r = alu_op_a | alu_op_b;                               // OR
            4'b1001: alu_result_r = alu_op_a & alu_op_b;                               // AND
            4'b1111: alu_result_r = alu_op_b;                                           // PASS_B (LUI)
            default: alu_result_r = alu_op_a + alu_op_b;                                // safe default
        endcase

        // ── Zero flag always derived from ALU result ──
        zero_r = (alu_result_r == 32'b0);
    end

    // =========================================================================
    // Output Assignments
    // =========================================================================
    assign ALUResult    = alu_result_r;
    assign MemWriteData = read_data2;
    assign Zero         = zero_r;
    assign Less         = less_r;
    assign LessU        = less_u_r;

endmodule
