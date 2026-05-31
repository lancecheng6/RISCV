// =============================================================================
// Decoder_Control — 解碼與控制大模組
//
// 內含元件：
//   - Main Control：解碼 opcode 產生控制訊號 + ALUOp
//   - ALU Control：解碼 ALUOp + funct3 + funct7[30] → 4-bit alu_ctrl
//   - ImmGen：依據指令格式產出 32-bit sign-extended immediate
//
// alu_ctrl 編碼：
//   0000 = ADD       0101 = XOR
//   0001 = SUB       0110 = SRL
//   0010 = SLL       0111 = SRA
//   0011 = SLT       1000 = OR
//   0100 = SLTU      1001 = AND
//                    1111 = PASS_B (LUI pass-through)
// =============================================================================
`timescale 1ns/1ps

module Decoder_Control (
    // ---- Input ----
    input  wire [31:0] Instruction,   // 32-bit instruction from ROM

    // ---- Register File Control ----
    output wire        RegWrite,      // Register file write enable

    // ---- ALU Control ----
    output wire        ALUSrc,        // ALU operand B: 0 = rs2, 1 = Imm
    output wire        ALUSrcA,       // ALU operand A: 0 = rs1, 1 = PC (for AUIPC)
    output wire [ 3:0] alu_ctrl,      // ALU operation select

    // ---- Memory Control ----
    output wire [ 1:0] MemtoReg,      // Write-back: 00=ALU, 01=dmem, 10=PC+4
    output wire        MemWrite,      // Data memory write enable

    // ---- Branch / Jump Control ----
    output wire        Branch,        // Branch instruction indicator
    output wire        Jump,          // Jump indicator (JAL or JALR)
    output wire        JALR,          // JALR specific (jump target via ALUResult)

    // ---- Immediate ----
    output wire [31:0] Imm            // Sign-extended immediate value
);

    // =========================================================================
    // Instruction Field Extraction
    // =========================================================================
    wire [6:0] opcode = Instruction[6:0];
    wire [2:0] funct3 = Instruction[14:12];
    wire [6:0] funct7 = Instruction[31:25];

    // =========================================================================
    // Internal Registers (driven by combinational always blocks)
    // =========================================================================
    reg        regwrite_r;
    reg        alusrc_r;
    reg        alusrc_a_r;
    reg [ 1:0] memtoreg_r;
    reg        memwrite_r;
    reg        branch_r;
    reg        jump_r;
    reg        jalr_r;
    reg [ 1:0] aluop_r;
    reg [31:0] imm_r;
    reg [ 3:0] alu_ctrl_r;

    // =========================================================================
    // Output Assignments (wire ← reg)
    // =========================================================================
    assign RegWrite = regwrite_r;
    assign ALUSrc   = alusrc_r;
    assign ALUSrcA  = alusrc_a_r;
    assign MemtoReg = memtoreg_r;
    assign MemWrite = memwrite_r;
    assign Branch   = branch_r;
    assign Jump     = jump_r;
    assign JALR     = jalr_r;
    assign alu_ctrl = alu_ctrl_r;
    assign Imm      = imm_r;

    // =========================================================================
    // Main Control — 控制訊號真值表 (組合邏輯)
    // =========================================================================
    // 根據 opcode 產生所有控制訊號。未列出的 opcode 全數歸零（防 Latch）。
    always @(*) begin
        // ── 預設值：全部控制訊號歸零 ──
        regwrite_r  = 1'b0;
        alusrc_r    = 1'b0;
        alusrc_a_r  = 1'b0;
        memtoreg_r  = 2'b00;
        memwrite_r  = 1'b0;
        branch_r    = 1'b0;
        jump_r      = 1'b0;
        jalr_r      = 1'b0;
        aluop_r     = 2'b00;

        case (opcode)
            // ── R-type: ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND ──
            7'b0110011: begin
                regwrite_r = 1'b1;
                alusrc_r   = 1'b0;   // ALU B = rs2
                alusrc_a_r = 1'b0;   // ALU A = rs1
                memtoreg_r = 2'b00;  // write-back = ALU result
                memwrite_r = 1'b0;
                branch_r   = 1'b0;
                jump_r     = 1'b0;
                jalr_r     = 1'b0;
                aluop_r    = 2'b10;  // R-type: decode funct3 + funct7
            end

            // ── I-type (OP-IMM): ADDI, SLTI, SLTIU, ANDI, ORI, XORI, SLLI, SRLI, SRAI ──
            7'b0010011: begin
                regwrite_r = 1'b1;
                alusrc_r   = 1'b1;   // ALU B = Imm
                alusrc_a_r = 1'b0;   // ALU A = rs1
                memtoreg_r = 2'b00;  // write-back = ALU result
                memwrite_r = 1'b0;
                branch_r   = 1'b0;
                jump_r     = 1'b0;
                jalr_r     = 1'b0;
                aluop_r    = 2'b11;  // I-type: decode funct3
            end

            // ── Load: LB, LH, LW, LBU, LHU ──
            7'b0000011: begin
                regwrite_r = 1'b1;
                alusrc_r   = 1'b1;   // ALU B = Imm (address offset)
                alusrc_a_r = 1'b0;   // ALU A = rs1 (base address)
                memtoreg_r = 2'b01;  // write-back = dmem_rdata
                memwrite_r = 1'b0;
                branch_r   = 1'b0;
                jump_r     = 1'b0;
                jalr_r     = 1'b0;
                aluop_r    = 2'b00;  // ADD (address calculation)
            end

            // ── Store: SB, SH, SW ──
            7'b0100011: begin
                regwrite_r = 1'b0;
                alusrc_r   = 1'b1;   // ALU B = Imm (address offset)
                alusrc_a_r = 1'b0;   // ALU A = rs1 (base address)
                memtoreg_r = 2'b00;
                memwrite_r = 1'b1;   // write to data memory
                branch_r   = 1'b0;
                jump_r     = 1'b0;
                jalr_r     = 1'b0;
                aluop_r    = 2'b00;  // ADD (address calculation)
            end

            // ── Branch: BEQ, BNE, BLT, BGE, BLTU, BGEU ──
            7'b1100011: begin
                regwrite_r = 1'b0;
                alusrc_r   = 1'b0;   // ALU B = rs2
                alusrc_a_r = 1'b0;   // ALU A = rs1
                memtoreg_r = 2'b00;
                memwrite_r = 1'b0;
                branch_r   = 1'b1;   // branch indicator
                jump_r     = 1'b0;
                jalr_r     = 1'b0;
                aluop_r    = 2'b01;  // SUB (rs1 - rs2 → flags)
            end

            // ── JAL: Jump and Link ──
            7'b1101111: begin
                regwrite_r = 1'b1;
                alusrc_r   = 1'b0;
                alusrc_a_r = 1'b0;
                memtoreg_r = 2'b10;  // write-back = PC+4
                memwrite_r = 1'b0;
                branch_r   = 1'b0;
                jump_r     = 1'b1;   // jump indicator
                jalr_r     = 1'b0;
                aluop_r    = 2'b00;  // don't-care
            end

            // ── JALR: Jump and Link Register ──
            7'b1100111: begin
                regwrite_r = 1'b1;
                alusrc_r   = 1'b1;   // ALU B = Imm (target offset)
                alusrc_a_r = 1'b0;   // ALU A = rs1 (base address)
                memtoreg_r = 2'b10;  // write-back = PC+4
                memwrite_r = 1'b0;
                branch_r   = 1'b0;
                jump_r     = 1'b1;   // jump indicator
                jalr_r     = 1'b1;   // JALR specific (→ IF_Stage priority mux)
                aluop_r    = 2'b00;  // ADD (rs1 + Imm → jump target)
            end

            // ── LUI: Load Upper Immediate ──
            7'b0110111: begin
                regwrite_r = 1'b1;
                alusrc_r   = 1'b1;   // ALU B = Imm (U-immediate << 12)
                alusrc_a_r = 1'b0;
                memtoreg_r = 2'b00;  // write-back = ALU result (pass-through)
                memwrite_r = 1'b0;
                branch_r   = 1'b0;
                jump_r     = 1'b0;
                jalr_r     = 1'b0;
                aluop_r    = 2'b11;  // uses alu_ctrl = PASS_B for bypass
            end

            // ── AUIPC: Add Upper Immediate to PC ──
            7'b0010111: begin
                regwrite_r = 1'b1;
                alusrc_r   = 1'b1;   // ALU B = Imm (U-immediate << 12)
                alusrc_a_r = 1'b1;   // ALU A = PC (not rs1!)
                memtoreg_r = 2'b00;  // write-back = ALU result (PC + Imm)
                memwrite_r = 1'b0;
                branch_r   = 1'b0;
                jump_r     = 1'b0;
                jalr_r     = 1'b0;
                aluop_r    = 2'b11;  // alu_ctrl = ADD (PC + U-imm)
            end

            // ── FENCE (no architecturally visible effect) ──
            7'b0001111: begin
                // All control signals remain at default (0)
                // PC still advances via IF_Stage
            end

            // ── SYSTEM: ECALL, EBREAK ──
            7'b1110011: begin
                // All control signals remain at default (0)
                // Minimal implementation: treated as NOP
            end

            // ── Default: reserved / unrecognized opcode ──
            default: begin
                // All control signals already zeroed above
            end
        endcase
    end

    // =========================================================================
    // ImmGen — 立即數生成器 (組合邏輯)
    // =========================================================================
    // 依據 opcode 選擇對應的立即數格式進行 sign-extension 與位元重排。
    // R-type、FENCE、SYSTEM 等無立即數的指令預設輸出 32'b0。
    always @(*) begin
        imm_r = 32'b0;

        case (opcode)
            // ── I-type: OP-IMM, Load, JALR ──
            // imm[31:0] = { {20{inst[31]}}, inst[31:20] }
            7'b0010011,
            7'b0000011,
            7'b1100111: begin
                imm_r = { {20{Instruction[31]}}, Instruction[31:20] };
            end

            // ── S-type: Store ──
            // imm[31:0] = { {20{inst[31]}}, inst[31:25], inst[11:7] }
            7'b0100011: begin
                imm_r = { {20{Instruction[31]}}, Instruction[31:25], Instruction[11:7] };
            end

            // ── B-type: Branch ──
            // inst layout: imm[12] | imm[10:5] | rs2 | rs1 | funct3 | imm[4:1] | imm[11] | opcode
            // B-imm = sign_extend({imm[12], imm[10:5], imm[4:1], imm[11], 1'b0})
            7'b1100011: begin
                imm_r = { {19{Instruction[31]}},
                          Instruction[31],           // imm[12]
                          Instruction[30:25],        // imm[10:5]
                          Instruction[11:8],         // imm[4:1]
                          Instruction[7],            // imm[11]
                          1'b0 };
            end

            // ── U-type: LUI, AUIPC ──
            // imm[31:0] = { inst[31:12], 12'b0 }
            7'b0110111,
            7'b0010111: begin
                imm_r = { Instruction[31:12], 12'b0 };
            end

            // ── J-type: JAL ──
            // imm = inst[31] | inst[19:12] | inst[20] | inst[30:21], LSB=0
            7'b1101111: begin
                imm_r = { {11{Instruction[31]}},
                          Instruction[31],
                          Instruction[19:12],
                          Instruction[20],
                          Instruction[30:21],
                          1'b0 };
            end

            // ── R-type, FENCE, SYSTEM (ECALL/EBREAK) ──
            // imm_r stays 32'b0 (set in default block above)
            default: begin
                // imm_r already 32'b0
            end
        endcase
    end

    // =========================================================================
    // ALU Control — ALU 操作碼解碼 (組合邏輯)
    // =========================================================================
    // 根據 ALUOp 與 funct3/funct7[30] 產生 4-bit alu_ctrl。
    // LUI 特殊處理：funct3 欄位在 U-type 屬於立即數，不能當作運算選擇。
    always @(*) begin
        alu_ctrl_r = 4'b0000;  // default: ADD

        case (aluop_r)
            // ── ALUOp = 00: ADD (Load/Store address, JALR target) ──
            2'b00: begin
                alu_ctrl_r = 4'b0000;  // ADD
            end

            // ── ALUOp = 01: SUB / compare (Branch) ──
            2'b01: begin
                alu_ctrl_r = 4'b0001;  // SUB
            end

            // ── ALUOp = 10: R-type — decode funct3 + funct7[30] ──
            2'b10: begin
                case ({funct3, Instruction[30]})
                    {3'b000, 1'b0}: alu_ctrl_r = 4'b0000;  // ADD
                    {3'b000, 1'b1}: alu_ctrl_r = 4'b0001;  // SUB
                    {3'b001, 1'b0}: alu_ctrl_r = 4'b0010;  // SLL
                    {3'b010, 1'b0}: alu_ctrl_r = 4'b0011;  // SLT
                    {3'b011, 1'b0}: alu_ctrl_r = 4'b0100;  // SLTU
                    {3'b100, 1'b0}: alu_ctrl_r = 4'b0101;  // XOR
                    {3'b101, 1'b0}: alu_ctrl_r = 4'b0110;  // SRL
                    {3'b101, 1'b1}: alu_ctrl_r = 4'b0111;  // SRA
                    {3'b110, 1'b0}: alu_ctrl_r = 4'b1000;  // OR
                    {3'b111, 1'b0}: alu_ctrl_r = 4'b1001;  // AND
                    default:        alu_ctrl_r = 4'b0000;
                endcase
            end

            // ── ALUOp = 11: I-type (OP-IMM) or LUI / AUIPC ──
            2'b11: begin
                // LUI 的 funct3 欄位是立即數的一部分，不能使用
                if (opcode == 7'b0110111) begin
                    alu_ctrl_r = 4'b1111;  // PASS_B: output Imm directly
                end else if (opcode == 7'b0010111) begin
                    alu_ctrl_r = 4'b0000;  // AUIPC: PC + Imm
                end else begin
                    // OP-IMM: decode funct3 (funct7[30] for shift variants)
                    case (funct3)
                        3'b000: alu_ctrl_r = 4'b0000;  // ADDI  (ADD)
                        3'b010: alu_ctrl_r = 4'b0011;  // SLTI  (SLT)
                        3'b011: alu_ctrl_r = 4'b0100;  // SLTIU (SLTU)
                        3'b100: alu_ctrl_r = 4'b0101;  // XORI  (XOR)
                        3'b110: alu_ctrl_r = 4'b1000;  // ORI   (OR)
                        3'b111: alu_ctrl_r = 4'b1001;  // ANDI  (AND)
                        3'b001: alu_ctrl_r = 4'b0010;  // SLLI  (SLL)
                        3'b101: begin
                            if (Instruction[30])
                                alu_ctrl_r = 4'b0111;  // SRAI (SRA)
                            else
                                alu_ctrl_r = 4'b0110;  // SRLI (SRL)
                        end
                        default: alu_ctrl_r = 4'b0000;
                    endcase
                end
            end

            default: begin
                alu_ctrl_r = 4'b0000;
            end
        endcase
    end

endmodule
