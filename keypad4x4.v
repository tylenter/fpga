// ============================================================
// Module: keypad4x4
// Quét ma trận phím 4x4
// Layout:
//   1  2  3  A
//   4  5  6  B
//   7  8  9  C
//   *  0  #  D
// Output: key_code (4-bit), key_valid (pulse)
// ============================================================
module keypad4x4 #(
    parameter CLK_FREQ = 27_000_000
)(
    input        clk,
    input        rst_n,
    // 4 hàng (output - kéo xuống lần lượt)
    output reg [3:0] row,
    // 4 cột (input - đọc)
    input      [3:0] col,
    // Output
    output reg [3:0] key_code,  // mã phím
    output reg       key_valid  // pulse 1 cycle khi có phím
);
    // Debounce: 20ms
    localparam DEBOUNCE = CLK_FREQ / 50;
    // Scan period: 1ms mỗi hàng
    localparam SCAN_PERIOD = CLK_FREQ / 1000;

    reg [19:0] scan_cnt;
    reg [1:0]  row_idx;    // hàng đang quét 0-3
    reg [19:0] deb_cnt;
    reg [3:0]  last_key;
    reg        key_pressed;
    reg [3:0]  col_stable;

    // Mã phím theo [row][col]
    function [3:0] get_key;
        input [1:0] r;
        input [1:0] c;
        begin
            case ({r, c})
                4'b0000: get_key = 4'h1; // 1
                4'b0001: get_key = 4'h2; // 2
                4'b0010: get_key = 4'h3; // 3
                4'b0011: get_key = 4'hA; // A
                4'b0100: get_key = 4'h4; // 4
                4'b0101: get_key = 4'h5; // 5
                4'b0110: get_key = 4'h6; // 6
                4'b0111: get_key = 4'hB; // B
                4'b1000: get_key = 4'h7; // 7
                4'b1001: get_key = 4'h8; // 8
                4'b1010: get_key = 4'h9; // 9
                4'b1011: get_key = 4'hC; // C
                4'b1100: get_key = 4'hE; // * (Enter/clear input)
                4'b1101: get_key = 4'h0; // 0
                4'b1110: get_key = 4'hF; // # (Calculate)
                4'b1111: get_key = 4'hD; // D
                default: get_key = 4'hF;
            endcase
        end
    endfunction

    reg [1:0] col_idx;
    reg       found;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            row       <= 4'b1110; // kéo hàng 0 xuống
            row_idx   <= 0;
            scan_cnt  <= 0;
            deb_cnt   <= 0;
            key_valid <= 0;
            key_code  <= 0;
            last_key  <= 4'hF;
            key_pressed <= 0;
            col_idx   <= 0;
            found     <= 0;
        end else begin
            key_valid <= 0;

            if (scan_cnt > 0) begin
                scan_cnt <= scan_cnt - 1;
            end else begin
                scan_cnt <= SCAN_PERIOD;

                // Đọc cột sau khi đã ổn định
                found = 0;
                col_idx = 0;
                if (~col[0]) begin found = 1; col_idx = 0; end
                else if (~col[1]) begin found = 1; col_idx = 1; end
                else if (~col[2]) begin found = 1; col_idx = 2; end
                else if (~col[3]) begin found = 1; col_idx = 3; end

                if (found) begin
                    col_stable = get_key(row_idx, col_idx);
                    if (!key_pressed) begin
                        if (deb_cnt < DEBOUNCE) begin
                            deb_cnt <= deb_cnt + SCAN_PERIOD;
                        end else begin
                            key_pressed <= 1;
                            key_code    <= col_stable;
                            key_valid   <= 1;
                            last_key    <= col_stable;
                            deb_cnt     <= 0;
                        end
                    end
                end else begin
                    key_pressed <= 0;
                    deb_cnt     <= 0;
                end

                // Chuyển sang hàng tiếp theo
                row_idx <= row_idx + 1;
                case (row_idx + 1)
                    2'd0: row <= 4'b1110;
                    2'd1: row <= 4'b1101;
                    2'd2: row <= 4'b1011;
                    2'd3: row <= 4'b0111;
                endcase
            end
        end
    end
endmodule