`timescale 1ns / 1ps

// =============================================================================
// tb_rv32i_top_ctrl — 控制流（分支 + 跳躍）整機驗證
//
// 測試程式：
//   ┌─ 0x00: addi x1, x0, 3         # x1 = 3  (loop counter)
//   │  0x04: addi x2, x0, 0         # x2 = 0  (accumulator)
//   │                              ── Loop (3 iterations) ──
//   │  0x08: beq  x1, x0, +16       # x1==0? → exit to 0x18
//   │  0x0C: add  x2, x2, x1        # x2 += x1
//   │  0x10: addi x1, x1, -1        # x1--
//   │  0x14: jal  x0, -12           # jump back to 0x08
//   │                              ── End Loop; x2 = 3+2+1 = 6 ──
//   │  0x18: jal  x1, +8            # call subroutine → x1=0x1C, go to 0x20
//   │  0x1C: sw   x2, 8(x0)         # [return point] RAM[8] = x2 = 6
//   │  0x20: addi x2, x2, 0         # subroutine body (NOP)
//   └─ 0x24: jalr x0, 0(x1)        # return to 0x1C via x1
//
// 預期：x2=6, RAM[8]=6, x1=0x1C
// =============================================================================

module tb_rv32i_top_ctrl;

    reg Clk; initial Clk = 0; always #5 Clk = ~Clk;
    reg Rst;

    reg [31:0] rom [0:31];
    reg [31:0] ram [0:31];

    wire [31:0] imem_addr, imem_data, dmem_addr, dmem_wdata, dmem_rdata;
    wire        dmem_we;

    assign imem_data  = rom[imem_addr[31:2]];
    assign dmem_rdata = ram[dmem_addr[31:2]];

    always @(posedge Clk) begin
        if (dmem_we) ram[dmem_addr[31:2]] <= dmem_wdata;
    end

    rv32i_top dut (
        .Clk(Clk), .Rst(Rst),
        .imem_addr(imem_addr), .imem_data(imem_data),
        .dmem_addr(dmem_addr), .dmem_wdata(dmem_wdata),
        .dmem_rdata(dmem_rdata), .dmem_we(dmem_we)
    );

    integer i;

    initial begin
        for (i = 0; i < 32; i = i + 1) begin rom[i] = 32'b0; ram[i] = 32'b0; end

        // Program
        rom[ 0] = 32'h00300093;  // 0x00: addi  x1, x0, 3
        rom[ 1] = 32'h00000113;  // 0x04: addi  x2, x0, 0
        rom[ 2] = 32'h00008463;  // 0x08: beq   x1, x0, +16
        rom[ 3] = 32'h00110133;  // 0x0C: add   x2, x2, x1
        rom[ 4] = 32'hFFF08093;  // 0x10: addi  x1, x1, -1
        rom[ 5] = 32'hFF5FF06F;  // 0x14: jal   x0, -12
        rom[ 6] = 32'h008000EF;  // 0x18: jal   x1, +8
        rom[ 7] = 32'h00202423;  // 0x1C: sw    x2, 8(x0)
        rom[ 8] = 32'h00010113;  // 0x20: addi  x2, x2, 0
        rom[ 9] = 32'h00008067;  // 0x24: jalr  x0, 0(x1)

        $dumpfile("tb_rv32i_top_ctrl.vcd");
        $dumpvars(0, tb_rv32i_top_ctrl);

        $display("===================================================================");
        $display("Control Flow Test: Loop (3+2+1) + Subroutine Call/Return via jal/jalr");
        $display("===================================================================");
        $display("");
        $display("  Cycle     PC  Instruction         ALUResult   x1    x2    Action");
        $display("  ───── ────── ────────────────── ────────── ───── ───── ─────────");

        Rst = 1; @(posedge Clk); #1; Rst = 0; @(posedge Clk); #1;

        for (i = 0; i < 25; i = i + 1) begin
            @(posedge Clk); #1;
            $write("  %3d    %4h  %h  %h  %5d %5d ",
                   i, dut.PC, imem_data, dut.u_core.ALUResult,
                   dut.u_core.rf[1], dut.u_core.rf[2]);
            // Decode action
            case (dut.PC[31:2])
                0: $write("addi x1, 3");
                1: $write("addi x2, 0");
                2: $write("beq x1, x0, +16");
                3: $write("add x2, x2, x1");
                4: $write("addi x1, -1  ");
                5: $write("jal x0, -12  ← loop");
                6: $write("jal x1, +8   ← call sub");
                7: $write("sw x2, 8(x0) ← return");
                8: $write("addi x2, x2, 0");
                9: $write("jalr x0, 0(x1) ← ret");
                default: $write("NOP");
            endcase
            if (dmem_we) $write("  ★ STORE addr=%h data=%h", dmem_addr, dmem_wdata);
            $display("");
        end

        $display("");
        $display("=== Verification ===");
        if (dut.u_core.rf[2] === 32'd6) $display("  x2 = %d = 6  PASS ✓", dut.u_core.rf[2]);
        else $display("  x2 = %d (expected 6) FAIL ✗", dut.u_core.rf[2]);
        if (dut.u_core.rf[1] === 32'h0000001C) $display("  x1 = %h = 0x1C PASS ✓", dut.u_core.rf[1]);
        else $display("  x1 = %h (expected 0x1C) FAIL ✗", dut.u_core.rf[1]);
        if (ram[2] === 32'd6) $display("  RAM[8] = %d = 6  PASS ✓", ram[2]);
        else $display("  RAM[8] = %d (expected 6) FAIL ✗", ram[2]);
        $display("");
        $display("Done.");
        $finish;
    end

endmodule
