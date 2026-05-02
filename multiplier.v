// ============================================================
// Module: multiplier
// Description: 32-bit Shift-and-Add Multiplier (unsigned)
//              Dùng cla_adder để tích lũy partial products
//              Mất 33 chu kỳ clock (1 chu kỳ load + 32 bước)
//
// Thuật toán Shift-and-Add:
//   Khởi tạo: hi=0, lo=0
//   Lặp 32 lần:
//     Nếu B[0] = 1: {carry, hi} = hi + A  (CLA adder)
//     Dịch phải 1 bit: {carry, hi, lo} >>= 1
//     B >>= 1
//   Kết quả: {hi, lo} = A * B (64-bit)
//
// Inputs:  clk, rst_n, A[31:0], B[31:0], start
// Outputs: Product_lo[31:0], Product_hi[31:0], done
// ============================================================

module multiplier (
    input             clk,
    input             rst_n,
    input      [31:0] A,
    input      [31:0] B,
    input             start,
    output reg [31:0] Product_lo,
    output reg [31:0] Product_hi,
    output reg        done
);
    localparam IDLE = 1'b0;
    localparam BUSY = 1'b1;

    reg        state;
    reg [4:0]  step;
    reg [31:0] A_reg;
    reg [31:0] B_reg;
    reg [31:0] hi;      // 32 bit cao của accumulator
    reg [31:0] lo;      // 32 bit thấp của accumulator
    reg        carry;   // carry tràn ra khỏi hi

    // CLA adder: hi + A_reg
    wire [31:0] sum;
    wire        cout;
    wire        ovf_unused;

    cla_adder u_add (
        .A        (hi),
        .B        (A_reg),
        .sub      (1'b0),
        .Sum      (sum),
        .Cout     (cout),
        .Overflow (ovf_unused)
    );

    // Tính giá trị hi và lo sau mỗi bước (combinational)
    wire [31:0] hi_add  = sum;          // hi + A khi B[0]=1
    wire        cy_add  = cout;
    wire [31:0] hi_nop  = hi;           // hi không cộng
    wire        cy_nop  = carry;

    // Chọn theo B_reg[0]
    wire [31:0] hi_sel  = B_reg[0] ? hi_add : hi_nop;
    wire        cy_sel  = B_reg[0] ? cy_add : cy_nop;

    // Sau khi cộng xong, dịch phải 1 bit
    wire [31:0] hi_next = {cy_sel,    hi_sel[31:1]};
    wire [31:0] lo_next = {hi_sel[0], lo[31:1]};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= IDLE;
            step       <= 5'd0;
            done       <= 1'b0;
            hi         <= 32'd0;
            lo         <= 32'd0;
            carry      <= 1'b0;
            A_reg      <= 32'd0;
            B_reg      <= 32'd0;
            Product_lo <= 32'd0;
            Product_hi <= 32'd0;
        end else begin
            done <= 1'b0;

            case (state)
                IDLE: begin
                    if (start) begin
                        A_reg <= A;
                        B_reg <= B;
                        hi    <= 32'd0;
                        lo    <= 32'd0;
                        carry <= 1'b0;
                        step  <= 5'd0;
                        state <= BUSY;
                    end
                end

                BUSY: begin
                    hi    <= hi_next;
                    lo    <= lo_next;
                    carry <= 1'b0;          // carry đã gộp vào hi_next
                    B_reg <= B_reg >> 1;

                    if (step == 5'd31) begin
                        Product_hi <= hi_next;
                        Product_lo <= lo_next;
                        done       <= 1'b1;
                        state      <= IDLE;
                    end else begin
                        step <= step + 5'd1;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule