// ============================================================
// Module: top (LCD I2C Test - Hello FPGA)
// ============================================================
module top (
    input  clk,
    input  rst_n,
    output i2c_scl,
    inout  i2c_sda
);

    localparam I2C_ADDR = 7'h27;
    localparam CLK_FREQ = 27_000_000;
    localparam [19:0] HALF = CLK_FREQ / 20_000;
    localparam [19:0] QTR  = CLK_FREQ / 40_000;

    reg sda_oe, scl_oe;
    assign i2c_sda = sda_oe ? 1'b0 : 1'bz;
    assign i2c_scl = scl_oe ? 1'b0 : 1'bz;

    reg [7:0]  i2c_byte;
    reg        i2c_req;
    reg        i2c_done;
    reg [4:0]  iq;
    reg [7:0]  sr;
    reg [3:0]  bit_cnt;
    reg [19:0] cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            iq <= 0; i2c_done <= 0;
            sda_oe <= 0; scl_oe <= 0;
            cnt <= 0; bit_cnt <= 0; sr <= 0;
        end else begin
            i2c_done <= 0;
            case (iq)
                0: begin sda_oe <= 0; scl_oe <= 0;
                    if (i2c_req) begin cnt <= QTR; iq <= 1; end end
                1: if (cnt==0) begin sda_oe<=1; cnt<=QTR; iq<=2; end else cnt<=cnt-1;
                2: if (cnt==0) begin scl_oe<=1; sr<={I2C_ADDR,1'b0}; bit_cnt<=7; cnt<=QTR; iq<=3; end else cnt<=cnt-1;
                3: if (cnt==0) begin sda_oe<=~sr[7]; sr<={sr[6:0],1'b0}; cnt<=HALF; iq<=4; end else cnt<=cnt-1;
                4: if (cnt==0) begin scl_oe<=0; cnt<=HALF; iq<=5; end else cnt<=cnt-1;
                5: if (cnt==0) begin scl_oe<=1; cnt<=QTR;
                    if (bit_cnt==0) iq<=6; else begin bit_cnt<=bit_cnt-1; iq<=3; end
                   end else cnt<=cnt-1;
                6: if (cnt==0) begin sda_oe<=0; cnt<=HALF; iq<=7; end else cnt<=cnt-1;
                7: if (cnt==0) begin scl_oe<=0; cnt<=HALF; iq<=8; end else cnt<=cnt-1;
                8: if (cnt==0) begin scl_oe<=1; sr<=i2c_byte; bit_cnt<=7; cnt<=QTR; iq<=9; end else cnt<=cnt-1;
                9: if (cnt==0) begin sda_oe<=~sr[7]; sr<={sr[6:0],1'b0}; cnt<=HALF; iq<=10; end else cnt<=cnt-1;
                10: if (cnt==0) begin scl_oe<=0; cnt<=HALF; iq<=11; end else cnt<=cnt-1;
                11: if (cnt==0) begin scl_oe<=1; cnt<=QTR;
                    if (bit_cnt==0) iq<=12; else begin bit_cnt<=bit_cnt-1; iq<=9; end
                    end else cnt<=cnt-1;
                12: if (cnt==0) begin sda_oe<=0; cnt<=HALF; iq<=13; end else cnt<=cnt-1;
                13: if (cnt==0) begin scl_oe<=0; cnt<=HALF; iq<=14; end else cnt<=cnt-1;
                14: if (cnt==0) begin scl_oe<=0; sda_oe<=1; cnt<=HALF; iq<=15; end else cnt<=cnt-1;
                15: if (cnt==0) begin sda_oe<=0; cnt<=HALF; iq<=16; end else cnt<=cnt-1;
                16: if (cnt==0) begin i2c_done<=1; iq<=0; end else cnt<=cnt-1;
                default: iq<=0;
            endcase
        end
    end

    function [7:0] pcf;
        input [3:0] nibble;
        input       en;
        input       rs;
        pcf = {nibble, 1'b1, en, 1'b0, rs};
    endfunction

    localparam T_100MS = CLK_FREQ / 10;
    localparam T_10MS  = CLK_FREQ / 100;
    localparam T_5MS   = CLK_FREQ / 200;
    localparam T_2MS   = CLK_FREQ / 500;
    localparam T_1MS   = CLK_FREQ / 1000;
    localparam T_200US = CLK_FREQ / 5000;

    reg [7:0]  state;
    reg [7:0]  ret_state;
    reg [7:0]  byte_ret;
    reg [7:0]  delay_ret;
    reg [3:0]  nibble_data;
    reg        nibble_rs;
    reg [7:0]  lcd_byte;
    reg        lcd_rs;
    reg [31:0] delay_cnt;
    reg [3:0]  char_idx;

    reg [7:0] msg [0:11];
    initial begin
        msg[0]  = 8'h48; msg[1]  = 8'h65; msg[2]  = 8'h6C;
        msg[3]  = 8'h6C; msg[4]  = 8'h6F; msg[5]  = 8'h2C;
        msg[6]  = 8'h20; msg[7]  = 8'h46; msg[8]  = 8'h50;
        msg[9]  = 8'h47; msg[10] = 8'h41; msg[11] = 8'h21;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state<=0; i2c_req<=0; i2c_byte<=0; delay_cnt<=0; char_idx<=0;
        end else begin
            i2c_req <= 0;
            case (state)
                200: begin if (delay_cnt>0) delay_cnt<=delay_cnt-1; else state<=delay_ret; end
                210: begin i2c_byte<=pcf(nibble_data,1'b1,nibble_rs); i2c_req<=1; state<=211; end
                211: if (i2c_done) begin i2c_byte<=pcf(nibble_data,1'b0,nibble_rs); i2c_req<=1; state<=212; end
                212: if (i2c_done) begin delay_cnt<=T_200US; delay_ret<=ret_state; state<=200; end
                220: begin nibble_data<=lcd_byte[7:4]; nibble_rs<=lcd_rs; ret_state<=221; state<=210; end
                221: begin nibble_data<=lcd_byte[3:0]; nibble_rs<=lcd_rs; ret_state<=222; state<=210; end
                222: begin delay_cnt<=T_200US; delay_ret<=byte_ret; state<=200; end

                0:  begin delay_cnt<=T_100MS; delay_ret<=1;  state<=200; end
                1:  begin nibble_data<=4'h3; nibble_rs<=0; ret_state<=2;  state<=210; end
                2:  begin delay_cnt<=T_10MS;  delay_ret<=3;  state<=200; end
                3:  begin nibble_data<=4'h3; nibble_rs<=0; ret_state<=4;  state<=210; end
                4:  begin delay_cnt<=T_2MS;   delay_ret<=5;  state<=200; end
                5:  begin nibble_data<=4'h3; nibble_rs<=0; ret_state<=6;  state<=210; end
                6:  begin delay_cnt<=T_1MS;   delay_ret<=7;  state<=200; end
                7:  begin nibble_data<=4'h2; nibble_rs<=0; ret_state<=8;  state<=210; end
                8:  begin delay_cnt<=T_2MS;   delay_ret<=10; state<=200; end
                10: begin lcd_byte<=8'h28; lcd_rs<=0; byte_ret<=11; state<=220; end
                11: begin delay_cnt<=T_1MS;   delay_ret<=12; state<=200; end
                12: begin lcd_byte<=8'h08; lcd_rs<=0; byte_ret<=13; state<=220; end
                13: begin delay_cnt<=T_1MS;   delay_ret<=14; state<=200; end
                14: begin lcd_byte<=8'h01; lcd_rs<=0; byte_ret<=15; state<=220; end
                15: begin delay_cnt<=T_5MS;   delay_ret<=16; state<=200; end
                16: begin lcd_byte<=8'h06; lcd_rs<=0; byte_ret<=17; state<=220; end
                17: begin delay_cnt<=T_1MS;   delay_ret<=18; state<=200; end
                18: begin lcd_byte<=8'h0C; lcd_rs<=0; byte_ret<=19; state<=220; end
                19: begin delay_cnt<=T_1MS;   delay_ret<=20; state<=200; end
                20: begin lcd_byte<=8'h80; lcd_rs<=0; byte_ret<=21; state<=220; end
                21: begin delay_cnt<=T_1MS;   delay_ret<=22; state<=200; end
                22: begin char_idx<=0; state<=23; end
                23: begin lcd_byte<=msg[char_idx]; lcd_rs<=1; byte_ret<=24; state<=220; end
                24: begin
                    if (char_idx<11) begin char_idx<=char_idx+1; state<=23; end
                    else state<=25;
                end
                25: state<=25;
                default: state<=0;
            endcase
        end
    end

endmodule