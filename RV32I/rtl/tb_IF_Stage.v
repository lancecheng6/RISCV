`timescale 1ns / 1ps

// =============================================================================
// TB_IF_Stage — IF_Stage 模擬驗證
//
// 測試項目：
//   1. 重置（Rst=1 → PC=0）
//   2. 連續順序執行（PC+4）
//   3. PC+4 輸出線正確性（PC_Plus4 = PC + 4）
//   4. 分支目標 — 正向偏移（PCSrc=1, Imm=+ve）
//   5. 分支目標 — 負向偏移（PCSrc=1, Imm=-ve, 回跳）
//   6. JALR 目標（JALR=1, ALUResult → LSB 清 0）
//   7. JALR 優先於 PCSrc（同時為 1 時 JALR 勝出）
// =============================================================================

module tb_IF_Stage;

    // =========================================================================
    // DUT Signals
    // =========================================================================
    reg        Clk;
    reg        Rst;
    reg        PCSrc;
    reg        JALR;
    reg [31:0] Imm;
    reg [31:0] ALUResult;
    wire [31:0] PC;
    wire [31:0] PC_Plus4;

    // =========================================================================
    // DUT Instantiation
    // =========================================================================
    IF_Stage dut (
        .Clk       (Clk),
        .Rst       (Rst),
        .PCSrc     (PCSrc),
        .JALR      (JALR),
        .Imm       (Imm),
        .ALUResult (ALUResult),
        .PC        (PC),
        .PC_Plus4  (PC_Plus4)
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
        $dumpfile("tb_IF_Stage.vcd");
        $dumpvars(0, tb_IF_Stage);
        log_file = $fopen("tb_IF_Stage.log", "w");
    end

    // =========================================================================
    // Log Helper Tasks
    // =========================================================================
    task log_display;
        input [512:0] msg;
        begin
            $display("%s", msg);
            $fdisplay(log_file, "%s", msg);
        end
    endtask

    task log_compare;
        input [256:0] label;
        input [31:0]  actual;
        input [31:0]  expected;
        reg [512:0] msg;
        begin
            if (actual == expected) begin
                $swrite(msg, "  %0s => %h (expected %h) PASS @time=%0t",
                        label, actual, expected, $time);
            end else begin
                $swrite(msg, "  %0s => %h (expected %h) FAIL @time=%0t",
                        label, actual, expected, $time);
            end
            $display("%s", msg);
            $fdisplay(log_file, "%s", msg);
        end
    endtask

    // =========================================================================
    // Helper: wait for a rising clock edge
    // =========================================================================
    task tick;
        begin
            @(posedge Clk);
            #1;  // small delta past the edge, outputs are stable
        end
    endtask

    // =========================================================================
    // Test Stimulus
    // =========================================================================
    integer pass_count, fail_count;
    reg [512:0] msg_summary;

    initial begin
        pass_count = 0;
        fail_count = 0;

        // ─────────────────────────────────────────────────────────────────────
        // Initialization: all inputs low before reset
        // ─────────────────────────────────────────────────────────────────────
        Rst       = 0;
        PCSrc     = 0;
        JALR      = 0;
        Imm       = 32'd0;
        ALUResult = 32'd0;

        log_display("========================================");
        log_display("IF_Stage Testbench");
        log_display("========================================");

        // ═════════════════════════════════════════════════════════════════════
        // Test 1: Reset
        // ═════════════════════════════════════════════════════════════════════
        log_display("--- Test 1: Reset ---");
        Rst = 1;
        tick;  // Rst=1 for 1 cycle
        Rst = 0;
        #1;
        // After reset, PC should be 0
        if (PC === 32'd0) begin
            log_display("  Reset => PC=0 PASS");
            pass_count = pass_count + 1;
        end else begin
            log_display({"  Reset => PC=",
                         PC[31:0], " (expected 0) FAIL"});
            fail_count = fail_count + 1;
        end

        // ═════════════════════════════════════════════════════════════════════
        // Test 2: Sequential PC+4 (3 cycles)
        // ═════════════════════════════════════════════════════════════════════
        log_display("--- Test 2: Sequential PC+4 ---");
        PCSrc = 0;  JALR = 0;  Imm = 32'd0;  ALUResult = 32'd0;

        tick;  // PC should go from 0 → 4
        log_compare("PC after 1st +4", PC, 32'd4);
        if (PC == 32'd4) pass_count = pass_count + 1;
        else fail_count = fail_count + 1;

        tick;  // PC should go from 4 → 8
        log_compare("PC after 2nd +4", PC, 32'd8);
        if (PC == 32'd8) pass_count = pass_count + 1;
        else fail_count = fail_count + 1;

        tick;  // PC should go from 8 → 12
        log_compare("PC after 3rd +4", PC, 32'd12);
        if (PC == 32'd12) pass_count = pass_count + 1;
        else fail_count = fail_count + 1;

        // ═════════════════════════════════════════════════════════════════════
        // Test 3: PC_Plus4 = PC + 4 (combinational check)
        // ═════════════════════════════════════════════════════════════════════
        log_display("--- Test 3: PC_Plus4 correctness ---");
        // At this point PC = 12, PC_Plus4 should be 16
        log_compare("PC_Plus4 @ PC=12", PC_Plus4, 32'd16);
        if (PC_Plus4 == 32'd16) pass_count = pass_count + 1;
        else fail_count = fail_count + 1;

        // ═════════════════════════════════════════════════════════════════════
        // Test 4: Branch target — forward offset (PCSrc=1, Imm=+36)
        // ═════════════════════════════════════════════════════════════════════
        log_display("--- Test 4: Branch forward (PC + 36) ---");
        PCSrc = 1;  JALR = 0;  Imm = 32'd36;  ALUResult = 32'd0;
        tick;  // PC should go from 12 → 12 + 36 = 48
        log_compare("PC after branch +36", PC, 32'd48);
        if (PC == 32'd48) pass_count = pass_count + 1;
        else fail_count = fail_count + 1;

        // ═════════════════════════════════════════════════════════════════════
        // Test 5: Branch target — backward offset (PCSrc=1, Imm=-20)
        // ═════════════════════════════════════════════════════════════════════
        log_display("--- Test 5: Branch backward (PC - 20) ---");
        PCSrc = 1;  JALR = 0;  Imm = -32'd20;  ALUResult = 32'd0;
        // 前一步 PC = 48，向後跳 20 → 28
        tick;
        log_compare("PC after branch -20", PC, 32'd28);
        if (PC == 32'd28) pass_count = pass_count + 1;
        else fail_count = fail_count + 1;

        // ═════════════════════════════════════════════════════════════════════
        // Test 6: JALR target (JALR=1, ALUResult with LSB=1)
        // ═════════════════════════════════════════════════════════════════════
        log_display("--- Test 6: JALR target (ALUResult & ~1) ---");
        PCSrc = 0;  JALR = 1;  Imm = 32'd0;
        ALUResult = 32'h10001001;  // LSB=1, should be cleared to 10001000
        tick;  // PC should go to ALUResult & ~1 = 32'h10001000
        log_compare("PC after JALR", PC, 32'h10001000);
        if (PC == 32'h10001000) pass_count = pass_count + 1;
        else fail_count = fail_count + 1;

        // ═════════════════════════════════════════════════════════════════════
        // Test 7: JALR vs PCSrc priority (both=1, JALR should win)
        // ═════════════════════════════════════════════════════════════════════
        log_display("--- Test 7: JALR priority over PCSrc ---");
        PCSrc = 1;  JALR = 1;  Imm = 32'hDEAD;
        ALUResult = 32'h20000005;  // expect 20000004 after LSB clear
        tick;  // PC should be ALUResult & ~1 = 32'h20000004
        log_compare("PC JALR wins (both=1)", PC, 32'h20000004);
        if (PC == 32'h20000004) pass_count = pass_count + 1;
        else fail_count = fail_count + 1;

        // ─────────────────────────────────────────────────────────────────────
        // Summary
        // ─────────────────────────────────────────────────────────────────────
        $swrite(msg_summary,
                "Simulation complete: %0d passed, %0d failed, %0d total",
                pass_count, fail_count, pass_count + fail_count);
        log_display(msg_summary);
        $fclose(log_file);
        #10 $finish;
    end

endmodule
