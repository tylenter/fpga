// ============================================================
// Module: alu_top  (v2 - RV32IM)
// Description: ALU 32-bit tương thích RISC-V RV32I + RV32M
//
// ALU Control (alu_ctrl) - 5 bit:
//   5'b00000 -> ADD
//   5'b00001 -> SUB
//   5'b00010 -> AND
//   5'b00011 -> OR
//   5'b00100 -> XOR
//   5'b00101 -> SLL
//   5'b00110 -> SRL
//   5'b00111 -> SRA
//   5'b01000 -> SLT
//   5'b01001 -> SLTU
//   -- RV32M --
//   5'b01010 -> MUL   (32 bit thấp của A*B, signed)
//   5'b01011 -> MULHU (32 bit cao  của A*B, unsigned)
//   5'b01100 -> DIV   (A / B, signed)
//   5'b01101 -> DIVU  (A / B, unsigned)
//   5'b01110 -> REM   (A % B, signed)
//   5'b01111 -> REMU  (A % B, unsigned)
//
// Giao diện sequential (cho MUL/DIV):
//   start  - pulse 1 cycle để bắt đầu tính
//   done   - pulse 1 cycle khi kết quả sẵn sàng
//   (ADD/SUB/... vẫn combinational, done=1 ngay sau start)
//
// Inputs:  clk, rst_n, A, B, alu_ctrl[4:0], start
// Outputs: Result[31:0], Zero, Overflow, done
// ============================================================
    
module alu_top (
    input             clk,
    input             rst_n,
    input      [31:0] A,
    input      [31:0] B,
    input      [ 4:0] alu_ctrl,
    input             start,
    output reg [31:0] Result,
    output            Zero,
    output            Overflow,
    output reg        done
);

    // ================================================================
    // 1. CLA Adder (dùng cho ADD/SUB)
    // ================================================================
    wire        adder_sub     = (alu_ctrl == 5'b00001);
    wire [31:0] adder_sum;
    wire        adder_cout, adder_overflow;

    cla_adder u_adder (
        .A        (A),
        .B        (B),
        .sub      (adder_sub),
        .Sum      (adder_sum),
        .Cout     (adder_cout),
        .Overflow (adder_overflow)
    );

    // ================================================================
    // 2. CLA Adder riêng cho SLT/SLTU (luôn tính A-B)
    // ================================================================
    wire [31:0] cmp_sum;
    wire        cmp_cout, cmp_overflow;

    cla_adder u_cmp (
        .A        (A),
        .B        (B),
        .sub      (1'b1),
        .Sum      (cmp_sum),
        .Cout     (cmp_cout),
        .Overflow (cmp_overflow)
    );

    wire slt_result  = cmp_sum[31] ^ cmp_overflow;
    wire sltu_result = ~cmp_cout;

    // ================================================================
    // 3. Barrel Shifter
    // ================================================================
    wire shift_dir   = (alu_ctrl == 5'b00110) | (alu_ctrl == 5'b00111);
    wire shift_arith = (alu_ctrl == 5'b00111);
    wire [31:0] shift_result;

    barrel_shifter u_shifter (
        .A      (A),
        .shamt  (B[4:0]),
        .dir    (shift_dir),
        .arith  (shift_arith),
        .Result (shift_result)
    );

    // ================================================================
    // 4. Multiplier (unsigned)
    //    MUL (signed): xử lý dấu ở wrapper, nhân phần unsigned
    // ================================================================
    wire is_mul    = (alu_ctrl == 5'b01010) | (alu_ctrl == 5'b01011);
    wire is_mulhu  = (alu_ctrl == 5'b01011);   // unsigned x unsigned
    wire is_mul_s  = (alu_ctrl == 5'b01010);   // signed x signed (MUL)

    // Với MUL signed: chuyển về unsigned, nhớ dấu để bù lại
    wire        A_neg    = is_mul_s & A[31];
    wire        B_neg    = is_mul_s & B[31];
    wire [31:0] A_abs    = A_neg ? (~A + 1) : A;
    wire [31:0] B_abs    = B_neg ? (~B + 1) : B;
    wire        res_neg  = A_neg ^ B_neg;   // kết quả âm nếu dấu khác nhau

    wire        mul_start;
    wire [31:0] mul_lo, mul_hi;
    wire        mul_done;

    // start cho multiplier khi is_mul và nhận được start từ trên
    assign mul_start = start & is_mul;

    multiplier u_mul (
        .clk        (clk),
        .rst_n      (rst_n),
        .A          (is_mul_s ? A_abs : A),
        .B          (is_mul_s ? B_abs : B),
        .start      (mul_start),
        .Product_lo (mul_lo),
        .Product_hi (mul_hi),
        .done       (mul_done)
    );

    // Bù dấu kết quả MUL nếu cần (chỉ 32-bit thấp cho MUL signed)
    wire [31:0] mul_result = (is_mul_s & res_neg) ? (~mul_lo + 1) : mul_lo;
    wire [31:0] mulhu_result = mul_hi;

    // ================================================================
    // 5. Divider (unsigned)
    //    DIV/REM signed: xử lý dấu ở đây
    // ================================================================
    wire is_div  = (alu_ctrl == 5'b01100) | (alu_ctrl == 5'b01101);
    wire is_rem  = (alu_ctrl == 5'b01110) | (alu_ctrl == 5'b01111);
    wire is_divu = (alu_ctrl == 5'b01101);
    wire is_remu = (alu_ctrl == 5'b01111);
    wire is_div_signed = (alu_ctrl == 5'b01100);
    wire is_rem_signed = (alu_ctrl == 5'b01110);

    wire        divrem_op = is_div | is_rem;

    // Xử lý dấu cho DIV/REM signed
    wire        dA_neg   = (is_div_signed | is_rem_signed) & A[31];
    wire        dB_neg   = (is_div_signed | is_rem_signed) & B[31];
    wire [31:0] dA_abs   = dA_neg ? (~A + 1) : A;
    wire [31:0] dB_abs   = dB_neg ? (~B + 1) : B;

    // Kết quả âm: DIV âm nếu dấu khác nhau; REM lấy dấu của A
    wire        div_res_neg = dA_neg ^ dB_neg;
    wire        rem_res_neg = dA_neg;

    wire        div_start;
    wire [31:0] div_quot, div_rem;
    wire        div_done;
    wire        div_by_zero;

    assign div_start = start & divrem_op;

    divider u_div (
        .clk        (clk),
        .rst_n      (rst_n),
        .A          ((is_div_signed | is_rem_signed) ? dA_abs : A),
        .B          ((is_div_signed | is_rem_signed) ? dB_abs : B),
        .start      (div_start),
        .Quotient   (div_quot),
        .Remainder  (div_rem),
        .done       (div_done),
        .div_by_zero(div_by_zero)
    );

    // Bù dấu kết quả
    wire [31:0] div_result = (is_div_signed & div_res_neg & ~div_by_zero)
                             ? (~div_quot + 1) : div_quot;
    wire [31:0] rem_result = (is_rem_signed & rem_res_neg & ~div_by_zero)
                             ? (~div_rem  + 1) : div_rem;

    // ================================================================
    // 6. Latch kết quả MUL/DIV khi done
    // ================================================================
    reg [31:0] mul_result_lat, mulhu_result_lat;
    reg [31:0] div_result_lat, rem_result_lat;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mul_result_lat   <= 32'd0;
            mulhu_result_lat <= 32'd0;
            div_result_lat   <= 32'd0;
            rem_result_lat   <= 32'd0;
        end else begin
            if (mul_done) begin
                mul_result_lat   <= mul_result;
                mulhu_result_lat <= mulhu_result;
            end
            if (div_done) begin
                div_result_lat <= div_result;
                rem_result_lat <= rem_result;
            end
        end
    end

    // ================================================================
    // 7. Done signal
    // ================================================================
    wire is_sequential = is_mul | divrem_op;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            done <= 1'b0;
        else if (!is_sequential)
            done <= start;          // combinational ops: done ngay sau start
        else
            done <= mul_done | div_done;
    end

    // ================================================================
    // 8. MUX kết quả
    // ================================================================
    always @(*) begin
        case (alu_ctrl)
            5'b00000: Result = adder_sum;                   // ADD
            5'b00001: Result = adder_sum;                   // SUB
            5'b00010: Result = A & B;                       // AND
            5'b00011: Result = A | B;                       // OR
            5'b00100: Result = A ^ B;                       // XOR
            5'b00101: Result = shift_result;                // SLL
            5'b00110: Result = shift_result;                // SRL
            5'b00111: Result = shift_result;                // SRA
            5'b01000: Result = {31'b0, slt_result};         // SLT
            5'b01001: Result = {31'b0, sltu_result};        // SLTU
            5'b01010: Result = mul_result_lat;              // MUL
            5'b01011: Result = mulhu_result_lat;            // MULHU
            5'b01100: Result = div_result_lat;              // DIV
            5'b01101: Result = div_result_lat;              // DIVU
            5'b01110: Result = rem_result_lat;              // REM
            5'b01111: Result = rem_result_lat;              // REMU
            default:  Result = 32'b0;
        endcase
    end

    assign Zero     = (Result == 32'b0);
    assign Overflow = adder_overflow & ((alu_ctrl == 5'b00000) | (alu_ctrl == 5'b00001));

endmodule