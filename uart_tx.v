module uart_tx #(
    parameter CLK_FREQ = 27_000_000,
    parameter BAUD     = 9600
)(
    input        clk,
    input        rst_n,
    input  [7:0] data,
    input        valid,
    output reg   tx,
    output       busy
);
    localparam DIVIDER = CLK_FREQ / BAUD;

    reg [7:0]  shift_reg;
    reg [3:0]  bit_cnt;
    reg [15:0] clk_cnt; // Nâng lên 16-bit
    reg        sending;

    assign busy = sending;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx <= 1'b1; sending <= 1'b0; bit_cnt <= 4'd0; clk_cnt <= 16'd0;
        end else begin
            if (!sending) begin
                tx <= 1'b1;
                if (valid) begin
                    shift_reg <= data; sending <= 1'b1; bit_cnt <= 4'd0; clk_cnt <= 16'd0;
                end
            end else begin
                if (clk_cnt < DIVIDER - 1) begin
                    clk_cnt <= clk_cnt + 16'd1;
                end else begin
                    clk_cnt <= 16'd0;
                    case (bit_cnt)
                        4'd0: tx <= 1'b0;
                        4'd1: tx <= shift_reg[0];
                        4'd2: tx <= shift_reg[1];
                        4'd3: tx <= shift_reg[2];
                        4'd4: tx <= shift_reg[3];
                        4'd5: tx <= shift_reg[4];
                        4'd6: tx <= shift_reg[5];
                        4'd7: tx <= shift_reg[6];
                        4'd8: tx <= shift_reg[7];
                        4'd9: begin tx <= 1'b1; sending <= 1'b0; end
                        default: tx <= 1'b1;
                    endcase
                    bit_cnt <= bit_cnt + 4'd1;
                end
            end
        end
    end
endmodule