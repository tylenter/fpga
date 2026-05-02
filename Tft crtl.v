// ============================================================
// Module: tft_ctrl
// Điều khiển TFT ST7789 240x240
// Hỗ trợ: vẽ ký tự 8x8 (scale 2x = 16x16), fill màu nền
// Interface:
//   draw_req  : pulse để vẽ 1 ký tự
//   draw_char : ký tự ASCII cần vẽ
//   draw_x, draw_y : vị trí pixel trên màn hình
//   draw_fg   : màu chữ RGB565
//   draw_done : pulse khi vẽ xong
//   fill_req  : pulse để fill màn hình màu nền
//   fill_done : pulse khi fill xong
// ============================================================
module tft_ctrl #(
    parameter CLK_FREQ = 27_000_000
)(
    input             clk,
    input             rst_n,
    // TFT SPI
    output            tft_sck,
    output            tft_sda,
    output            tft_res,
    output            tft_dc,
    // Vẽ ký tự
    input             draw_req,
    input      [6:0]  draw_char,
    input      [7:0]  draw_x,
    input      [7:0]  draw_y,
    input      [15:0] draw_fg,
    output reg        draw_done,
    // Fill màn hình
    input             fill_req,
    input      [15:0] fill_color,
    output reg        fill_done,
    // Busy
    output reg        busy
);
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

    // ---- Timing ----
    localparam [19:0] T_RST  = CLK_FREQ / 8;
    localparam [19:0] T_5MS  = CLK_FREQ / 200;

    // ---- Colors ----
    localparam [15:0] BLACK = 16'h0000;

    // ---- State ----
    reg [9:0]  state;
    reg [9:0]  ret_state;
    reg [19:0] delay_cnt;
    reg [16:0] fill_cnt;

    // Draw internals
    reg [7:0]  px_row, px_col;
    reg [7:0]  cur_pixels;
    reg [15:0] cur_fg;
    reg [7:0]  cur_x, cur_y;

    // Latch requests
    reg        do_draw, do_fill;
    reg [6:0]  req_char;
    reg [7:0]  req_x, req_y;
    reg [15:0] req_fg, req_fill_color;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            do_draw<=0; do_fill<=0;
            req_char<=0; req_x<=0; req_y<=0; req_fg<=0; req_fill_color<=0;
        end else begin
            if (draw_req && !busy) begin
                do_draw        <= 1;
                req_char       <= draw_char;
                req_x          <= draw_x;
                req_y          <= draw_y;
                req_fg         <= draw_fg;
            end
            if (fill_req && !busy) begin
                do_fill        <= 1;
                req_fill_color <= fill_color;
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state<=0; cmd_valid<=0; dat_valid<=0; byte_out<=0;
            delay_cnt<=0; busy<=0; draw_done<=0; fill_done<=0;
            fill_cnt<=0; px_row<=0; px_col<=0;
            font_char<=0; font_row<=0; cur_pixels<=0;
        end else begin
            cmd_valid<=0; dat_valid<=0;
            draw_done<=0; fill_done<=0;
            if (state==200) do_draw<=0;
            if (state==300) do_fill<=0;

            case (state)
                // ---- Delay ----
                900: begin
                    if (delay_cnt>0) delay_cnt<=delay_cnt-1;
                    else state<=ret_state;
                end
                // ---- Wait SPI ----
                901: if (spi_done) state<=ret_state;

                // ============================================================
                // INIT
                // ============================================================
                0: begin delay_cnt<=T_RST; ret_state<=1; state<=900; end
                1: begin byte_out<=8'h01; cmd_valid<=1; state<=901; ret_state<=2; end // SWRESET
                2: begin delay_cnt<=T_RST; ret_state<=3; state<=900; end
                3: begin byte_out<=8'h11; cmd_valid<=1; state<=901; ret_state<=4; end // SLPOUT
                4: begin delay_cnt<=T_5MS; ret_state<=5; state<=900; end
                5: begin byte_out<=8'h3A; cmd_valid<=1; state<=901; ret_state<=6; end // COLMOD
                6: begin byte_out<=8'h55; dat_valid<=1; state<=901; ret_state<=7; end // 16-bit
                7: begin byte_out<=8'h36; cmd_valid<=1; state<=901; ret_state<=8; end // MADCTL
                8: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=9; end
                9: begin byte_out<=8'h21; cmd_valid<=1; state<=901; ret_state<=10; end // INVON
                10: begin byte_out<=8'h13; cmd_valid<=1; state<=901; ret_state<=11; end // NORON
                11: begin byte_out<=8'h29; cmd_valid<=1; state<=901; ret_state<=12; end // DISPON
                12: begin delay_cnt<=T_5MS; ret_state<=13; state<=900; end
                // Fill đen lúc init
                13: begin req_fill_color<=BLACK; do_fill<=1; state<=100; end

                // ============================================================
                // IDLE
                // ============================================================
                100: begin
                    busy <= 0;
                    if (do_draw) begin busy<=1; state<=200; end
                    else if (do_fill) begin busy<=1; state<=300; end
                end

                // ============================================================
                // VẼ KÝ TỰ (16x16, scale 2x)
                // ============================================================
                200: begin
                    cur_x  <= req_x;
                    cur_y  <= req_y;
                    cur_fg <= req_fg;
                    // Set CASET
                    byte_out<=8'h2A; cmd_valid<=1; state<=901; ret_state<=201;
                end
                201: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=202; end
                202: begin byte_out<=req_x; dat_valid<=1; state<=901; ret_state<=203; end
                203: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=204; end
                204: begin byte_out<=req_x+15; dat_valid<=1; state<=901; ret_state<=205; end
                // Set RASET
                205: begin byte_out<=8'h2B; cmd_valid<=1; state<=901; ret_state<=206; end
                206: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=207; end
                207: begin byte_out<=req_y; dat_valid<=1; state<=901; ret_state<=208; end
                208: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=209; end
                209: begin byte_out<=req_y+15; dat_valid<=1; state<=901; ret_state<=210; end
                // RAMWR
                210: begin
                    byte_out<=8'h2C; cmd_valid<=1; state<=901; ret_state<=211;
                    font_char <= req_char;
                    px_row <= 0; px_col <= 0;
                end
                // Vẽ từng hàng pixel (scale 2x theo Y: mỗi hàng vẽ 2 lần)
                211: begin
                    font_row <= px_row[2:0];
                    state    <= 212;
                end
                212: begin
                    cur_pixels <= font_px; // latch pixel data
                    px_col     <= 0;
                    state      <= 213;
                end
                // Vẽ 1 hàng (8 pixel x 2 = 16 pixel ngang, 2 lần cao)
                213: begin
                    if (px_col < 16) begin
                        // pixel on/off
                        if (cur_pixels[7-(px_col[3:1])]) begin
                            byte_out <= cur_fg[15:8];
                        end else begin
                            byte_out <= BLACK[15:8];
                        end
                        dat_valid<=1; state<=901; ret_state<=214;
                    end else begin
                        // Xong 1 hàng
                        if (px_row < 15) begin
                            px_row <= px_row + 1;
                            state  <= 211;
                        end else begin
                            draw_done <= 1;
                            state     <= 100;
                        end
                    end
                end
                214: begin
                    if (cur_pixels[7-(px_col[3:1])]) begin
                        byte_out <= cur_fg[7:0];
                    end else begin
                        byte_out <= BLACK[7:0];
                    end
                    dat_valid<=1; state<=901; ret_state<=215;
                    px_col <= px_col + 1;
                end
                215: state <= 213;

                // ============================================================
                // FILL MÀN HÌNH
                // ============================================================
                300: begin
                    // CASET 0-239
                    byte_out<=8'h2A; cmd_valid<=1; state<=901; ret_state<=301;
                end
                301: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=302; end
                302: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=303; end
                303: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=304; end
                304: begin byte_out<=8'hEF; dat_valid<=1; state<=901; ret_state<=305; end
                // RASET 0-239
                305: begin byte_out<=8'h2B; cmd_valid<=1; state<=901; ret_state<=306; end
                306: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=307; end
                307: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=308; end
                308: begin byte_out<=8'h00; dat_valid<=1; state<=901; ret_state<=309; end
                309: begin byte_out<=8'hEF; dat_valid<=1; state<=901; ret_state<=310; end
                // RAMWR
                310: begin
                    byte_out<=8'h2C; cmd_valid<=1; state<=901; ret_state<=311;
                    fill_cnt <= 0;
                end
                311: begin
                    if (fill_cnt < 240*240) begin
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