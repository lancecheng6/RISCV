// =============================================================================
// MEM_WB_Stage — 訪存與寫回大模組
//
// 功能：純組合邏輯多工器，根據 MemtoReg[1:0] 選擇寫回 Register File 的資料。
//
// MemtoReg 解碼：
//   2'b00 → ALUResult（R-type, I-type, LUI, AUIPC 等運算結果）
//   2'b01 → MemData  （Load 指令從 Data RAM 讀出的資料）
//   2'b10 → PC_Plus4 （JAL / JALR 的返回地址）
//   others → 32'b0   （安全預設）
// =============================================================================
`timescale 1ns/1ps

module MEM_WB_Stage (
    input  wire [31:0] ALUResult,   // 來自 Reg_ALU_Core 的運算結果
    input  wire [31:0] PC_Plus4,    // 來自 IF_Stage 的 PC+4
    input  wire [31:0] MemData,     // 來自外掛 Data RAM 的讀出資料
    input  wire [ 1:0] MemtoReg,    // 來自 Decoder_Control 的寫回選擇
    output wire [31:0] WB_Data      // 寫回 Register File 的資料
);

    // =========================================================================
    // Write-Back Multiplexer (Combinational)
    // =========================================================================
    assign WB_Data = (MemtoReg == 2'b01) ? MemData   :
                     (MemtoReg == 2'b10) ? PC_Plus4  :
                     (MemtoReg == 2'b00) ? ALUResult :
                     32'b0;

endmodule
