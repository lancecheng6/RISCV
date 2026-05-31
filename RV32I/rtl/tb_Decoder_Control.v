`timescale 1ns / 1ps

// =============================================================================
// TB_Decoder_Control — Decoder_Control 模擬驗證
//
// 測試項目：
//   組 A — 控制訊號：對 11 種 opcode 驗證 RegWrite / ALUSrc / ALUSrcA /
//                    MemtoReg / MemWrite / Branch / Jump / JALR / ALUOp
//   組 B — ImmGen：5 種立即數格式（I/S/B/U/J）及 R-type 預設 0
//   組 C — ALU Control：所有 R-type (10)、I-type (9)、特殊 PASS_B (LUI)
// =============================================================================

module tb_Decoder_Control;

    // =========================================================================
    // DUT Signals
    // =========================================================================
    reg  [31:0] Instruction;
    wire        RegWrite;
    wire        ALUSrc;
    wire        ALUSrcA;
    wire [ 3:0] alu_ctrl;
    wire [ 1:0] MemtoReg;
    wire        MemWrite;
    wire        Branch;
    wire        Jump;
    wire        JALR;
    wire [31:0] Imm;

    // =========================================================================
    // DUT Instantiation
    // =========================================================================
    Decoder_Control dut (
        .Instruction (Instruction),
        .RegWrite    (RegWrite),
        .ALUSrc      (ALUSrc),
        .ALUSrcA     (ALUSrcA),
        .alu_ctrl    (alu_ctrl),
        .MemtoReg    (MemtoReg),
        .MemWrite    (MemWrite),
        .Branch      (Branch),
        .Jump        (Jump),
        .JALR        (JALR),
        .Imm         (Imm)
    );

    // =========================================================================
    // Log and VCD Setup
    // =========================================================================
    integer log_file;
    initial begin
        $dumpfile("tb_Decoder_Control.vcd");
        $dumpvars(0, tb_Decoder_Control);
        log_file = $fopen("tb_Decoder_Control.log", "w");
    end

    // =========================================================================
    // Log Helper Tasks
    // =========================================================================
    integer pass_count, fail_count;
    reg [512:0] msg_summary;
    reg [512:0] msg_line;

    task log_display;
        input [512:0] msg;
        begin
            $display("%s", msg);
            $fdisplay(log_file, "%s", msg);
        end
    endtask

    // ── Compare 1-bit signals ──
    task check_bit;
        input [256:0] label;
        input         actual;
        input         expected;
        begin
            if (actual === expected) begin
                $swrite(msg_line, "  %0s => %b (expected %b) PASS @time=%0t",
                        label, actual, expected, $time);
                pass_count = pass_count + 1;
            end else begin
                $swrite(msg_line, "  %0s => %b (expected %b) FAIL @time=%0t",
                        label, actual, expected, $time);
                fail_count = fail_count + 1;
            end
            $display("%s", msg_line);
            $fdisplay(log_file, "%s", msg_line);
        end
    endtask

    // ── Compare 2-bit signals ──
    task check_2bit;
        input [256:0] label;
        input [ 1:0]  actual;
        input [ 1:0]  expected;
        begin
            if (actual === expected) begin
                $swrite(msg_line, "  %0s => %b (expected %b) PASS @time=%0t",
                        label, actual, expected, $time);
                pass_count = pass_count + 1;
            end else begin
                $swrite(msg_line, "  %0s => %b (expected %b) FAIL @time=%0t",
                        label, actual, expected, $time);
                fail_count = fail_count + 1;
            end
            $display("%s", msg_line);
            $fdisplay(log_file, "%s", msg_line);
        end
    endtask

    // ── Compare 4-bit signals (alu_ctrl) ──
    task check_4bit;
        input [256:0] label;
        input [ 3:0]  actual;
        input [ 3:0]  expected;
        begin
            if (actual === expected) begin
                $swrite(msg_line, "  %0s => %b (expected %b) PASS @time=%0t",
                        label, actual, expected, $time);
                pass_count = pass_count + 1;
            end else begin
                $swrite(msg_line, "  %0s => %b (expected %b) FAIL @time=%0t",
                        label, actual, expected, $time);
                fail_count = fail_count + 1;
            end
            $display("%s", msg_line);
            $fdisplay(log_file, "%s", msg_line);
        end
    endtask

    // ── Compare 32-bit signals (Imm) ──
    task check_imm;
        input [256:0] label;
        input [31:0]  actual;
        input [31:0]  expected;
        begin
            if (actual === expected) begin
                $swrite(msg_line, "  %0s => %h (expected %h) PASS @time=%0t",
                        label, actual, expected, $time);
                pass_count = pass_count + 1;
            end else begin
                $swrite(msg_line, "  %0s => %h (expected %h) FAIL @time=%0t",
                        label, actual, expected, $time);
                fail_count = fail_count + 1;
            end
            $display("%s", msg_line);
            $fdisplay(log_file, "%s", msg_line);
        end
    endtask

    // ── Apply instruction and wait for combinational settling ──
    task apply;
        input [31:0] instr;
        begin
            Instruction = instr;
            #1;  // small delta for combinational propagation
        end
    endtask

    // =========================================================================
    // Test Stimulus
    // =========================================================================
    initial begin
        pass_count = 0; fail_count = 0;
        Instruction = 32'd0;
        #2;

        log_display("==========================================");
        log_display("Decoder_Control Testbench");
        log_display("==========================================");

        // ═════════════════════════════════════════════════════════════════════
        // SECTION A: Main Control — 11 opcode groups
        // ═════════════════════════════════════════════════════════════════════
        log_display("");
        log_display("========== SECTION A: Control Signals ==========");

        // ── A1: R-type (ADD x0,x0,x0 = 0x00000033) ──
        log_display("--- A1: R-type (opcode=0110011) ---");
        apply(32'h00000033);  // ADD x0,x0,x0
        check_bit("RegWrite", RegWrite, 1'b1);
        check_bit("ALUSrc",   ALUSrc,   1'b0);
        check_bit("ALUSrcA",  ALUSrcA,  1'b0);
        check_2bit("MemtoReg", MemtoReg, 2'b00);
        check_bit("MemWrite", MemWrite, 1'b0);
        check_bit("Branch",   Branch,   1'b0);
        check_bit("Jump",     Jump,     1'b0);
        check_bit("JALR",     JALR,     1'b0);

        // ── A2: I-type (ADDI x0,x0,0 = 0x00000013) ──
        log_display("--- A2: I-type OP-IMM (opcode=0010011) ---");
        apply(32'h00000013);  // ADDI x0,x0,0
        check_bit("RegWrite", RegWrite, 1'b1);
        check_bit("ALUSrc",   ALUSrc,   1'b1);
        check_bit("ALUSrcA",  ALUSrcA,  1'b0);
        check_2bit("MemtoReg", MemtoReg, 2'b00);
        check_bit("MemWrite", MemWrite, 1'b0);
        check_bit("Branch",   Branch,   1'b0);
        check_bit("Jump",     Jump,     1'b0);
        check_bit("JALR",     JALR,     1'b0);

        // ── A3: Load (LW x0,0(x0) = 0x00002003) ──
        log_display("--- A3: Load (opcode=0000011) ---");
        apply(32'h00002003);  // LW x0, 0(x0)
        check_bit("RegWrite", RegWrite, 1'b1);
        check_bit("ALUSrc",   ALUSrc,   1'b1);
        check_bit("ALUSrcA",  ALUSrcA,  1'b0);
        check_2bit("MemtoReg", MemtoReg, 2'b01);  // dmem_rdata
        check_bit("MemWrite", MemWrite, 1'b0);
        check_bit("Branch",   Branch,   1'b0);
        check_bit("Jump",     Jump,     1'b0);
        check_bit("JALR",     JALR,     1'b0);

        // ── A4: Store (SW x0,0(x0) = 0x00002023) ──
        log_display("--- A4: Store (opcode=0100011) ---");
        apply(32'h00002023);  // SW x0, 0(x0)
        check_bit("RegWrite", RegWrite, 1'b0);
        check_bit("ALUSrc",   ALUSrc,   1'b1);
        check_bit("ALUSrcA",  ALUSrcA,  1'b0);
        check_bit("MemWrite", MemWrite, 1'b1);
        check_bit("Branch",   Branch,   1'b0);
        check_bit("Jump",     Jump,     1'b0);
        check_bit("JALR",     JALR,     1'b0);

        // ── A5: Branch (BEQ x0,x0,0 = 0x00000063) ──
        log_display("--- A5: Branch (opcode=1100011) ---");
        apply(32'h00000063);  // BEQ x0,x0,0
        check_bit("RegWrite", RegWrite, 1'b0);
        check_bit("ALUSrc",   ALUSrc,   1'b0);
        check_bit("ALUSrcA",  ALUSrcA,  1'b0);
        check_bit("MemWrite", MemWrite, 1'b0);
        check_bit("Branch",   Branch,   1'b1);
        check_bit("Jump",     Jump,     1'b0);
        check_bit("JALR",     JALR,     1'b0);

        // ── A6: JAL (JAL x0,0 = 0x000000EF) ──
        log_display("--- A6: JAL (opcode=1101111) ---");
        apply(32'h000000EF);  // JAL x0,0
        check_bit("RegWrite", RegWrite, 1'b1);
        check_2bit("MemtoReg", MemtoReg, 2'b10);  // PC+4
        check_bit("MemWrite", MemWrite, 1'b0);
        check_bit("Branch",   Branch,   1'b0);
        check_bit("Jump",     Jump,     1'b1);
        check_bit("JALR",     JALR,     1'b0);

        // ── A7: JALR (JALR x0,x0,0 = 0x00000067) ──
        log_display("--- A7: JALR (opcode=1100111) ---");
        apply(32'h00000067);  // JALR x0,x0,0
        check_bit("RegWrite", RegWrite, 1'b1);
        check_bit("ALUSrc",   ALUSrc,   1'b1);
        check_2bit("MemtoReg", MemtoReg, 2'b10);  // PC+4
        check_bit("MemWrite", MemWrite, 1'b0);
        check_bit("Branch",   Branch,   1'b0);
        check_bit("Jump",     Jump,     1'b1);
        check_bit("JALR",     JALR,     1'b1);

        // ── A8: LUI (LUI x0,0 = 0x00000037) ──
        log_display("--- A8: LUI (opcode=0110111) ---");
        apply(32'h00000037);  // LUI x0,0
        check_bit("RegWrite", RegWrite, 1'b1);
        check_bit("ALUSrc",   ALUSrc,   1'b1);
        check_bit("ALUSrcA",  ALUSrcA,  1'b0);
        check_2bit("MemtoReg", MemtoReg, 2'b00);
        check_bit("MemWrite", MemWrite, 1'b0);
        check_bit("Branch",   Branch,   1'b0);
        check_bit("Jump",     Jump,     1'b0);
        check_bit("JALR",     JALR,     1'b0);

        // ── A9: AUIPC (AUIPC x0,0 = 0x00000017) ──
        log_display("--- A9: AUIPC (opcode=0010111) ---");
        apply(32'h00000017);  // AUIPC x0,0
        check_bit("RegWrite", RegWrite, 1'b1);
        check_bit("ALUSrc",   ALUSrc,   1'b1);
        check_bit("ALUSrcA",  ALUSrcA,  1'b1);  // ← PC select!
        check_2bit("MemtoReg", MemtoReg, 2'b00);
        check_bit("MemWrite", MemWrite, 1'b0);
        check_bit("Branch",   Branch,   1'b0);
        check_bit("Jump",     Jump,     1'b0);
        check_bit("JALR",     JALR,     1'b0);

        // ── A10: FENCE (FENCE = 0x0000000F) ──
        log_display("--- A10: FENCE (opcode=0001111) ---");
        apply(32'h0000000F);  // FENCE
        check_bit("RegWrite", RegWrite, 1'b0);
        check_bit("ALUSrc",   ALUSrc,   1'b0);
        check_bit("ALUSrcA",  ALUSrcA,  1'b0);
        check_bit("MemWrite", MemWrite, 1'b0);
        check_bit("Branch",   Branch,   1'b0);
        check_bit("Jump",     Jump,     1'b0);
        check_bit("JALR",     JALR,     1'b0);

        // ── A11: SYSTEM (ECALL = 0x00000073) ──
        log_display("--- A11: SYSTEM (ECALL, opcode=1110011) ---");
        apply(32'h00000073);  // ECALL
        check_bit("RegWrite", RegWrite, 1'b0);
        check_bit("ALUSrc",   ALUSrc,   1'b0);
        check_bit("ALUSrcA",  ALUSrcA,  1'b0);
        check_bit("MemWrite", MemWrite, 1'b0);
        check_bit("Branch",   Branch,   1'b0);
        check_bit("Jump",     Jump,     1'b0);
        check_bit("JALR",     JALR,     1'b0);

        // ═════════════════════════════════════════════════════════════════════
        // SECTION B: ImmGen — 5 immediate formats
        // ═════════════════════════════════════════════════════════════════════
        log_display("");
        log_display("========== SECTION B: Immediate Generation ==========");

        // ── B1: I-type positive imm (OP-IMM) ──
        // inst[31:20] = 0x555, sign-bit=0 → Imm = 0x00000555
        log_display("--- B1: I-type (ADDI, imm=0x555) ---");
        apply({12'b0101_0101_0101, 5'b0, 3'b000, 5'b0, 7'b0010011});  // 0x55500013
        check_imm("Imm (I-type +)", Imm, 32'h00000555);

        // ── B2: I-type negative imm (sign-extended) ──
        // inst[31:20] = 0xAAA, sign-bit=1 → Imm = 0xFFFFFAAA
        log_display("--- B2: I-type (ADDI, imm=0xAAA, negative) ---");
        apply({12'b1010_1010_1010, 5'b0, 3'b000, 5'b0, 7'b0010011});  // 0xAAA00013
        check_imm("Imm (I-type -)", Imm, 32'hFFFFFAAA);

        // ── B3: S-type ──
        // inst[31:25]=7'b000_0101, inst[11:7]=5'b01010 → imm=0x0000005A... 
        // Actually: imm[11:5] = 0000101, imm[4:0] = 01010 → {0000101, 01010} = 12'b00000101010
        // sign bit = 0 → 0x0000002A... let me recalculate.
        // imm[11:5] = inst[31:25] = 7'b0000101 → imm bits 11:5 = 0000101
        // imm[4:0] = inst[11:7] = 5'b01010 → imm bits 4:0 = 01010
        // Full imm = 12'b000010101010 = 0x0AA? 0000_1010_1010 = 0x0AA
        log_display("--- B3: S-type (SW, imm=0x0AA) ---");
        apply({7'b0000101, 5'b0, 5'b0, 3'b010, 5'b01010, 7'b0100011});
        check_imm("Imm (S-type)", Imm, 32'h000000AA);

        // ── B4: B-type with offset ──
        // inst[31]=0, inst[7]=0, inst[30:25]=000001, inst[11:8]=0101
        // imm = {0, 000001, 0101, 0} = 12'b0_000001_0101_0 = 0x002A... 
        // Hmm let me compute: {imm[12]=0, imm[10:5]=000001, imm[4:1]=0101, imm[11]=0, LSB=0}
        // = {1'b0, 6'b000001, 4'b0101, 1'b0, 1'b0}
        // = 0000_0001_0101_0 = 12'd42 = 0x02A... but the imm is 12-bit, and LSB is always 0
        // Actually B-imm is {imm[12], imm[10:5], imm[4:1], imm[11], 1'b0}
        // = {0, 000001, 0101, 0, 0}
        // = 0_000001_0101_0_0 = 0b0000_0101_0100 = 0x054
        log_display("--- B4: B-type (BEQ) ---");
        // Need to construct BEQ x0,x0, offset
        // B-type: {imm[12], imm[10:5], rs2, rs1, funct3, imm[4:1], imm[11], opcode}
        apply({1'b0, 6'b000001, 5'b0, 5'b0, 3'b000, 4'b0101, 1'b0, 7'b1100011});
        check_imm("Imm (B-type)", Imm, 32'h00000054);

        // ── B5: U-type (LUI) ──
        // inst[31:12] = 0x87654 → Imm = 0x87654000
        log_display("--- B5: U-type (LUI, imm=0x87654000) ---");
        apply({20'b1000_0111_0110_0101_0100, 5'b0, 7'b0110111});  // LUI x0, 0x87654
        check_imm("Imm (U-type)", Imm, 32'h87654000);

        // ── B6: J-type (JAL) ──
        // offset 0 → imm = 0
        log_display("--- B6: J-type (JAL, offset=0) ---");
        apply(32'h000000EF);
        check_imm("Imm (J-type 0)", Imm, 32'h00000000);

        // ── B7: J-type with offset ──
        // inst[31]=0, inst[30:21]=0000010001, inst[20]=1, inst[19:12]=00101010
        // J-imm = {0, 0000010001, 1, 00101010, 0} 
        // = {11'b0, 0, 00101010, 1, 0000010001, 0} with sign extension
        // Let me compute: imm[20]=0, imm[10:1]=0000010001, imm[11]=1, imm[19:12]=00101010
        // Full imm = {{11{0}}, 0, 00101010, 1, 0000010001, 1'b0}
        // = 0_0000000000_00101010_1_0000010001_0
        // Hmm, this is getting complex. Let me use a simpler offset value.
        // Let me construct a JAL with a forward offset of 4 bytes (imm=4)
        // J-imm encoding: imm[20]=0, imm[10:1]=0000000010, imm[11]=0, imm[19:12]=00000000
        // Full J-imm: 20'b0_0000000010_0_00000000 concatenated with 0 LSB = 21'b0_0000000010_0_00000000_0 = 4
        // Let me check: bits 20=0, 19:12=0, 11=0, 10:1=2, LSB=0 = 4. Yes!
        log_display("--- B7: J-type (JAL, offset=4) ---");
        apply({1'b0, 10'b0000000010, 1'b0, 8'b0, 5'b0, 7'b1101111});
        check_imm("Imm (J-type 4)", Imm, 32'h00000004);

        // ── B8: R-type has no immediate → Imm=0 ──
        log_display("--- B8: R-type (no immediate) ---");
        apply(32'h00000033);  // ADD
        check_imm("Imm (R-type)", Imm, 32'h00000000);

        // ═════════════════════════════════════════════════════════════════════
        // SECTION C: ALU Control
        // ═════════════════════════════════════════════════════════════════════
        log_display("");
        log_display("========== SECTION C: ALU Control ==========");

        // ── C1-C10: R-type (ALUOp=10) ──
        log_display("--- C1-C10: R-type ALU operations ---");

        // C1: ADD (funct3=000, funct7[30]=0) → 0000
        apply(32'h00000033);
        check_4bit("alu_ctrl ADD", alu_ctrl, 4'b0000);

        // C2: SUB (funct3=000, funct7[30]=1) → 0001
        apply(32'h40000033);  // SUB x0,x0,x0
        check_4bit("alu_ctrl SUB", alu_ctrl, 4'b0001);

        // C3: SLL (funct3=001) → 0010
        apply(32'h00001033);  // SLL x0,x0,x0
        check_4bit("alu_ctrl SLL", alu_ctrl, 4'b0010);

        // C4: SLT (funct3=010) → 0011
        apply(32'h00002033);  // SLT x0,x0,x0
        check_4bit("alu_ctrl SLT", alu_ctrl, 4'b0011);

        // C5: SLTU (funct3=011) → 0100
        apply(32'h00003033);  // SLTU x0,x0,x0
        check_4bit("alu_ctrl SLTU", alu_ctrl, 4'b0100);

        // C6: XOR (funct3=100) → 0101
        apply(32'h00004033);  // XOR x0,x0,x0
        check_4bit("alu_ctrl XOR", alu_ctrl, 4'b0101);

        // C7: SRL (funct3=101, funct7[30]=0) → 0110
        apply(32'h00005033);  // SRL x0,x0,x0
        check_4bit("alu_ctrl SRL", alu_ctrl, 4'b0110);

        // C8: SRA (funct3=101, funct7[30]=1) → 0111
        apply(32'h40005033);  // SRA x0,x0,x0
        check_4bit("alu_ctrl SRA", alu_ctrl, 4'b0111);

        // C9: OR (funct3=110) → 1000
        apply(32'h00006033);  // OR x0,x0,x0
        check_4bit("alu_ctrl OR", alu_ctrl, 4'b1000);

        // C10: AND (funct3=111) → 1001
        apply(32'h00007033);  // AND x0,x0,x0
        check_4bit("alu_ctrl AND", alu_ctrl, 4'b1001);

        // ── C11-C19: I-type OP-IMM (ALUOp=11) ──
        log_display("--- C11-C19: I-type ALU operations ---");

        // C11: ADDI (funct3=000) → 0000
        apply(32'h00000013);  // ADDI x0,x0,0
        check_4bit("alu_ctrl ADDI", alu_ctrl, 4'b0000);

        // C12: SLTI (funct3=010) → 0011
        apply(32'h00002013);  // SLTI x0,x0,0
        check_4bit("alu_ctrl SLTI", alu_ctrl, 4'b0011);

        // C13: SLTIU (funct3=011) → 0100
        apply(32'h00003013);  // SLTIU x0,x0,0
        check_4bit("alu_ctrl SLTIU", alu_ctrl, 4'b0100);

        // C14: XORI (funct3=100) → 0101
        apply(32'h00004013);  // XORI x0,x0,0
        check_4bit("alu_ctrl XORI", alu_ctrl, 4'b0101);

        // C15: ORI (funct3=110) → 1000
        apply(32'h00006013);  // ORI x0,x0,0
        check_4bit("alu_ctrl ORI", alu_ctrl, 4'b1000);

        // C16: ANDI (funct3=111) → 1001
        apply(32'h00007013);  // ANDI x0,x0,0
        check_4bit("alu_ctrl ANDI", alu_ctrl, 4'b1001);

        // C17: SLLI (funct3=001) → 0010
        apply(32'h00001013);  // SLLI x0,x0,0
        check_4bit("alu_ctrl SLLI", alu_ctrl, 4'b0010);

        // C18: SRLI (funct3=101, funct7[30]=0) → 0110
        apply(32'h00005013);  // SRLI x0,x0,0
        check_4bit("alu_ctrl SRLI", alu_ctrl, 4'b0110);

        // C19: SRAI (funct3=101, funct7[30]=1) → 0111
        apply(32'h40005013);  // SRAI x0,x0,0
        check_4bit("alu_ctrl SRAI", alu_ctrl, 4'b0111);

        // ── C20: LUI PASS_B (special encoding 1111) ──
        log_display("--- C20: LUI PASS_B ---");
        apply(32'h00000037);  // LUI x0,0
        check_4bit("alu_ctrl LUI (PASS_B)", alu_ctrl, 4'b1111);

        // ── C21: AUIPC ADD ──
        log_display("--- C21: AUIPC ADD ---");
        apply(32'h00000017);  // AUIPC x0,0
        check_4bit("alu_ctrl AUIPC (ADD)", alu_ctrl, 4'b0000);

        // ── C22: JALR ADD ──
        log_display("--- C22: JALR ADD ---");
        apply(32'h00000067);  // JALR x0,x0,0
        check_4bit("alu_ctrl JALR (ADD)", alu_ctrl, 4'b0000);

        // ── C23: Branch SUB ──
        log_display("--- C23: Branch SUB ---");
        apply(32'h00000063);  // BEQ x0,x0,0
        check_4bit("alu_ctrl Branch (SUB)", alu_ctrl, 4'b0001);

        // ── C24: Load ADD ──
        log_display("--- C24: Load ADD ---");
        apply(32'h00002003);  // LW x0,0(x0)
        check_4bit("alu_ctrl Load (ADD)", alu_ctrl, 4'b0000);

        // ── C25: Store ADD ──
        log_display("--- C25: Store ADD ---");
        apply(32'h00002023);  // SW x0,0(x0)
        check_4bit("alu_ctrl Store (ADD)", alu_ctrl, 4'b0000);

        // ═════════════════════════════════════════════════════════════════════
        // Summary
        // ═════════════════════════════════════════════════════════════════════
        log_display("");
        log_display("==========================================");
        $swrite(msg_summary,
                "Simulation complete: %0d passed, %0d failed, %0d total",
                pass_count, fail_count, pass_count + fail_count);
        log_display(msg_summary);
        $fclose(log_file);
        #10 $finish;
    end

endmodule
