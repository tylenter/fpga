// ============================================================
// Module: barrel_shifter
// Description: 32-bit Barrel Shifter
//              Hỗ trợ SLL (shift left logical)
//                      SRL (shift right logical)
//                      SRA (shift right arithmetic)
// Input:
//   A        - giá trị cần dịch
//   shamt    - số bit cần dịch [4:0] (0-31)
//   dir      - 0: dịch trái (SLL), 1: dịch phải (SRL/SRA)
//   arith    - 0: logical, 1: arithmetic (chỉ có tác dụng khi dir=1)
// ============================================================
module barrel_shifter (
    input  [31:0] A,
    input  [ 4:0] shamt,
    input         dir,    // 0: left, 1: right
    input         arith,  // 0: logical, 1: arithmetic
    output [31:0] Result
);

    wire [31:0] stage0, stage1, stage2, stage3, stage4;
    wire        fill; // bit điền vào khi dịch phải arithmetic

    assign fill = arith & A[31]; // MSB của A nếu là SRA

    // Đảo bit để dùng chung logic dịch phải
    // Trick: dịch trái = đảo, dịch phải, đảo lại
    wire [31:0] A_in;
    genvar i;
    generate
        for (i = 0; i < 32; i = i + 1) begin : reverse_in
            assign A_in[i] = dir ? A[i] : A[31-i];
        end
    endgenerate

    // Stage 0: dịch 1 bit
    assign stage0 = shamt[0] ? {fill, A_in[31:1]} : A_in;

    // Stage 1: dịch 2 bit
    assign stage1 = shamt[1] ? {{2{fill}}, stage0[31:2]} : stage0;

    // Stage 2: dịch 4 bit
    assign stage2 = shamt[2] ? {{4{fill}}, stage1[31:4]} : stage1;

    // Stage 3: dịch 8 bit
    assign stage3 = shamt[3] ? {{8{fill}}, stage2[31:8]} : stage2;

    // Stage 4: dịch 16 bit
    assign stage4 = shamt[4] ? {{16{fill}}, stage3[31:16]} : stage3;

    // Đảo lại nếu là dịch trái
    wire [31:0] result_pre;
    generate
        for (i = 0; i < 32; i = i + 1) begin : reverse_out
            assign result_pre[i] = dir ? stage4[i] : stage4[31-i];
        end
    endgenerate

    assign Result = result_pre;

endmodule