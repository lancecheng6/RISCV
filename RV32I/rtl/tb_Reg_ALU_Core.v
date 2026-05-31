`timescale 1ns / 1ps

// =============================================================================
// TB_Reg_ALU_Core — Reg_ALU_Core 模擬驗證
//
// 測試項目：
//   組 A — Register File：x0 恆 0、寫入再讀回、RegWrite 閘控
//   組 B — ALU Operand Mux：rs1/PC (ALUSrcA)、rs2/Imm (ALUSrc)
//   組 C — ALU 運算：ADD / SUB / SLL / SLT / SLTU / XOR / SRL / SRA / OR / AND / PASS_B
//   組 D — 比較旗標：Zero / Less / LessU
// =============================================================================

module tb_Reg_ALU_Core;

    // =========================================================================
    // DUT Signals
    // =========================================================================
    reg        Clk;
    reg        Rst;
    reg        RegWrite;
    reg        ALUSrc;
    reg        ALUSrcA;
    reg [ 3:0] alu_ctrl;
    reg [ 4:0] rs1_addr;
    reg [ 4:0] rs2_addr;
    reg [ 4:0] rd_addr;
    reg [31:0] Imm;
    reg [31:0] PC;
    reg [31:0] WB_Data;
    wire [31:0] ALUResult;
    wire [31:0] MemWriteData;
    wire        Zero;
    wire        Less;
    wire        LessU;

    // =========================================================================
    // DUT Instantiation
    // =========================================================================
    Reg_ALU_Core dut (
        .Clk        (Clk),
        .Rst        (Rst),
        .RegWrite   (RegWrite),
        .ALUSrc     (ALUSrc),
        .ALUSrcA    (ALUSrcA),
        .alu_ctrl   (alu_ctrl),
        .rs1_addr   (rs1_addr),
        .rs2_addr   (rs2_addr),
        .rd_addr    (rd_addr),
        .Imm        (Imm),
        .PC         (PC),
        .WB_Data    (WB_Data),
        .ALUResult  (ALUResult),
        .MemWriteData(MemWriteData),
        .Zero       (Zero),
        .Less       (Less),
        .LessU      (LessU)
    );

    // =========================================================================
    // Clock Generator (period = 10 ns)
    // =========================================================================
    initial Clk = 0;
    always #5 Clk = ~Clk;

    // =========================================================================
    // Log and VCD Setup
    // =========================================================================
    integer log_file;
    initial begin
        $dumpfile("tb_Reg_ALU_Core.vcd");
        $dumpvars(0, tb_Reg_ALU_Core);
        log_file = $fopen("tb_Reg_ALU_Core.log", "w");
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

    task check_eq;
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

    // ── Wait for rising clock edge, then small delta ──
    task tick;
        begin
            @(posedge Clk);
            #1;
        end
    endtask

    // ── Drive all inputs to default (safe) state ──
    task defaults;
        begin
            RegWrite = 1'b0;
            ALUSrc   = 1'b0;
            ALUSrcA  = 1'b0;
            alu_ctrl = 4'b0000;
            rs1_addr = 5'b0;
            rs2_addr = 5'b0;
            rd_addr  = 5'b0;
            Imm      = 32'd0;
            PC       = 32'd0;
            WB_Data  = 32'd0;
        end
    endtask

    // =========================================================================
    // Main Test Sequence
    // =========================================================================
    initial begin
        pass_count = 0; fail_count = 0;
        defaults;
        #2;

        log_display("=============================================");
        log_display("Reg_ALU_Core Testbench");
        log_display("=============================================");

        // ── Reset ──
        log_display("--- Reset ---");
        Rst = 1; tick; Rst = 0;
        log_display("  Reset done");

        // ═════════════════════════════════════════════════════════════════════
        // SECTION A: Register File
        // ═════════════════════════════════════════════════════════════════════
        log_display("");
        log_display("========== SECTION A: Register File ==========");

        // ── A1: x0 always 0 (hardwired) ──
        log_display("--- A1: x0 read returns 0 ---");
        rs1_addr = 5'd0; rs2_addr = 5'd0;
        ALUSrcA = 1'b0; ALUSrc = 1'b0; alu_ctrl = 4'b0001;  // SUB: rs1 - rs2 = 0 - 0 = 0
        #1;
        check_eq("ALUResult (x0-x0)", ALUResult, 32'd0);

        // ── A2: Write x1=0xA5A5A5A5, read back ──
        log_display("--- A2: Write x1=0xA5A5A5A5, read back ---");
        defaults;
        rd_addr = 5'd1; RegWrite = 1'b1; WB_Data = 32'hA5A5A5A5;
        tick;  // write happens here
        RegWrite = 1'b0;
        // Read via rs1: use ADD(rs1 + 0)
        rs1_addr = 5'd1; ALUSrcA = 1'b0; ALUSrc = 1'b1; Imm = 32'd0; alu_ctrl = 4'b0000;
        #1;
        check_eq("ALUResult (read x1)", ALUResult, 32'hA5A5A5A5);

        // ── A3: Write x2=0x5A5A5A5A, read back via MemWriteData ──
        log_display("--- A3: Write x2=0x5A5A5A5A, read back via MemWriteData ---");
        defaults;
        rd_addr = 5'd2; RegWrite = 1'b1; WB_Data = 32'h5A5A5A5A;
        tick;
        RegWrite = 1'b0;
        // MemWriteData = read_data2 = rf[rs2]
        rs2_addr = 5'd2;
        #1;
        check_eq("MemWriteData (read x2)", MemWriteData, 32'h5A5A5A5A);

        // ── A4: RegWrite=0 prevents write ──
        log_display("--- A4: RegWrite=0 prevents write to x3 ---");
        defaults;
        // First write to x3
        rd_addr = 5'd3; RegWrite = 1'b1; WB_Data = 32'hDEADBEEF;
        tick;
        // Now try to write with RegWrite=0 (should NOT write)
        rd_addr = 5'd3; RegWrite = 1'b0; WB_Data = 32'hFFFFFFFF;
        tick;
        // Read back x3 — should still be DEADBEEF
        rs1_addr = 5'd3; ALUSrcA = 1'b0; ALUSrc = 1'b1; Imm = 32'd0; alu_ctrl = 4'b0000;
        #1;
        check_eq("ALUResult (x3 unchanged)", ALUResult, 32'hDEADBEEF);

        // ── A5: Writing to x0 is silently ignored ──
        log_display("--- A5: Write to x0 ignored ---");
        defaults;
        rd_addr = 5'd0; RegWrite = 1'b1; WB_Data = 32'hF00DF00D;
        tick;
        RegWrite = 1'b0;
        // Read x0 — should still be 0
        rs1_addr = 5'd0; ALUSrcA = 1'b0; ALUSrc = 1'b1; Imm = 32'd0; alu_ctrl = 4'b0000;
        #1;
        check_eq("ALUResult (x0 still 0)", ALUResult, 32'd0);

        // ═════════════════════════════════════════════════════════════════════
        // SECTION B: ALU Operand Muxes
        // ═════════════════════════════════════════════════════════════════════
        log_display("");
        log_display("========== SECTION B: ALU Operand Muxes ==========");

        // Prepare: write x10=0x11111111, x11=0x22222222
        defaults;
        rd_addr = 5'd10; RegWrite = 1'b1; WB_Data = 32'h11111111; tick;
        rd_addr = 5'd11; RegWrite = 1'b1; WB_Data = 32'h22222222; tick;
        RegWrite = 1'b0;

        // ── B1: ALUSrcA=0, ALUSrc=0 → op_a=rs1, op_b=rs2 ──
        log_display("--- B1: ALUSrcA=0, ALUSrc=0 (rs1 + rs2) ---");
        rs1_addr = 5'd10; rs2_addr = 5'd11;
        ALUSrcA = 1'b0; ALUSrc = 1'b0; alu_ctrl = 4'b0000;  // ADD
        #1;
        check_eq("rs1+rs2 = 0x11111111+0x22222222", ALUResult, 32'h33333333);

        // ── B2: ALUSrcA=0, ALUSrc=1 → op_a=rs1, op_b=Imm ──
        log_display("--- B2: ALUSrcA=0, ALUSrc=1 (rs1 + Imm) ---");
        rs1_addr = 5'd10; ALUSrcA = 1'b0;
        ALUSrc = 1'b1; Imm = 32'h12345678; alu_ctrl = 4'b0000;  // ADD
        #1;
        check_eq("rs1+Imm = 0x11111111+0x12345678", ALUResult, 32'h23456789);

        // ── B3: ALUSrcA=1, ALUSrc=1 → op_a=PC, op_b=Imm (AUIPC) ──
        log_display("--- B3: ALUSrcA=1, ALUSrc=1 (PC + Imm = AUIPC) ---");
        PC = 32'h80000000; Imm = 32'h00001000;
        ALUSrcA = 1'b1; ALUSrc = 1'b1; alu_ctrl = 4'b0000;  // ADD
        #1;
        check_eq("PC+Imm = 0x80000000+0x1000", ALUResult, 32'h80001000);

        // ═════════════════════════════════════════════════════════════════════
        // SECTION C: ALU Operations
        // ═════════════════════════════════════════════════════════════════════
        log_display("");
        log_display("========== SECTION C: ALU Operations ==========");

        // Use direct inputs for ALU via muxes; bypass register file reads
        // op_a comes from rs1 (write x15=TEST_A) or PC
        // op_b comes from rs2 or Imm

        // Write test values to registers
        defaults;
        rd_addr = 5'd15; RegWrite = 1'b1; WB_Data = 32'd7;  tick;  // x15 = 7
        rd_addr = 5'd16; RegWrite = 1'b1; WB_Data = 32'd3;  tick;  // x16 = 3
        rd_addr = 5'd17; RegWrite = 1'b1; WB_Data = 32'h80000000; tick;  // x17 = 0x80000000
        rd_addr = 5'd18; RegWrite = 1'b1; WB_Data = 32'h00000008; tick;  // x18 = 8
        RegWrite = 1'b0;

        // ── C1: ADD (0000): 7 + 3 = 10 ──
        log_display("--- C1: ADD (alu_ctrl=0000) ---");
        rs1_addr = 5'd15; rs2_addr = 5'd16;
        ALUSrcA = 1'b0; ALUSrc = 1'b0; alu_ctrl = 4'b0000;
        #1;
        check_eq("7 + 3", ALUResult, 32'd10);

        // ── C2: SUB (0001): 7 - 3 = 4 ──
        log_display("--- C2: SUB (alu_ctrl=0001) ---");
        alu_ctrl = 4'b0001;
        #1;
        check_eq("7 - 3", ALUResult, 32'd4);

        // ── C3: SLL (0010): 1 << 3 = 8 ──
        log_display("--- C3: SLL (alu_ctrl=0010) ---");
        ALUSrc = 1'b1; Imm = 32'd3; rs1_addr = 5'd0;
        ALUSrcA = 1'b0; alu_ctrl = 4'b0010;
        // op_a = rs1 (x0=0)... need to load a value. Use Imm for op_b via ALUSrc=1
        // Actually let me use PC as op_a with value 1
        PC = 32'd1; ALUSrcA = 1'b1;  // op_a = PC = 1
        ALUSrc = 1'b1; Imm = 32'd3;  // op_b = Imm = 3
        alu_ctrl = 4'b0010;          // SLL: 1 << 3 = 8
        #1;
        check_eq("1 << 3", ALUResult, 32'd8);

        // ── C4: SLT (0011): signed comparison ──
        log_display("--- C4: SLT (alu_ctrl=0011) ---");
        // Test: $signed(-5) < $signed(3) → 1.
        // op_a = PC = -5 (as signed)
        PC = -32'd5; ALUSrcA = 1'b1;  // op_a = -5
        ALUSrc = 1'b1; Imm = 32'd3;   // op_b = 3
        alu_ctrl = 4'b0011;
        #1;
        check_eq("SLT(-5, 3)", ALUResult, 32'd1);

        // Test: $signed(3) < $signed(-5) → 0
        PC = 32'd3; Imm = -32'd5;
        #1;
        check_eq("SLT(3, -5)", ALUResult, 32'd0);

        // ── C5: SLTU (0100): unsigned comparison ──
        log_display("--- C5: SLTU (alu_ctrl=0100) ---");
        PC = 32'd3; Imm = 32'd5; alu_ctrl = 4'b0100;
        #1;
        check_eq("SLTU(3, 5)", ALUResult, 32'd1);

        PC = 32'd5; Imm = 32'd3;
        #1;
        check_eq("SLTU(5, 3)", ALUResult, 32'd0);

        // ── C6: XOR (0101): 0xA ^ 0x3 = 0x9 ──
        log_display("--- C6: XOR (alu_ctrl=0101) ---");
        PC = 32'hA; Imm = 32'h3; ALUSrcA = 1'b1; ALUSrc = 1'b1; alu_ctrl = 4'b0101;
        #1;
        check_eq("0xA ^ 0x3", ALUResult, 32'h9);

        // ── C7: SRL (0110): 0x80000010 >> 4 = 0x08000001 ──
        log_display("--- C7: SRL (alu_ctrl=0110) ---");
        PC = 32'h80000010; Imm = 32'd4; alu_ctrl = 4'b0110;
        #1;
        check_eq("0x80000010 >> 4", ALUResult, 32'h08000001);

        // ── C8: SRA (0111): $signed(-16) >>> 2 = -4 ──
        log_display("--- C8: SRA (alu_ctrl=0111) ---");
        PC = -32'd16; Imm = 32'd2; alu_ctrl = 4'b0111;
        #1;
        check_eq("(-16) >>> 2 = -4", ALUResult, -32'd4);

        // Verify: arithmetic right shift preserves sign
        // Also test positive: 16 >>> 2 = 4
        PC = 32'd16;
        #1;
        check_eq("16 >>> 2 = 4", ALUResult, 32'd4);

        // ── C9: OR (1000): 0xA | 0x5 = 0xF ──
        log_display("--- C9: OR (alu_ctrl=1000) ---");
        PC = 32'hA; Imm = 32'h5; alu_ctrl = 4'b1000;
        #1;
        check_eq("0xA | 0x5", ALUResult, 32'hF);

        // ── C10: AND (1001): 0xA & 0x5 = 0x0 ──
        log_display("--- C10: AND (alu_ctrl=1001) ---");
        alu_ctrl = 4'b1001;
        #1;
        check_eq("0xA & 0x5", ALUResult, 32'h0);

        // AND: 0xFF00 & 0x0FF0 = 0x0F00
        PC = 32'h0000FF00; Imm = 32'h00000FF0; alu_ctrl = 4'b1001;
        #1;
        check_eq("0xFF00 & 0x0FF0", ALUResult, 32'h00000F00);

        // ── C11: PASS_B (1111): ALUResult = alu_op_b ──
        log_display("--- C11: PASS_B (alu_ctrl=1111, LUI) ---");
        ALUSrc = 1'b1; Imm = 32'h12345000; ALUSrcA = 1'b0; alu_ctrl = 4'b1111;
        #1;
        check_eq("PASS_B Imm=0x12345000", ALUResult, 32'h12345000);

        // Also via rs2 path
        // Write x19=0xABCDEF01, then PASS_B with ALUSrc=0
        defaults;
        rd_addr = 5'd19; RegWrite = 1'b1; WB_Data = 32'hABCDEF01; tick;
        RegWrite = 1'b0;
        rs2_addr = 5'd19; ALUSrc = 1'b0; ALUSrcA = 1'b0; alu_ctrl = 4'b1111;
        #1;
        check_eq("PASS_B rs2=0xABCDEF01", ALUResult, 32'hABCDEF01);

        // ═════════════════════════════════════════════════════════════════════
        // SECTION D: Flags (Zero, Less, LessU)
        // ═════════════════════════════════════════════════════════════════════
        log_display("");
        log_display("========== SECTION D: Flag Outputs ==========");

        // ── D1: Zero=1 when result == 0 ──
        log_display("--- D1: Zero flag (SUB equal) ---");
        PC = 32'd10; Imm = 32'd10; ALUSrcA = 1'b1; ALUSrc = 1'b1; alu_ctrl = 4'b0001;  // SUB
        #1;
        check_eq("10 - 10", ALUResult, 32'd0);
        check_bit("Zero", Zero, 1'b1);

        // ── D2: Zero=0 when result != 0 ──
        log_display("--- D2: Zero flag (SUB not equal) ---");
        PC = 32'd10; Imm = 32'd7; alu_ctrl = 4'b0001;
        #1;
        check_eq("10 - 7", ALUResult, 32'd3);
        check_bit("Zero", Zero, 1'b0);

        // ── D3: Less flag — signed comparison ──
        log_display("--- D3: Less flag (signed) ---");
        // $signed(2) < $signed(5) → 1
        PC = 32'd2; Imm = 32'd5;
        #1;
        check_bit("Less: 2 < 5", Less, 1'b1);

        // $signed(5) < $signed(2) → 0
        PC = 32'd5; Imm = 32'd2;
        #1;
        check_bit("Less: 5 < 2", Less, 1'b0);

        // $signed(-3) < $signed(2) → 1 (negative < positive)
        PC = -32'd3; Imm = 32'd2;
        #1;
        check_bit("Less: -3 < 2", Less, 1'b1);

        // $signed(2) < $signed(-3) → 0 (positive > negative)
        PC = 32'd2; Imm = -32'd3;
        #1;
        check_bit("Less: 2 < -3", Less, 1'b0);

        // ── D4: LessU flag — unsigned comparison ──
        log_display("--- D4: LessU flag (unsigned) ---");
        // 3 < 5 → 1
        PC = 32'd3; Imm = 32'd5;
        #1;
        check_bit("LessU: 3 < 5", LessU, 1'b1);

        // 5 < 3 → 0
        PC = 32'd5; Imm = 32'd3;
        #1;
        check_bit("LessU: 5 < 3", LessU, 1'b0);

        // 0xFFFFFFFF (unsigned huge) < 5 → 0
        PC = 32'hFFFFFFFF; Imm = 32'd5;
        #1;
        check_bit("LessU: 0xFFFFFFFF < 5", LessU, 1'b0);

        // 5 < 0xFFFFFFFF → 1
        PC = 32'd5; Imm = 32'hFFFFFFFF;
        #1;
        check_bit("LessU: 5 < 0xFFFFFFFF", LessU, 1'b1);

        // ── D5: Flags are always computed (not only during comparison ops) ──
        log_display("--- D5: Flags during ADD ---");
        PC = 32'd3; Imm = 32'd6; ALUSrcA = 1'b1; ALUSrc = 1'b1; alu_ctrl = 4'b0000;  // ADD
        #1;
        check_eq("3+6=9", ALUResult, 32'd9);
        check_bit("Zero (9!=0)", Zero, 1'b0);
        check_bit("Less: 3<6", Less, 1'b1);
        check_bit("LessU: 3<6", LessU, 1'b1);

        // ═════════════════════════════════════════════════════════════════════
        // Summary
        // ═════════════════════════════════════════════════════════════════════
        log_display("");
        log_display("=============================================");
        $swrite(msg_summary,
                "Simulation complete: %0d passed, %0d failed, %0d total",
                pass_count, fail_count, pass_count + fail_count);
        log_display(msg_summary);
        $fclose(log_file);
        #10 $finish;
    end

endmodule
