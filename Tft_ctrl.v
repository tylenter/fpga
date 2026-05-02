// ============================================================
// Module: tft_ctrl - TFT ST7789 controller
// Single always block để tránh multiple driver
// ============================================================
module tft_ctrl #(
    parameter CLK_FREQ = 27_000_000
)(
    input             clk,
    input             rst_n,
    output            tft_sck,
    output            tft_sda,
    output            tft_res,
    output            tft_dc,
    input             draw_req,
    input      [6:0]  draw_char,
    input      [7:0]  draw_x,
    input      [7:0]  draw_y,
    input      [15:0] draw_fg,
    output reg        draw_done,
    input             fill_req,
    input      [15:0] fill_color,
    output reg        fill_done,
    output reg        busy
);
    localparam [19:0] T_RST = CLK_FREQ / 8;
    localparam [19:0] T_5MS = CLK_FREQ / 200;
    localparam [15:0] BLACK = 16'h0000;

    // ---- SPI ----
    reg        cmd_valid, dat_valid;
    reg  [7:0] byte_out;
    wire       spi_busy, spi_done;

    st7789 #(.CLK_FREQ(CLK_FREQ)) u_spi (
        .clk(clk), .rst_n(rst_n),
        .sck(tft_sck), .sda(tft_sda), .res(tft_res), .dc(tft_dc),
        .cmd_valid(cmd_valid), .dat_valid(dat_valid),
        .byte_in(byte_out), .busy(spi_busy), .done(spi_done)
    );

    // ---- Font ----
    reg  [6:0] font_char;
    reg  [2:0] font_row;
    wire [7:0] font_px;
    font8x8 u_font (.char_code(font_char), .row(font_row), .pixels(font_px));

    // ---- State ----
    reg [9:0]  state, ret_state;
    reg [19:0] delay_cnt;
    reg [16:0] fill_cnt;
    reg [4:0]  px_col;
    reg [3:0]  px_row;
    reg [7:0]  cur_pixels;
    reg [15:0] cur_fg;
    reg [7:0]  cur_x, cur_y;

    // Latched requests — chỉ latch khi không busy
    reg [6:0]  req_char;
    reg [7:0]  req_x, req_y;
    reg [15:0] req_fg, req_fill_color;
    reg        pending_draw, pending_fill;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state<=0; cmd_valid<=0; dat_valid<=0; byte_out<=0;
            delay_cnt<=0; busy<=0; draw_done<=0; fill_done<=0;
            fill_cnt<=0; px_row<=0; px_col<=0;
            font_char<=0; font_row<=0; cur_pixels<=0;
            req_char<=0; req_x<=0; req_y<=0; req_fg<=0; req_fill_color<=0;
            pending_draw<=0; pending_fill<=0;
            cur_fg<=0; cur_x<=0; cur_y<=0;
        end else begin
            cmd_valid <= 0;
            dat_valid <= 0;
            draw_done <= 0;
            fill_done <= 0;

            // Latch requests khi không busy
            if (!busy) begin
                if (draw_req) begin
                    pending_draw    <= 1;
                    req_char        <= draw_char;
                    req_x           <= draw_x;
                    req_y           <= draw_y;
                    req_fg          <= draw_fg;
                end
                if (fill_req) begin
                    pending_fill    <= 1;
                    req_fill_color  <= fill_color;
                end
            end

            case (state)
                // ---- Delay ----
                900: begin
                    if (delay_cnt > 0) delay_cnt <= delay_cnt - 1;
                    else state <= ret_state;
                end
                // ---- Wait SPI ----
                901: if (spi_done) state <= ret_state;

                // ============================================================
                // INIT
                // ============================================================
                0: begin delay_cnt<=T_RST; ret_state<=1; state<=900; end
                1: begin byte_out<=8'h01; cmd_valid<=1; state<=901; ret_state<=2; end
                2: begin delay_cnt<=T_RST; ret_state<=3; state<=900; end
                3: begin byte_out<=8'h11; cmd_valid<=1; state<=901; ret_state<=4; end
                4: begin delay_cnt<=T_5MS; ret_state<=5; state<=900; end
                5: begin byte_out<=8'h3A; cmd_valid<=1; state<=901; ret_state<=6; end
                6: begin byte_out<=8'h55; dat_valid<=1; state<=901; ret_state<=7; end
                7: begin byte_out<=8'h36; cmd_valid<=1; state<=901; ret_state<=8; end
                8: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=9; end
                9: begin byte_out<=8'h21; cmd_valid<=1; state<=901; ret_state<=10; end
                10: begin byte_out<=8'h13; cmd_valid<=1; state<=901; ret_state<=11; end
                11: begin byte_out<=8'h29; cmd_valid<=1; state<=901; ret_state<=12; end
                12: begin delay_cnt<=T_5MS; ret_state<=13; state<=900; end
                // Fill đen khi init
                13: begin
                    pending_fill   <= 1;
                    req_fill_color <= BLACK;
                    state          <= 100;
                end

                // ============================================================
                // IDLE
                // ============================================================
                100: begin
                    busy <= 0;
                    if (pending_fill) begin
                        busy         <= 1;
                        pending_fill <= 0;
                        state        <= 300;
                    end else if (pending_draw) begin
                        busy         <= 1;
                        pending_draw <= 0;
                        state        <= 200;
                    end
                end

                // ============================================================
                // VẼ KÝ TỰ 16x16 (scale 2x từ 8x8)
                // ============================================================
                200: begin
                    cur_x  <= req_x;
                    cur_y  <= req_y;
                    cur_fg <= req_fg;
                    font_char <= req_char;
                    // CASET
                    byte_out<=8'h2A; cmd_valid<=1; state<=901; ret_state<=201;
                end
                201: begin byte_out<=8'h00;      dat_valid<=1; state<=901; ret_state<=202; end
                202: begin byte_out<=req_x;       dat_valid<=1; state<=901; ret_state<=203; end
                203: begin byte_out<=8'h00;       dat_valid<=1; state<=901; ret_state<=204; end
                204: begin byte_out<=req_x+8'd15; dat_valid<=1; state<=901; ret_state<=205; end
                // RASET
                205: begin byte_out<=8'h2B; cmd_valid<=1; state<=901; ret_state<=206; end
                206: begin byte_out<=8'h00;      dat_valid<=1; state<=901; ret_state<=207; end
                207: begin byte_out<=req_y;       dat_valid<=1; state<=901; ret_state<=208; end
                208: begin byte_out<=8'h00;       dat_valid<=1; state<=901; ret_state<=209; end
                209: begin byte_out<=req_y+8'd15; dat_valid<=1; state<=901; ret_state<=210; end
                // RAMWR
                210: begin
                    byte_out<=8'h2C; cmd_valid<=1; state<=901; ret_state<=211;
                    px_row<=0; px_col<=0;
                end
                // Lấy pixel từ font
                211: begin
                    font_row   <= px_row[2:0];
                    state      <= 212;
                end
                212: begin
                    cur_pixels <= font_px;
                    px_col     <= 0;
                    state      <= 213;
                end
                // Vẽ từng pixel (scale 2x ngang: mỗi bit → 2 pixel)
                213: begin
                    if (px_col < 5'd16) begin
                        byte_out  <= cur_pixels[7-(px_col[3:1])] ? cur_fg[15:8] : BLACK[15:8];
                        dat_valid <= 1;
                        state     <= 901; ret_state <= 214;
                    end else begin
                        // Xong 1 hàng, scale 2x dọc: px_row tăng 1, nhưng hàng font chỉ tăng khi px_row lẻ
                        if (px_row < 4'd15) begin
                            px_row <= px_row + 1;
                            state  <= 211;
                        end else begin
                            draw_done <= 1;
                            state     <= 100;
                        end
                    end
                end
                214: begin
                    byte_out  <= cur_pixels[7-(px_col[3:1])] ? cur_fg[7:0] : BLACK[7:0];
                    dat_valid <= 1;
                    px_col    <= px_col + 1;
                    state     <= 901; ret_state <= 213;
                end

                // ============================================================
                // FILL MÀN HÌNH
                // ============================================================
                300: begin
                    byte_out<=8'h2A; cmd_valid<=1; state<=901; ret_state<=301;
                end
                301: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=302; end
                302: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=303; end
                303: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=304; end
                304: begin byte_out<=8'hEF; dat_valid<=1; state<=901; ret_state<=305; end
                305: begin byte_out<=8'h2B; cmd_valid<=1; state<=901; ret_state<=306; end
                306: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=307; end
                307: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=308; end
                308: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=309; end
                309: begin byte_out<=8'hEF; dat_valid<=1; state<=901; ret_state<=310; end
                310: begin
                    byte_out<=8'h2C; cmd_valid<=1; state<=901; ret_state<=311;
                    fill_cnt<=0;
                end
                311: begin
                    if (fill_cnt < 17'd57600) begin // 240*240=57600
                        byte_out  <= req_fill_color[15:8];
                        dat_valid <= 1;
                        state     <= 901; ret_state <= 312;
                    end else begin
                        fill_done <= 1;
                        state     <= 100;
                    end
                end
                312: begin
                    byte_out  <= req_fill_color[7:0];
                    dat_valid <= 1;
                    fill_cnt  <= fill_cnt + 1;
                    state     <= 901; ret_state <= 311;
                end

                default: state <= 100;
            endcase
        end
    end
endmodule