// ============================================================
// Module: divider
// Description: 32-bit Restoring Division (unsigned)
//              Dùng cla_adder để thực hiện phép trừ thử
//              Mất 33 chu kỳ clock (1 load + 32 bước)
//
// Thuật toán Restoring Division (mỗi bước):
//   1. Dịch trái {remainder, dividend} 1 bit
//      => rem_shifted = {remainder[30:0], dividend[31]}
//   2. Thử trừ: rem_shifted - divisor  (dùng CLA)
//   3. Nếu cout=1 (không borrow, kết quả >= 0):
//         remainder = diff, quotient = {quotient[30:0], 1}
//      Nếu cout=0 (có borrow, kết quả < 0):
//         remainder = rem_shifted (restore), quotient = {quotient[30:0], 0}
//   4. dividend <<= 1
//
// Chia cho 0: RISC-V định nghĩa Quotient = 0xFFFFFFFF, Remainder = A
//
// Inputs:  clk, rst_n, A[31:0], B[31:0], start
// Outputs: Quotient[31:0], Remainder[31:0], done, div_by_zero
// ============================================================

module divider (
    input             clk,
    input             rst_n,
    input      [31:0] A,          // dividend
    input      [31:0] B,          // divisor
    input             start,
    output reg [31:0] Quotient,
    output reg [31:0] Remainder,
    output reg        done,
    output reg        div_by_zero
);
    localparam IDLE = 1'b0;
    localparam BUSY = 1'b1;

    reg        state;
    reg [4:0]  step;
    reg [31:0] divisor_r;
    reg [31:0] dividend_r;
    reg [31:0] remainder_r;
    reg [31:0] quotient_r;

    // ---- Combinational: dịch trái remainder 1 bit, lấy MSB của dividend ----
    wire [31:0] rem_shifted = {remainder_r[30:0], dividend_r[31]};

    // ---- CLA: rem_shifted - divisor_r ----
    wire [31:0] diff;
    wire        diff_cout;      // 1 = không borrow = rem_shifted >= divisor_r
    wire        diff_ovf;

    cla_adder u_sub (
        .A        (rem_shifted),
        .B        (divisor_r),
        .sub      (1'b1),
        .Sum      (diff),
        .Cout     (diff_cout),
        .Overflow (diff_ovf)
    );

    wire restoring = ~diff_cout;   // 1 = cần restore (remainder âm)

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= IDLE;
            step        <= 5'd0;
            done        <= 1'b0;
            div_by_zero <= 1'b0;
            divisor_r   <= 32'd0;
            dividend_r  <= 32'd0;
            remainder_r <= 32'd0;
            quotient_r  <= 32'd0;
            Quotient    <= 32'd0;
            Remainder   <= 32'd0;
        end else begin
            done        <= 1'b0;
            div_by_zero <= 1'b0;

            case (state)
                // --------------------------------------------------
                IDLE: begin
                    if (start) begin
                        if (B == 32'd0) begin
                            // Chia cho 0 - theo chuẩn RISC-V
                            Quotient    <= 32'hFFFF_FFFF;
                            Remainder   <= A;
                            done        <= 1'b1;
                            div_by_zero <= 1'b1;
                        end else begin
                            divisor_r   <= B;
                            dividend_r  <= A;
                            remainder_r <= 32'd0;
                            quotient_r  <= 32'd0;
                            step        <= 5'd0;
                            state       <= BUSY;
                        end
                    end
                end

                // --------------------------------------------------
                BUSY: begin
                    // Cập nhật remainder và quotient
                    if (restoring) begin
                        remainder_r <= rem_shifted;            // restore
                        quotient_r  <= {quotient_r[30:0], 1'b0};
                    end else begin
                        remainder_r <= diff;                   // chấp nhận
                        quotient_r  <= {quotient_r[30:0], 1'b1};
                    end

                    // Dịch dividend trái (bit MSB đã được dùng)
                    dividend_r <= {dividend_r[30:0], 1'b0};

                    if (step == 5'd31) begin
                        // Latch kết quả cuối
                        Quotient  <= restoring ? {quotient_r[30:0], 1'b0}
                                               : {quotient_r[30:0], 1'b1};
                        Remainder <= restoring ? rem_shifted : diff;
                        done      <= 1'b1;
                        state     <= IDLE;
                    end else begin
                        step <= step + 5'd1;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule