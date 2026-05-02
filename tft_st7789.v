// ============================================================
// Module: tft_st7789 (V4 - Fix latch delay + dao toa do Y)
// MADCTL = 0x48 (chieu hien tai dung trai-phai)
// Dao toa do Y trong code: y_moi = 239 - y_cu - (8*scale)
// ============================================================
module tft_st7789 #(
    parameter CLK_FREQ = 27_000_000
)(
    input        clk,
    input        rst_n,
    input [31:0] alu_result,
    input        alu_zero,
    input        alu_ovf,
    input [ 4:0] alu_op,
    input [31:0] A_in,
    input [31:0] B_in,
    input        start_display,
    output       tft_sck,
    output       tft_mosi,
    output reg   tft_dc,
    output reg   tft_res,
    output       busy
);

    localparam T_120MS = CLK_FREQ / 1000 * 120;
    localparam T_10MS  = CLK_FREQ / 1000 * 10;

    localparam [15:0] C_BLACK  = 16'h0000;
    localparam [15:0] C_WHITE  = 16'hFFFF;
    localparam [15:0] C_YELLOW = 16'hFFE0;
    localparam [15:0] C_CYAN   = 16'h07FF;
    localparam [15:0] C_RED    = 16'hF800;
    localparam [15:0] C_GREEN  = 16'h07E0;
    localparam [15:0] C_GRAY   = 16'h8410;
    localparam [15:0] C_DKBLUE = 16'h000F;

    // MADCTL: 0x48 = MX + BGR (chieu hien tai dung trai-phai)
    localparam [7:0] MADCTL = 8'h48;

    localparam SPI_HALF = 4;

    reg spi_sck_r;
    reg spi_mosi_r;
    assign tft_sck  = spi_sck_r;
    assign tft_mosi = spi_mosi_r;

    reg [7:0] spi_byte;
    reg       spi_start;
    reg       spi_done;
    reg [3:0] ss;
    reg [2:0] sb;
    reg [3:0] sc;
    reg [7:0] sr;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ss<=0; spi_done<=0; spi_sck_r<=1; spi_mosi_r<=0;
            sb<=0; sc<=0; sr<=0;
        end else begin
            spi_done <= 0;
            case (ss)
                0: if (spi_start) begin
                    sr<=spi_byte; sb<=7; sc<=0; spi_sck_r<=1; ss<=1;
                end
                1: begin
                    if (sc < SPI_HALF) sc <= sc+1;
                    else begin sc<=0; spi_sck_r<=0; spi_mosi_r<=sr[7]; sr<={sr[6:0],1'b0}; ss<=2; end
                end
                2: begin
                    if (sc < SPI_HALF) sc <= sc+1;
                    else begin
                        sc<=0; spi_sck_r<=1;
                        if (sb==0) ss<=3;
                        else begin sb<=sb-3'd1; ss<=1; end
                    end
                end
                3: begin spi_done<=1; ss<=0; end
                default: ss<=0;
            endcase
        end
    end

    function [7:0] h2a;
        input [3:0] h;
        h2a = (h<10) ? (h+8'h30) : (h+8'h37);
    endfunction

    function [63:0] font8;
        input [7:0] ch;
        case (ch)
            " ": font8 = 64'h0000000000000000;
            "0": font8 = 64'h3C666E7676663C00;
            "1": font8 = 64'h0C1C0C0C0C0C3F00;
            "2": font8 = 64'h3C660C1830607E00;
            "3": font8 = 64'h3C660C060C663C00;
            "4": font8 = 64'h060E1E667F060600;
            "5": font8 = 64'h7E607C0606663C00;
            "6": font8 = 64'h1C30607C66663C00;
            "7": font8 = 64'h7E660C1818181800;
            "8": font8 = 64'h3C66663C66663C00;
            "9": font8 = 64'h3C66667E06663C00;
            "A": font8 = 64'h18183C6666FF6600;
            "B": font8 = 64'h7C66667C66667C00;
            "C": font8 = 64'h3C66606060663C00;
            "D": font8 = 64'h786C6666666C7800;
            "E": font8 = 64'h7E60607C60607E00;
            "F": font8 = 64'h7E60607C60606000;
            "G": font8 = 64'h3C66606E66663C00;
            "H": font8 = 64'h6666667E66666600;
            "I": font8 = 64'h3C18181818183C00;
            "L": font8 = 64'h6060606060607E00;
            "M": font8 = 64'h63777F6B63636300;
            "O": font8 = 64'h3C66666666663C00;
            "P": font8 = 64'h7C66667C60606000;
            "R": font8 = 64'h7C66667C6C666600;
            "S": font8 = 64'h3C66603C06663C00;
            "T": font8 = 64'h7E18181818181800;
            "U": font8 = 64'h6666666666663C00;
            "V": font8 = 64'h6666666666241800;
            "X": font8 = 64'h6666663C3C666600;
            "Z": font8 = 64'h7E060C1830607E00;
            "a": font8 = 64'h00003C063E663B00;
            "p": font8 = 64'h00006C7666667C60;
            "x": font8 = 64'h0000663C183C6600;
            "=": font8 = 64'h00007E00007E0000;
            "-": font8 = 64'h000000007E000000;
            "+": font8 = 64'h00001818FF181800;
            "/": font8 = 64'h0002060C18306000;
            "%": font8 = 64'h6062060C18464600;
            "&": font8 = 64'h3C663C3867663F00;
            "|": font8 = 64'h1818181818181800;
            "^": font8 = 64'h183C660000000000;
            "<": font8 = 64'h060C183018060000;
            ">": font8 = 64'h6030180C18306000;
            "*": font8 = 64'h0066243C24660000;
            ":": font8 = 64'h0018180000181800;
            default: font8 = 64'h0000000000000000;
        endcase
    endfunction

    // ============================================================
    // Latch ALU inputs - FIX: delay 1 cycle de du lieu on dinh
    // ============================================================
    reg [31:0] r_result, r_A, r_B;
    reg        r_zero, r_ovf;
    reg [ 4:0] r_op;
    reg        start_d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            start_d  <= 0;
            r_result <= 0; r_A <= 0; r_B <= 0;
            r_zero   <= 0; r_ovf <= 0; r_op <= 0;
        end else begin
            start_d <= start_display;   // delay 1 cycle
            if (start_d) begin          // latch sau 1 cycle -> du lieu on dinh
                r_result <= alu_result;
                r_A      <= A_in;
                r_B      <= B_in;
                r_zero   <= alu_zero;
                r_ovf    <= alu_ovf;
                r_op     <= alu_op;
            end
        end
    end

    reg [7:0] op_ch [0:5];
    always @(*) begin
        case (r_op)
            5'd0:  begin op_ch[0]="A"; op_ch[1]="D"; op_ch[2]="D"; op_ch[3]=" "; op_ch[4]=" "; op_ch[5]=" "; end
            5'd1:  begin op_ch[0]="S"; op_ch[1]="U"; op_ch[2]="B"; op_ch[3]=" "; op_ch[4]=" "; op_ch[5]=" "; end
            5'd2:  begin op_ch[0]="A"; op_ch[1]="N"; op_ch[2]="D"; op_ch[3]=" "; op_ch[4]=" "; op_ch[5]=" "; end
            5'd3:  begin op_ch[0]="O"; op_ch[1]="R"; op_ch[2]=" "; op_ch[3]=" "; op_ch[4]=" "; op_ch[5]=" "; end
            5'd4:  begin op_ch[0]="X"; op_ch[1]="O"; op_ch[2]="R"; op_ch[3]=" "; op_ch[4]=" "; op_ch[5]=" "; end
            5'd5:  begin op_ch[0]="S"; op_ch[1]="L"; op_ch[2]="L"; op_ch[3]=" "; op_ch[4]=" "; op_ch[5]=" "; end
            5'd6:  begin op_ch[0]="S"; op_ch[1]="R"; op_ch[2]="L"; op_ch[3]=" "; op_ch[4]=" "; op_ch[5]=" "; end
            5'd7:  begin op_ch[0]="S"; op_ch[1]="R"; op_ch[2]="A"; op_ch[3]=" "; op_ch[4]=" "; op_ch[5]=" "; end
            5'd8:  begin op_ch[0]="S"; op_ch[1]="L"; op_ch[2]="T"; op_ch[3]=" "; op_ch[4]=" "; op_ch[5]=" "; end
            5'd9:  begin op_ch[0]="S"; op_ch[1]="L"; op_ch[2]="T"; op_ch[3]="U"; op_ch[4]=" "; op_ch[5]=" "; end
            5'd10: begin op_ch[0]="M"; op_ch[1]="U"; op_ch[2]="L"; op_ch[3]=" "; op_ch[4]=" "; op_ch[5]=" "; end
            5'd11: begin op_ch[0]="M"; op_ch[1]="U"; op_ch[2]="L"; op_ch[3]="H"; op_ch[4]="U"; op_ch[5]=" "; end
            5'd12: begin op_ch[0]="D"; op_ch[1]="I"; op_ch[2]="V"; op_ch[3]=" "; op_ch[4]=" "; op_ch[5]=" "; end
            5'd13: begin op_ch[0]="D"; op_ch[1]="I"; op_ch[2]="V"; op_ch[3]="U"; op_ch[4]=" "; op_ch[5]=" "; end
            5'd14: begin op_ch[0]="R"; op_ch[1]="E"; op_ch[2]="M"; op_ch[3]=" "; op_ch[4]=" "; op_ch[5]=" "; end
            5'd15: begin op_ch[0]="R"; op_ch[1]="E"; op_ch[2]="M"; op_ch[3]="U"; op_ch[4]=" "; op_ch[5]=" "; end
            default: begin op_ch[0]="?"; op_ch[1]="?"; op_ch[2]="?"; op_ch[3]=" "; op_ch[4]=" "; op_ch[5]=" "; end
        endcase
    end

    // ============================================================
    // Ham tinh toa do Y dao nguoc
    // scale=2, font=8px -> chieu cao 1 dong = 8*2 = 16px
    // y_flip = 239 - y - 16 (cho dong chu)
    // y_flip = 239 - y - h  (cho hinh chu nhat)
    // ============================================================
    // Toa do goc (chieu cu):      Toa do dao (chieu moi):
    // Title bar : y=0..19         -> y=220..239
    // Row A     : y=24, h=16      -> y=199..214  -> t_y=199
    // Row B     : y=44, h=16      -> y=179..194  -> t_y=179
    // Row Op    : y=64, h=16      -> y=159..174  -> t_y=159
    // Separator : y=84..87        -> y=152..155
    // Row R     : y=92, h=16      -> y=131..146  -> t_y=131
    // Row Z/OVF : y=116, h=16     -> y=107..122  -> t_y=107

    reg [9:0]  state;
    reg [31:0] dly;
    reg [9:0]  dly_ret;
    reg [7:0]  s_byte;
    reg        s_dc;
    reg [9:0]  s_ret;
    reg [31:0] f_cnt;
    reg [15:0] f_col;
    reg [9:0]  f_ret;
    reg [15:0] w_x0, w_y0, w_x1, w_y1;
    reg [9:0]  w_ret;
    reg [7:0]  t_buf [0:19];
    reg [4:0]  t_len;
    reg [15:0] t_x, t_y;
    reg [15:0] t_fg, t_bg;
    reg [1:0]  t_scale;
    reg [9:0]  t_ret;
    reg [4:0]  ci;
    reg [63:0] cf;
    reg [2:0]  crow;
    reg [2:0]  ccol;
    reg [1:0]  csr;
    reg [1:0]  csc;
    reg [15:0] cpx;
    reg r_busy;
    assign busy = r_busy;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state<=0; r_busy<=1;
            tft_res<=0; tft_dc<=0;
            spi_start<=0; dly<=0;
        end else begin
            spi_start<=0;
            case (state)
                800: if (dly>0) dly<=dly-1; else state<=dly_ret;
                900: begin tft_dc<=s_dc; spi_byte<=s_byte; spi_start<=1; state<=901; end
                901: if (spi_done) state<=s_ret;
                910: begin s_byte<=8'h2A; s_dc<=0; s_ret<=911; state<=900; end
                911: begin s_byte<=w_x0[15:8]; s_dc<=1; s_ret<=912; state<=900; end
                912: begin s_byte<=w_x0[7:0];  s_dc<=1; s_ret<=913; state<=900; end
                913: begin s_byte<=w_x1[15:8]; s_dc<=1; s_ret<=914; state<=900; end
                914: begin s_byte<=w_x1[7:0];  s_dc<=1; s_ret<=915; state<=900; end
                915: begin s_byte<=8'h2B; s_dc<=0; s_ret<=916; state<=900; end
                916: begin s_byte<=w_y0[15:8]; s_dc<=1; s_ret<=917; state<=900; end
                917: begin s_byte<=w_y0[7:0];  s_dc<=1; s_ret<=918; state<=900; end
                918: begin s_byte<=w_y1[15:8]; s_dc<=1; s_ret<=919; state<=900; end
                919: begin s_byte<=w_y1[7:0];  s_dc<=1; s_ret<=w_ret; state<=900; end
                920: begin s_byte<=8'h2C; s_dc<=0; s_ret<=921; state<=900; end
                921: begin s_byte<=f_col[15:8]; s_dc<=1; s_ret<=922; state<=900; end
                922: begin
                    s_byte<=f_col[7:0]; s_dc<=1;
                    s_ret <= (f_cnt>1) ? 923 : f_ret;
                    state<=900;
                end
                923: begin f_cnt<=f_cnt-1; s_byte<=f_col[15:8]; s_dc<=1; s_ret<=922; state<=900; end
                930: begin ci<=0; state<=931; end
                931: begin cf<=font8(t_buf[ci]); crow<=0; state<=932; end
                932: begin
                    w_x0 <= t_x + ci*(8*{14'd0,t_scale});
                    w_x1 <= t_x + ci*(8*{14'd0,t_scale}) + 8*{14'd0,t_scale} - 16'd1;
                    w_y0 <= t_y + {13'd0,crow}*{13'd0,t_scale};
                    w_y1 <= t_y + {13'd0,crow}*{13'd0,t_scale} + {14'd0,t_scale} - 16'd1;
                    w_ret<=933; state<=910;
                end
                933: begin s_byte<=8'h2C; s_dc<=0; s_ret<=934; state<=900; end
                934: begin ccol<=7; csc<=0; state<=935; end
                935: begin
                    cpx <= cf[{crow,ccol}] ? t_fg : t_bg;
                    s_byte<=cpx[15:8]; s_dc<=1; s_ret<=936; state<=900;
                end
                936: begin s_byte<=cpx[7:0]; s_dc<=1; s_ret<=937; state<=900; end
                937: begin
                    if (csc < t_scale-2'd1) begin csc<=csc+2'd1; state<=935; end
                    else begin
                        csc<=0;
                        if (ccol>0) begin ccol<=ccol-3'd1; state<=935; end
                        else begin
                            if (crow<7) begin crow<=crow+3'd1; state<=932; end
                            else begin
                                if (ci < t_len-5'd1) begin ci<=ci+5'd1; state<=931; end
                                else state<=t_ret;
                            end
                        end
                    end
                end

                // ---- INIT ----
                0:  begin tft_res<=0; dly<=T_10MS;  dly_ret<=1;  state<=800; end
                1:  begin tft_res<=1; dly<=T_120MS; dly_ret<=2;  state<=800; end
                2:  begin s_byte<=8'h01; s_dc<=0; s_ret<=3;  state<=900; end
                3:  begin dly<=T_120MS; dly_ret<=4; state<=800; end
                4:  begin s_byte<=8'h11; s_dc<=0; s_ret<=5;  state<=900; end
                5:  begin dly<=T_120MS; dly_ret<=6; state<=800; end
                6:  begin s_byte<=8'h3A; s_dc<=0; s_ret<=7;  state<=900; end
                7:  begin s_byte<=8'h55; s_dc<=1; s_ret<=8;  state<=900; end
                8:  begin s_byte<=8'h36; s_dc<=0; s_ret<=9;  state<=900; end
                9:  begin s_byte<=MADCTL; s_dc<=1; s_ret<=10; state<=900; end
                10: begin s_byte<=8'h21; s_dc<=0; s_ret<=11; state<=900; end
                11: begin dly<=T_10MS;  dly_ret<=12; state<=800; end
                12: begin s_byte<=8'h13; s_dc<=0; s_ret<=13; state<=900; end
                13: begin dly<=T_10MS;  dly_ret<=14; state<=800; end
                14: begin s_byte<=8'h29; s_dc<=0; s_ret<=15; state<=900; end
                15: begin dly<=T_10MS;  dly_ret<=16; state<=800; end
                16: begin w_x0<=0; w_x1<=239; w_y0<=0; w_y1<=239; w_ret<=17; state<=910; end
                17: begin f_cnt<=240*240; f_col<=C_DKBLUE; f_ret<=20; state<=920; end

                // ---- IDLE ----
                20: begin
                    r_busy<=0;
                    if (start_display) begin r_busy<=1; state<=30; end
                end

                // ---- DRAW - toa do Y da dao nguoc ----
                // Clear vung noi dung (y=107..239)
                30: begin w_x0<=0; w_x1<=239; w_y0<=107; w_y1<=239; w_ret<=31; state<=910; end
                31: begin f_cnt<=240*133; f_col<=C_DKBLUE; f_ret<=40; state<=920; end

                // Title bar: y=220..239
                40: begin w_x0<=0; w_x1<=239; w_y0<=220; w_y1<=239; w_ret<=41; state<=910; end
                41: begin f_cnt<=240*20; f_col<=C_YELLOW; f_ret<=42; state<=920; end
                42: begin
                    t_buf[0]<=" "; t_buf[1]<="A"; t_buf[2]<="L"; t_buf[3]<="U";
                    t_buf[4]<=" "; t_buf[5]<="C"; t_buf[6]<="A"; t_buf[7]<="L";
                    t_buf[8]<="C";
                    t_len<=9; t_x<=4; t_y<=222;
                    t_fg<=C_BLACK; t_bg<=C_YELLOW; t_scale<=2; t_ret<=50; state<=930;
                end

                // Row A: t_y=199
                50: begin
                    t_buf[0]<="A"; t_buf[1]<=" "; t_buf[2]<="="; t_buf[3]<=" ";
                    t_buf[4]<="0"; t_buf[5]<="x";
                    t_buf[6]<=h2a(r_A[31:28]); t_buf[7]<=h2a(r_A[27:24]);
                    t_buf[8]<=h2a(r_A[23:20]); t_buf[9]<=h2a(r_A[19:16]);
                    t_buf[10]<=h2a(r_A[15:12]); t_buf[11]<=h2a(r_A[11:8]);
                    t_buf[12]<=h2a(r_A[7:4]);   t_buf[13]<=h2a(r_A[3:0]);
                    t_len<=14; t_x<=4; t_y<=199;
                    t_fg<=C_CYAN; t_bg<=C_DKBLUE; t_scale<=2; t_ret<=60; state<=930;
                end

                // Row B: t_y=179
                60: begin
                    t_buf[0]<="B"; t_buf[1]<=" "; t_buf[2]<="="; t_buf[3]<=" ";
                    t_buf[4]<="0"; t_buf[5]<="x";
                    t_buf[6]<=h2a(r_B[31:28]); t_buf[7]<=h2a(r_B[27:24]);
                    t_buf[8]<=h2a(r_B[23:20]); t_buf[9]<=h2a(r_B[19:16]);
                    t_buf[10]<=h2a(r_B[15:12]); t_buf[11]<=h2a(r_B[11:8]);
                    t_buf[12]<=h2a(r_B[7:4]);   t_buf[13]<=h2a(r_B[3:0]);
                    t_len<=14; t_x<=4; t_y<=179;
                    t_fg<=C_CYAN; t_bg<=C_DKBLUE; t_scale<=2; t_ret<=70; state<=930;
                end

                // Row Op: t_y=159
                70: begin
                    t_buf[0]<="O"; t_buf[1]<="p"; t_buf[2]<="="; t_buf[3]<=" ";
                    t_buf[4]<=op_ch[0]; t_buf[5]<=op_ch[1];
                    t_buf[6]<=op_ch[2]; t_buf[7]<=op_ch[3];
                    t_buf[8]<=op_ch[4]; t_buf[9]<=op_ch[5];
                    t_len<=10; t_x<=4; t_y<=159;
                    t_fg<=C_WHITE; t_bg<=C_DKBLUE; t_scale<=2; t_ret<=80; state<=930;
                end

                // Separator: y=152..155
                80: begin w_x0<=0; w_x1<=239; w_y0<=152; w_y1<=155; w_ret<=81; state<=910; end
                81: begin f_cnt<=240*4; f_col<=C_GRAY; f_ret<=90; state<=920; end

                // Row Result: t_y=131
                90: begin
                    t_buf[0]<="R"; t_buf[1]<=" "; t_buf[2]<="="; t_buf[3]<=" ";
                    t_buf[4]<="0"; t_buf[5]<="x";
                    t_buf[6]<=h2a(r_result[31:28]); t_buf[7]<=h2a(r_result[27:24]);
                    t_buf[8]<=h2a(r_result[23:20]); t_buf[9]<=h2a(r_result[19:16]);
                    t_buf[10]<=h2a(r_result[15:12]); t_buf[11]<=h2a(r_result[11:8]);
                    t_buf[12]<=h2a(r_result[7:4]);   t_buf[13]<=h2a(r_result[3:0]);
                    t_len<=14; t_x<=4; t_y<=131;
                    t_fg<=r_ovf ? C_RED : C_GREEN;
                    t_bg<=C_DKBLUE; t_scale<=2; t_ret<=100; state<=930;
                end

                // Row Zero/OVF: t_y=107
                100: begin
                    t_buf[0]<="Z"; t_buf[1]<="="; t_buf[2]<=(r_zero ? 8'd49 : 8'd48);
                    t_buf[3]<=" "; t_buf[4]<=" ";
                    t_buf[5]<="O"; t_buf[6]<="V"; t_buf[7]<="F";
                    t_buf[8]<="="; t_buf[9]<=(r_ovf ? 8'd49 : 8'd48);
                    t_len<=10; t_x<=4; t_y<=107;
                    t_fg<=C_WHITE; t_bg<=C_DKBLUE; t_scale<=2; t_ret<=20; state<=930;
                end

                default: state<=20;
            endcase
        end
    end

endmodule