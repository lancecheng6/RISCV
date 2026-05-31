`timescale 1ns / 1ps

module tb_rv32i_top_full;

    reg Clk; initial Clk = 0; always #5 Clk = ~Clk;
    reg Rst;

    reg [31:0] rom [0:63];
    reg [31:0] ram [0:63];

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
        for (i = 0; i < 64; i = i + 1) begin rom[i] = 32'b0; ram[i] = 32'b0; end

        // ── Immediate ALU ──
        rom[ 0] = 32'h00A00093;  // 0x00: addi x1, x0, 10
        rom[ 1] = 32'hFFB00113;  // 0x04: addi x2, x0, -5
        rom[ 2] = 32'h0140A193;  // 0x08: slti x3, x1, 20         → x3=1
        rom[ 3] = 32'hFFF03213;  // 0x0C: sltiu x4, x0, -1        → x4=1
        rom[ 4] = 32'h0FF0F293;  // 0x10: andi x5, x1, 255        → x5=10
        rom[ 5] = 32'h0F00E313;  // 0x14: ori  x6, x1, 240        → x6=250
        rom[ 6] = 32'h0FF0C393;  // 0x18: xori x7, x1, 255        → x7=245

        // ── Register ALU ──
        rom[ 7] = 32'h00208433;  // 0x1C: add  x8, x1, x2         → x8=5
        rom[ 8] = 32'h402084B3;  // 0x20: sub  x9, x1, x2         → x9=15
        rom[ 9] = 32'h0020C533;  // 0x24: xor  x10, x1, x2        → x10=-15
        rom[10] = 32'h0020E5B3;  // 0x28: or   x11, x1, x2        → x11=-5
        rom[11] = 32'h0020F633;  // 0x2C: and  x12, x1, x2        → x12=10

        // ── Shifts ──
        rom[12] = 32'h00200713;  // 0x30: addi x14, x0, 2
        rom[13] = 32'h00E096B3;  // 0x34: sll  x13, x1, x14       → x13=40
        rom[14] = 32'h00E0D7B3;  // 0x38: srl  x15, x1, x14       → x15=2
        rom[15] = 32'h40E15833;  // 0x3C: sra  x16, x2, x14       → x16=-2

        // ── Memory ──
        rom[16] = 32'h00802023;  // 0x40: sw   x8, 0(x0)          → RAM[0]=5
        rom[17] = 32'h00102223;  // 0x44: sw   x1, 4(x0)          → RAM[4]=10
        rom[18] = 32'h00002883;  // 0x48: lw   x17, 0(x0)         → x17=5
        rom[19] = 32'h00402903;  // 0x4C: lw   x18, 4(x0)         → x18=10

        // ── Branches (all taken, skip-1 pattern) ──
        rom[20] = 32'h00000463;  // 0x50: beq  x0, x0, +8         → taken
        rom[21] = 32'h06300993;  // 0x54: addi x19, x0, 99        ← SKIP
        rom[22] = 32'h00101463;  // 0x58: bne  x0, x1, +8         → taken
        rom[23] = 32'h06300993;  // 0x5C: addi x19, x0, 99        ← SKIP
        rom[24] = 32'h00104463;  // 0x60: blt  x0, x1, +8         → taken
        rom[25] = 32'h06300993;  // 0x64: addi x19, x0, 99        ← SKIP
        rom[26] = 32'h00205663;  // 0x68: bge  x0, x2, +12        → taken
        rom[27] = 32'h06300993;  // 0x6C: addi x19, x0, 99        ← SKIP
        rom[28] = 32'h06300993;  // 0x70: addi x19, x0, 99        ← SKIP
        rom[29] = 32'h02A00993;  // 0x74: addi x19, x0, 42        → x19=42

        // ── LUI / AUIPC / JAL ──
        rom[30] = 32'h12345A37;  // 0x78: lui  x20, 0x12345       → x20=0x12345000
        rom[31] = 32'h00000A97;  // 0x7C: auipc x21, 0           → x21=0x0000007C
        rom[32] = 32'h00C00B6F;  // 0x80: jal  x22, +12          → x22=0x84, jump→0x8C
        rom[33] = 32'h00100993;  // 0x84: addi x19, x0, 1        ← SKIP
        rom[34] = 32'h00100993;  // 0x88: addi x19, x0, 1        ← SKIP
        rom[35] = 32'h00100B93;  // 0x8C: addi x23, x0, 1        → x23=1

        $dumpfile("tb_rv32i_top_full.vcd");
        $dumpvars(0, tb_rv32i_top_full);
        $display("=== RV32I Full Integration Test ===");
        $display("Instructions: 36");
        $display("");

        Rst = 1; @(posedge Clk); #1; Rst = 0; @(posedge Clk); #1;

        for (i = 0; i < 45; i = i + 1) begin
            @(posedge Clk); #1;
        end

        $display("=== Final Register Check ===");
        check_r("x1",  dut.u_core.rf[1],  32'h0000000A);
        check_r("x2",  dut.u_core.rf[2],  32'hFFFFFFFB);
        check_r("x3",  dut.u_core.rf[3],  32'h00000001);
        check_r("x4",  dut.u_core.rf[4],  32'h00000001);
        check_r("x5",  dut.u_core.rf[5],  32'h0000000A);
        check_r("x6",  dut.u_core.rf[6],  32'h000000FA);
        check_r("x7",  dut.u_core.rf[7],  32'h000000F5);
        check_r("x8",  dut.u_core.rf[8],  32'h00000005);
        check_r("x9",  dut.u_core.rf[9],  32'h0000000F);
        check_r("x10", dut.u_core.rf[10], 32'hFFFFFFF1);
        check_r("x11", dut.u_core.rf[11], 32'hFFFFFFFB);
        check_r("x12", dut.u_core.rf[12], 32'h0000000A);
        check_r("x13", dut.u_core.rf[13], 32'h00000028);
        check_r("x14", dut.u_core.rf[14], 32'h00000002);
        check_r("x15", dut.u_core.rf[15], 32'h00000002);
        check_r("x16", dut.u_core.rf[16], 32'hFFFFFFFE);
        check_r("x17", dut.u_core.rf[17], 32'h00000005);
        check_r("x18", dut.u_core.rf[18], 32'h0000000A);
        check_r("x19", dut.u_core.rf[19], 32'h0000002A);  // 42
        check_r("x20", dut.u_core.rf[20], 32'h12345000);
        check_r("x21", dut.u_core.rf[21], 32'h0000007C);
        check_r("x22", dut.u_core.rf[22], 32'h00000084);
        check_r("x23", dut.u_core.rf[23], 32'h00000001);

        if (ram[0] === 32'd5)  $display("  RAM[0] => 5  PASS"); else $display("  RAM[0] => %d FAIL", ram[0]);
        if (ram[1] === 32'd10) $display("  RAM[4] => 10 PASS"); else $display("  RAM[4] => %d FAIL", ram[1]);

        $display("\nTotal: 23 reg + 2 RAM = 25 checks");
        $finish;
    end

    task check_r;
        input [7:0] n;
        input [31:0] a;
        input [31:0] e;
        begin
            $write("  x%0d => %d (0x%h)", n, a, a);
            if (a === e) $display(" PASS"); else $display(" FAIL (expected 0x%h)", e);
        end
    endtask

endmodule
