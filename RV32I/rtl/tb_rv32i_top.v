`timescale 1ns / 1ps

// =============================================================================
// tb_rv32i_top — Single-Cycle RV32I Top-Level Integration Testbench
//
// 測試程式（5 條 RV32I 指令）：
//   addi x1, x0, 32       → x1 = 32
//   addi x2, x0, 10       → x2 = 10
//   add  x3, x1, x2       → x3 = x1 + x2 = 42
//   sw   x3, 4(x0)        → RAM[4] = x3 = 42
//   lw   x4, 4(x0)        → x4 = RAM[4] = 42
//
// 預期最終狀態：x1=32, x2=10, x3=42, x4=42
// =============================================================================

module tb_rv32i_top;

    // =========================================================================
    // Clock & Reset
    // =========================================================================
    reg Clk;
    reg Rst;

    initial Clk = 0;
    always #5 Clk = ~Clk;

    // =========================================================================
    // Behavioral ROM (Instruction Memory) & RAM (Data Memory)
    // =========================================================================
    reg [31:0] rom [0:31];       // 32 words of instruction memory
    reg [31:0] ram [0:31];       // 32 words of data memory

    // ── ROM programming ──
    initial begin
        //        PC offset     Machine Code       Assembly
        rom[0] = 32'h02000093;  // 0x00: addi x1, x0, 32    → x1 = 32
        rom[1] = 32'h00A00113;  // 0x04: addi x2, x0, 10    → x2 = 10
        rom[2] = 32'h002081B3;  // 0x08: add  x3, x1, x2    → x3 = 42
        rom[3] = 32'h00302223;  // 0x0C: sw   x3, 4(x0)     → RAM[4] = 42
        rom[4] = 32'h00402203;  // 0x10: lw   x4, 4(x0)     → x4 = RAM[4] = 42
        // all subsequent rom entries are 0 (NOPs / safe decode)
    end

    // ── ROM / RAM interface wires ──
    wire [31:0] imem_addr;
    wire [31:0] imem_data;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [31:0] dmem_rdata;
    wire        dmem_we;

    // Async ROM read (combinational, word-aligned)
    assign imem_data = rom[imem_addr[31:2]];

    // Async RAM read (combinational, word-aligned)
    assign dmem_rdata = ram[dmem_addr[31:2]];

    // Sync RAM write (on posedge Clk when dmem_we=1)
    always @(posedge Clk) begin
        if (dmem_we) begin
            ram[dmem_addr[31:2]] <= dmem_wdata;
        end
    end

    // =========================================================================
    // DUT Instantiation
    // =========================================================================
    rv32i_top dut (
        .Clk        (Clk),
        .Rst        (Rst),
        .imem_addr  (imem_addr),
        .imem_data  (imem_data),
        .dmem_addr  (dmem_addr),
        .dmem_wdata (dmem_wdata),
        .dmem_rdata (dmem_rdata),
        .dmem_we    (dmem_we)
    );

    // =========================================================================
    // Log & VCD Setup
    // =========================================================================
    integer log_file;
    initial begin
        $dumpfile("tb_rv32i_top.vcd");
        $dumpvars(0, tb_rv32i_top);
        log_file = $fopen("tb_rv32i_top.log", "w");
    end

    // =========================================================================
    // Helpers
    // =========================================================================
    integer pass_count, fail_count;
    reg [512:0] msg_line, msg_summary;

    task tlog;
        input [512:0] msg;
        begin
            $display("%s", msg);
            $fdisplay(log_file, "%s", msg);
        end
    endtask

    // ── Print and log register & pipeline state every cycle ──
    task print_state;
        input [31:0] cycle;
        reg [1024:0] fmt;
        begin
            fmt = "Cycle %0d | PC=%h | Instr=%h | ALUResult=%h | x1=%d x2=%d x3=%d x4=%d | dmem_we=%b addr=%h wdata=%h";
            $swrite(msg_line, fmt,
                    cycle, dut.PC, imem_data, dut.u_core.ALUResult,
                    dut.u_core.rf[1], dut.u_core.rf[2],
                    dut.u_core.rf[3], dut.u_core.rf[4],
                    dmem_we, dmem_addr, dmem_wdata);
            $display("%s", msg_line);
            $fdisplay(log_file, "%s", msg_line);
        end
    endtask

    // ── Check a register value and count pass/fail ──
    task check_reg;
        input [2:0]  reg_id;
        input [31:0] expected;
        reg [31:0]   actual;
        reg [256:0]  label;
        begin
            actual = dut.u_core.rf[reg_id];
            $swrite(label, "x%0d", reg_id);
            if (actual === expected) begin
                $swrite(msg_line, "  %0s => %d (expected %d) PASS @cycle=%0t",
                        label, actual, expected, $time);
                pass_count = pass_count + 1;
            end else begin
                $swrite(msg_line, "  %0s => %d (expected %d) FAIL @cycle=%0t",
                        label, actual, expected, $time);
                fail_count = fail_count + 1;
            end
            $display("%s", msg_line);
            $fdisplay(log_file, "%s", msg_line);
        end
    endtask

    // =========================================================================
    // Main Test Sequence
    // =========================================================================
    initial begin
        pass_count = 0; fail_count = 0;

        // ── Initial: ROM clean (remaining entries = 0), RAM clean ──
        // ROM already programmed above; zero-initialize RAM
        for (integer i = 0; i < 32; i = i + 1) ram[i] = 32'b0;

        tlog("============================================");
        tlog("RV32I Single-Cycle Top-Level Integration Test");
        tlog("============================================");
        tlog("");
        tlog("Test Program:");
        tlog("  [0x00] addi x1, x0, 32        # x1 = 32");
        tlog("  [0x04] addi x2, x0, 10        # x2 = 10");
        tlog("  [0x08] add  x3, x1, x2        # x3 = 42");
        tlog("  [0x0C] sw   x3, 4(x0)         # RAM[4] = 42");
        tlog("  [0x10] lw   x4, 4(x0)         # x4 = RAM[4] = 42");
        tlog("");
        tlog("Expected final: x1=32, x2=10, x3=42, x4=42");
        tlog("");

        // ── Apply reset ──
        tlog("--- Applying Reset ---");
        Rst = 1;
        @(posedge Clk); #1;
        Rst = 0;
        @(posedge Clk); #1;  // cycle 0: PC=0, first instruction fetched

        // ── Run for 8 cycles with per-cycle state dump ──
        tlog("");
        tlog("--- Execution Trace ---");
        for (integer cyc = 0; cyc < 8; cyc = cyc + 1) begin
            print_state(cyc);
            @(posedge Clk); #1;
        end

        // ── Final state check ──
        tlog("");
        tlog("--- Final Register Check ---");
        check_reg(1, 32'd32);   // x1 should be 32
        check_reg(2, 32'd10);   // x2 should be 10
        check_reg(3, 32'd42);   // x3 should be 42
        check_reg(4, 32'd42);   // x4 should be 42 (loaded from RAM)

        // ── Also verify RAM[4] = 42 ──
        if (ram[1] === 32'd42) begin
            tlog("  RAM[4] => 42 PASS");
            pass_count = pass_count + 1;
        end else begin
            $swrite(msg_line, "  RAM[4] => %d (expected 42) FAIL", ram[1]);
            tlog(msg_line);
            fail_count = fail_count + 1;
        end

        // ── Summary ──
        tlog("");
        tlog("============================================");
        $swrite(msg_summary,
                "Simulation complete: %0d passed, %0d failed, %0d total",
                pass_count, fail_count, pass_count + fail_count);
        tlog(msg_summary);
        $fclose(log_file);
        #10 $finish;
    end

endmodule
