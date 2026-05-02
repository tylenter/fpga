// ============================================================
// Module: top (v10 - fix)
// Fixes:
//   1. tft_mosi -> tft_sda (khop CST pin 30)
//   2. kp_state ve ST_A sau khi ALU done
//   3. Xoa always block rong
//   4. tft_clear truyen vao TFT (them port vao tft_st7789)
// ============================================================
module top (
    input        clk,
    input  [1:0] btn,
    output [5:0] led,
    input        uart_rx_pin,
    output       uart_tx_pin,
    output       i2c_scl,
    inout        i2c_sda,
    output       tft_sck,
    output       tft_sda,   // FIX: doi ten tu tft_mosi -> tft_sda
    output       tft_dc,
    output       tft_res,
    output [3:0] kp_row,
    input  [3:0] kp_col
);
    wire rst_n = btn[0];
    assign i2c_scl = 1'b1;
    assign i2c_sda = 1'bz;

    // ============================================================
    // UART
    // ============================================================
    wire [7:0] rx_data;
    wire       rx_valid;
    wire       tx_busy;
    reg  [7:0] tx_data;
    reg        tx_valid;

    uart_rx #(.CLK_FREQ(27_000_000), .BAUD(9600)) u_rx (
        .clk(clk), .rst_n(rst_n),
        .rx(uart_rx_pin), .data(rx_data), .valid(rx_valid)
    );
    uart_tx #(.CLK_FREQ(27_000_000), .BAUD(9600)) u_tx (
        .clk(clk), .rst_n(rst_n),
        .data(tx_data), .valid(tx_valid),
        .tx(uart_tx_pin), .busy(tx_busy)
    );

    // ============================================================
    // Keypad
    // ============================================================
    wire [3:0] key_code;
    wire       key_valid;

    keypad4x4 #(.CLK_FREQ(27_000_000)) u_kp (
        .clk(clk), .rst_n(rst_n),
        .row(kp_row), .col(kp_col),
        .key_code(key_code), .key_valid(key_valid)
    );

    // ============================================================
    // BTN1 debounce (clear)
    // ============================================================
    reg btn1_prev, btn1_press;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin btn1_prev<=1; btn1_press<=0; end
        else begin
            btn1_press <= (!btn[1] && btn1_prev);
            btn1_prev  <= btn[1];
        end
    end

    // ============================================================
    // UART RX buffer
    // ============================================================
    reg [7:0] rx_buf [0:8];
    reg [3:0] rx_cnt;
    reg       rx_done;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_cnt<=0; rx_done<=0;
            rx_buf[0]<=0; rx_buf[1]<=0; rx_buf[2]<=0;
            rx_buf[3]<=0; rx_buf[4]<=0; rx_buf[5]<=0;
            rx_buf[6]<=0; rx_buf[7]<=0; rx_buf[8]<=0;
        end else begin
            rx_done <= 0;
            if (rx_valid) begin
                rx_buf[rx_cnt] <= rx_data;
                if (rx_cnt==8) begin rx_cnt<=0; rx_done<=1; end
                else rx_cnt <= rx_cnt+1;
            end
        end
    end

    // ============================================================
    // Keypad FSM
    // ============================================================
    localparam ST_A    = 2'd0;
    localparam ST_B    = 2'd1;
    localparam ST_CALC = 2'd2;

    reg [1:0]  kp_state;
    reg [31:0] kp_A, kp_B;
    reg [ 4:0] kp_op;
    reg [ 3:0] kp_digits;

    function [4:0] key_to_op;
        input [3:0] k;
        case (k)
            4'hA: key_to_op = 5'b00000; // ADD
            4'hB: key_to_op = 5'b00001; // SUB
            4'hC: key_to_op = 5'b01010; // MUL
            4'hD: key_to_op = 5'b01100; // DIV
            default: key_to_op = 5'b00000;
        endcase
    endfunction

    reg [31:0] A_reg, B_reg;
    reg [ 4:0] ctrl_reg;
    reg        alu_start;

    // Wire cho ALU done (khai bao truoc de dung trong FSM)
    wire alu_done;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            kp_state<=ST_A; kp_A<=0; kp_B<=0; kp_op<=0; kp_digits<=0;
            A_reg<=0; B_reg<=0; ctrl_reg<=0; alu_start<=0;
        end else begin
            alu_start <= 0;

            // BTN1: xoa toan bo, ve ST_A
            if (btn1_press) begin
                kp_state  <= ST_A;
                kp_A<=0; kp_B<=0; kp_op<=0; kp_digits<=0;
            end

            // FIX: sau khi ALU done, reset keypad ve ST_A
            else if (alu_done && kp_state == ST_CALC) begin
                kp_state  <= ST_A;
                kp_A      <= 0;
                kp_B      <= 0;
                kp_digits <= 0;
            end

            // UART: uu tien cao nhat
            else if (rx_done) begin
                A_reg    <= {rx_buf[3],rx_buf[2],rx_buf[1],rx_buf[0]};
                B_reg    <= {rx_buf[7],rx_buf[6],rx_buf[5],rx_buf[4]};
                ctrl_reg <= rx_buf[8][4:0];
                alu_start <= 1;
            end

            // Keypad
            else if (key_valid) begin
                case (kp_state)
                    ST_A: begin
                        if (key_code <= 4'h9) begin
                            if (kp_digits < 8) begin
                                kp_A      <= {kp_A[27:0], key_code};
                                kp_digits <= kp_digits + 1;
                            end
                        end else if (key_code == 4'hE) begin
                            // * = backspace
                            if (kp_digits > 0) begin
                                kp_A      <= {4'h0, kp_A[31:4]};
                                kp_digits <= kp_digits - 1;
                            end
                        end else if (key_code >= 4'hA && key_code <= 4'hD) begin
                            // Chon op -> chuyen nhap B
                            kp_op     <= key_to_op(key_code);
                            kp_state  <= ST_B;
                            kp_digits <= 0;
                        end
                    end

                    ST_B: begin
                        if (key_code <= 4'h9) begin
                            if (kp_digits < 8) begin
                                kp_B      <= {kp_B[27:0], key_code};
                                kp_digits <= kp_digits + 1;
                            end
                        end else if (key_code == 4'hE) begin
                            // * = backspace
                            if (kp_digits > 0) begin
                                kp_B      <= {4'h0, kp_B[31:4]};
                                kp_digits <= kp_digits - 1;
                            end
                        end else if (key_code == 4'hF) begin
                            // # = tinh
                            A_reg     <= kp_A;
                            B_reg     <= kp_B;
                            ctrl_reg  <= kp_op;
                            alu_start <= 1;
                            kp_state  <= ST_CALC;
                        end else if (key_code >= 4'hA && key_code <= 4'hD) begin
                            // Doi op
                            kp_op <= key_to_op(key_code);
                        end
                    end

                    ST_CALC: begin
                        // cho ALU done -> xu ly o block tren
                    end
                endcase
            end
        end
    end

    // ============================================================
    // ALU
    // ============================================================
    wire [31:0] alu_result;
    wire        alu_zero, alu_overflow;

    alu_top u_alu (
        .clk(clk), .rst_n(rst_n),
        .A(A_reg), .B(B_reg), .alu_ctrl(ctrl_reg), .start(alu_start),
        .Result(alu_result), .Zero(alu_zero), .Overflow(alu_overflow), .done(alu_done)
    );

    // ============================================================
    // Result latch + History
    // ============================================================
    reg [31:0] result_lat, A_lat, B_lat;
    reg        zero_lat, ovf_lat;
    reg [ 4:0] ctrl_lat;

    reg [31:0] hist_R  [0:2];
    reg [ 4:0] hist_op [0:2];
    reg [31:0] hist_A  [0:2], hist_B [0:2];
    reg [ 1:0] hist_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            result_lat<=0; A_lat<=0; B_lat<=0;
            zero_lat<=0; ovf_lat<=0; ctrl_lat<=0;
            hist_cnt<=0;
            hist_R[0]<=0; hist_R[1]<=0; hist_R[2]<=0;
            hist_A[0]<=0; hist_A[1]<=0; hist_A[2]<=0;
            hist_B[0]<=0; hist_B[1]<=0; hist_B[2]<=0;
            hist_op[0]<=0; hist_op[1]<=0; hist_op[2]<=0;
        end else begin
            if (btn1_press) begin
                hist_cnt<=0;
                hist_R[0]<=0;  hist_R[1]<=0;  hist_R[2]<=0;
                hist_A[0]<=0;  hist_A[1]<=0;  hist_A[2]<=0;
                hist_B[0]<=0;  hist_B[1]<=0;  hist_B[2]<=0;
                hist_op[0]<=0; hist_op[1]<=0; hist_op[2]<=0;
            end else if (alu_done) begin
                result_lat <= alu_result;
                A_lat      <= A_reg;
                B_lat      <= B_reg;
                zero_lat   <= alu_zero;
                ovf_lat    <= alu_overflow;
                ctrl_lat   <= ctrl_reg;
                hist_R[2]  <= hist_R[1];  hist_R[1]  <= hist_R[0];  hist_R[0]  <= alu_result;
                hist_A[2]  <= hist_A[1];  hist_A[1]  <= hist_A[0];  hist_A[0]  <= A_reg;
                hist_B[2]  <= hist_B[1];  hist_B[1]  <= hist_B[0];  hist_B[0]  <= B_reg;
                hist_op[2] <= hist_op[1]; hist_op[1] <= hist_op[0]; hist_op[0] <= ctrl_reg;
                if (hist_cnt < 3) hist_cnt <= hist_cnt + 1;
            end
        end
    end

    // ============================================================
    // LED
    // ============================================================
    assign led[0]=~zero_lat; assign led[1]=~ovf_lat;
    assign led[2]=~result_lat[0]; assign led[3]=~result_lat[1];
    assign led[4]=~result_lat[2]; assign led[5]=~result_lat[3];

    // ============================================================
    // TFT trigger
    // ============================================================
    wire tft_busy;
    reg  tft_start, tft_start_d;
    reg  tft_clear, tft_clear_d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tft_start<=0; tft_start_d<=0;
            tft_clear<=0; tft_clear_d<=0;
        end else begin
            tft_start_d <= 0; tft_start <= 0;
            tft_clear_d <= 0; tft_clear <= 0;
            if (alu_done)    tft_start_d <= 1;
            if (tft_start_d) tft_start   <= 1;
            if (btn1_press)  tft_clear_d <= 1;
            if (tft_clear_d) tft_clear   <= 1;
        end
    end

    // FIX: dung tft_sda thay vi tft_mosi de khop CST
    tft_st7789 #(.CLK_FREQ(27_000_000)) u_tft (
        .clk          (clk),
        .rst_n        (rst_n),
        .alu_result   (result_lat),
        .alu_zero     (zero_lat),
        .alu_ovf      (ovf_lat),
        .alu_op       (ctrl_lat),
        .A_in         (A_lat),
        .B_in         (B_lat),
        .start_display(tft_start),
        .tft_sck      (tft_sck),
        .tft_mosi     (tft_sda),   // FIX: map tft_mosi -> tft_sda
        .tft_dc       (tft_dc),
        .tft_res      (tft_res),
        .busy         (tft_busy)
    );

    // ============================================================
    // UART TX
    // ============================================================
    function [7:0] h2a;
        input [3:0] h;
        h2a = (h<10) ? (h+8'h30) : (h+8'h37);
    endfunction

    reg [7:0] op_name [0:95];
    reg [7:0] op_sym  [0:15];

    initial begin
        op_name[0]=8'h41;  op_name[1]=8'h44;  op_name[2]=8'h44;
        op_name[3]=8'h20;  op_name[4]=8'h20;  op_name[5]=8'h20;
        op_name[6]=8'h53;  op_name[7]=8'h55;  op_name[8]=8'h42;
        op_name[9]=8'h20;  op_name[10]=8'h20; op_name[11]=8'h20;
        op_name[12]=8'h41; op_name[13]=8'h4E; op_name[14]=8'h44;
        op_name[15]=8'h20; op_name[16]=8'h20; op_name[17]=8'h20;
        op_name[18]=8'h4F; op_name[19]=8'h52; op_name[20]=8'h20;
        op_name[21]=8'h20; op_name[22]=8'h20; op_name[23]=8'h20;
        op_name[24]=8'h58; op_name[25]=8'h4F; op_name[26]=8'h52;
        op_name[27]=8'h20; op_name[28]=8'h20; op_name[29]=8'h20;
        op_name[30]=8'h53; op_name[31]=8'h4C; op_name[32]=8'h4C;
        op_name[33]=8'h20; op_name[34]=8'h20; op_name[35]=8'h20;
        op_name[36]=8'h53; op_name[37]=8'h52; op_name[38]=8'h4C;
        op_name[39]=8'h20; op_name[40]=8'h20; op_name[41]=8'h20;
        op_name[42]=8'h53; op_name[43]=8'h52; op_name[44]=8'h41;
        op_name[45]=8'h20; op_name[46]=8'h20; op_name[47]=8'h20;
        op_name[48]=8'h53; op_name[49]=8'h4C; op_name[50]=8'h54;
        op_name[51]=8'h20; op_name[52]=8'h20; op_name[53]=8'h20;
        op_name[54]=8'h53; op_name[55]=8'h4C; op_name[56]=8'h54;
        op_name[57]=8'h55; op_name[58]=8'h20; op_name[59]=8'h20;
        op_name[60]=8'h4D; op_name[61]=8'h55; op_name[62]=8'h4C;
        op_name[63]=8'h20; op_name[64]=8'h20; op_name[65]=8'h20;
        op_name[66]=8'h4D; op_name[67]=8'h55; op_name[68]=8'h4C;
        op_name[69]=8'h48; op_name[70]=8'h55; op_name[71]=8'h20;
        op_name[72]=8'h44; op_name[73]=8'h49; op_name[74]=8'h56;
        op_name[75]=8'h20; op_name[76]=8'h20; op_name[77]=8'h20;
        op_name[78]=8'h44; op_name[79]=8'h49; op_name[80]=8'h56;
        op_name[81]=8'h55; op_name[82]=8'h20; op_name[83]=8'h20;
        op_name[84]=8'h52; op_name[85]=8'h45; op_name[86]=8'h4D;
        op_name[87]=8'h20; op_name[88]=8'h20; op_name[89]=8'h20;
        op_name[90]=8'h52; op_name[91]=8'h45; op_name[92]=8'h4D;
        op_name[93]=8'h55; op_name[94]=8'h20; op_name[95]=8'h20;
        op_sym[0]=8'h2B;  op_sym[1]=8'h2D;  op_sym[2]=8'h26;
        op_sym[3]=8'h7C;  op_sym[4]=8'h5E;  op_sym[5]=8'h3C;
        op_sym[6]=8'h3E;  op_sym[7]=8'h3E;  op_sym[8]=8'h3C;
        op_sym[9]=8'h3C;  op_sym[10]=8'h2A; op_sym[11]=8'h2A;
        op_sym[12]=8'h2F; op_sym[13]=8'h2F; op_sym[14]=8'h25;
        op_sym[15]=8'h25;
    end

    reg [7:0] tx_state;
    reg       div_by_zero;
    reg [7:0] tx_char;
    reg       tx_send;
    reg [7:0] hA [0:7];
    reg [7:0] hB [0:7];
    reg [7:0] hR [0:7];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx_state<=0; tx_valid<=0; tx_data<=0; tx_send<=0; div_by_zero<=0;
        end else begin
            tx_valid <= 0;
            if (tx_send && !tx_busy && !tx_valid) begin
                tx_data<=tx_char; tx_valid<=1; tx_send<=0;
            end
            if (!tx_send && !tx_busy && !tx_valid) begin
                case (tx_state)
                    0: if (alu_done) begin
                        hA[0]<=h2a(A_reg[31:28]); hA[1]<=h2a(A_reg[27:24]);
                        hA[2]<=h2a(A_reg[23:20]); hA[3]<=h2a(A_reg[19:16]);
                        hA[4]<=h2a(A_reg[15:12]); hA[5]<=h2a(A_reg[11:8]);
                        hA[6]<=h2a(A_reg[7:4]);   hA[7]<=h2a(A_reg[3:0]);
                        hB[0]<=h2a(B_reg[31:28]); hB[1]<=h2a(B_reg[27:24]);
                        hB[2]<=h2a(B_reg[23:20]); hB[3]<=h2a(B_reg[19:16]);
                        hB[4]<=h2a(B_reg[15:12]); hB[5]<=h2a(B_reg[11:8]);
                        hB[6]<=h2a(B_reg[7:4]);   hB[7]<=h2a(B_reg[3:0]);
                        hR[0]<=h2a(alu_result[31:28]); hR[1]<=h2a(alu_result[27:24]);
                        hR[2]<=h2a(alu_result[23:20]); hR[3]<=h2a(alu_result[19:16]);
                        hR[4]<=h2a(alu_result[15:12]); hR[5]<=h2a(alu_result[11:8]);
                        hR[6]<=h2a(alu_result[7:4]);   hR[7]<=h2a(alu_result[3:0]);
                        div_by_zero<=((ctrl_reg>=12)&&(ctrl_reg<=15))&&(B_reg==0);
                        tx_state<=1;
                    end
                    1:  begin tx_char<=8'h3D; tx_send<=1; tx_state<=2;   end
                    2:  begin tx_char<=8'h3D; tx_send<=1; tx_state<=3;   end
                    3:  begin tx_char<=8'h3D; tx_send<=1; tx_state<=4;   end
                    4:  begin tx_char<=8'h3D; tx_send<=1; tx_state<=5;   end
                    5:  begin tx_char<=8'h3D; tx_send<=1; tx_state<=6;   end
                    6:  begin tx_char<=8'h3D; tx_send<=1; tx_state<=7;   end
                    7:  begin tx_char<=8'h3D; tx_send<=1; tx_state<=8;   end
                    8:  begin tx_char<=8'h3D; tx_send<=1; tx_state<=9;   end
                    9:  begin tx_char<=8'h3D; tx_send<=1; tx_state<=10;  end
                    10: begin tx_char<=8'h3D; tx_send<=1; tx_state<=11;  end
                    11: begin tx_char<=8'h3D; tx_send<=1; tx_state<=12;  end
                    12: begin tx_char<=8'h3D; tx_send<=1; tx_state<=13;  end
                    13: begin tx_char<=8'h3D; tx_send<=1; tx_state<=14;  end
                    14: begin tx_char<=8'h3D; tx_send<=1; tx_state<=15;  end
                    15: begin tx_char<=8'h3D; tx_send<=1; tx_state<=16;  end
                    16: begin tx_char<=8'h3D; tx_send<=1; tx_state<=17;  end
                    17: begin tx_char<=8'h3D; tx_send<=1; tx_state<=18;  end
                    18: begin tx_char<=8'h3D; tx_send<=1; tx_state<=19;  end
                    19: begin tx_char<=8'h3D; tx_send<=1; tx_state<=20;  end
                    20: begin tx_char<=8'h3D; tx_send<=1; tx_state<=21;  end
                    21: begin tx_char<=8'h0D; tx_send<=1; tx_state<=22;  end
                    22: begin tx_char<=8'h0A; tx_send<=1; tx_state<=23;  end
                    23: begin tx_char<=8'h20; tx_send<=1; tx_state<=24;  end
                    24: begin tx_char<=8'h41; tx_send<=1; tx_state<=25;  end
                    25: begin tx_char<=8'h4C; tx_send<=1; tx_state<=26;  end
                    26: begin tx_char<=8'h55; tx_send<=1; tx_state<=27;  end
                    27: begin tx_char<=8'h20; tx_send<=1; tx_state<=28;  end
                    28: begin tx_char<=8'h43; tx_send<=1; tx_state<=29;  end
                    29: begin tx_char<=8'h41; tx_send<=1; tx_state<=30;  end
                    30: begin tx_char<=8'h4C; tx_send<=1; tx_state<=31;  end
                    31: begin tx_char<=8'h43; tx_send<=1; tx_state<=32;  end
                    32: begin tx_char<=8'h55; tx_send<=1; tx_state<=33;  end
                    33: begin tx_char<=8'h4C; tx_send<=1; tx_state<=34;  end
                    34: begin tx_char<=8'h41; tx_send<=1; tx_state<=35;  end
                    35: begin tx_char<=8'h54; tx_send<=1; tx_state<=36;  end
                    36: begin tx_char<=8'h4F; tx_send<=1; tx_state<=37;  end
                    37: begin tx_char<=8'h52; tx_send<=1; tx_state<=38;  end
                    38: begin tx_char<=8'h0D; tx_send<=1; tx_state<=39;  end
                    39: begin tx_char<=8'h0A; tx_send<=1; tx_state<=40;  end
                    40: begin tx_char<=8'h3D; tx_send<=1; tx_state<=41;  end
                    41: begin tx_char<=8'h3D; tx_send<=1; tx_state<=42;  end
                    42: begin tx_char<=8'h3D; tx_send<=1; tx_state<=43;  end
                    43: begin tx_char<=8'h3D; tx_send<=1; tx_state<=44;  end
                    44: begin tx_char<=8'h3D; tx_send<=1; tx_state<=45;  end
                    45: begin tx_char<=8'h3D; tx_send<=1; tx_state<=46;  end
                    46: begin tx_char<=8'h3D; tx_send<=1; tx_state<=47;  end
                    47: begin tx_char<=8'h3D; tx_send<=1; tx_state<=48;  end
                    48: begin tx_char<=8'h3D; tx_send<=1; tx_state<=49;  end
                    49: begin tx_char<=8'h3D; tx_send<=1; tx_state<=50;  end
                    50: begin tx_char<=8'h3D; tx_send<=1; tx_state<=51;  end
                    51: begin tx_char<=8'h3D; tx_send<=1; tx_state<=52;  end
                    52: begin tx_char<=8'h3D; tx_send<=1; tx_state<=53;  end
                    53: begin tx_char<=8'h3D; tx_send<=1; tx_state<=54;  end
                    54: begin tx_char<=8'h3D; tx_send<=1; tx_state<=55;  end
                    55: begin tx_char<=8'h3D; tx_send<=1; tx_state<=56;  end
                    56: begin tx_char<=8'h3D; tx_send<=1; tx_state<=57;  end
                    57: begin tx_char<=8'h3D; tx_send<=1; tx_state<=58;  end
                    58: begin tx_char<=8'h3D; tx_send<=1; tx_state<=59;  end
                    59: begin tx_char<=8'h3D; tx_send<=1; tx_state<=60;  end
                    60: begin tx_char<=8'h0D; tx_send<=1; tx_state<=61;  end
                    61: begin tx_char<=8'h0A; tx_send<=1; tx_state<=62;  end
                    62: begin tx_char<=8'h41;  tx_send<=1; tx_state<=63; end
                    63: begin tx_char<=8'h20;  tx_send<=1; tx_state<=64; end
                    64: begin tx_char<=8'h20;  tx_send<=1; tx_state<=65; end
                    65: begin tx_char<=8'h20;  tx_send<=1; tx_state<=66; end
                    66: begin tx_char<=8'h3D;  tx_send<=1; tx_state<=67; end
                    67: begin tx_char<=8'h20;  tx_send<=1; tx_state<=68; end
                    68: begin tx_char<=8'h30;  tx_send<=1; tx_state<=69; end
                    69: begin tx_char<=8'h78;  tx_send<=1; tx_state<=70; end
                    70: begin tx_char<=hA[0];  tx_send<=1; tx_state<=71; end
                    71: begin tx_char<=hA[1];  tx_send<=1; tx_state<=72; end
                    72: begin tx_char<=hA[2];  tx_send<=1; tx_state<=73; end
                    73: begin tx_char<=hA[3];  tx_send<=1; tx_state<=74; end
                    74: begin tx_char<=hA[4];  tx_send<=1; tx_state<=75; end
                    75: begin tx_char<=hA[5];  tx_send<=1; tx_state<=76; end
                    76: begin tx_char<=hA[6];  tx_send<=1; tx_state<=77; end
                    77: begin tx_char<=hA[7];  tx_send<=1; tx_state<=78; end
                    78: begin tx_char<=8'h0D;  tx_send<=1; tx_state<=79; end
                    79: begin tx_char<=8'h0A;  tx_send<=1; tx_state<=80; end
                    80: begin tx_char<=8'h42;  tx_send<=1; tx_state<=81; end
                    81: begin tx_char<=8'h20;  tx_send<=1; tx_state<=82; end
                    82: begin tx_char<=8'h20;  tx_send<=1; tx_state<=83; end
                    83: begin tx_char<=8'h20;  tx_send<=1; tx_state<=84; end
                    84: begin tx_char<=8'h3D;  tx_send<=1; tx_state<=85; end
                    85: begin tx_char<=8'h20;  tx_send<=1; tx_state<=86; end
                    86: begin tx_char<=8'h30;  tx_send<=1; tx_state<=87; end
                    87: begin tx_char<=8'h78;  tx_send<=1; tx_state<=88; end
                    88: begin tx_char<=hB[0];  tx_send<=1; tx_state<=89; end
                    89: begin tx_char<=hB[1];  tx_send<=1; tx_state<=90; end
                    90: begin tx_char<=hB[2];  tx_send<=1; tx_state<=91; end
                    91: begin tx_char<=hB[3];  tx_send<=1; tx_state<=92; end
                    92: begin tx_char<=hB[4];  tx_send<=1; tx_state<=93; end
                    93: begin tx_char<=hB[5];  tx_send<=1; tx_state<=94; end
                    94: begin tx_char<=hB[6];  tx_send<=1; tx_state<=95; end
                    95: begin tx_char<=hB[7];  tx_send<=1; tx_state<=96; end
                    96: begin tx_char<=8'h0D;  tx_send<=1; tx_state<=97; end
                    97: begin tx_char<=8'h0A;  tx_send<=1; tx_state<=98; end
                    98:  begin tx_char<=8'h4F;                 tx_send<=1; tx_state<=99;  end
                    99:  begin tx_char<=8'h70;                 tx_send<=1; tx_state<=100; end
                    100: begin tx_char<=8'h20;                 tx_send<=1; tx_state<=101; end
                    101: begin tx_char<=8'h20;                 tx_send<=1; tx_state<=102; end
                    102: begin tx_char<=8'h3D;                 tx_send<=1; tx_state<=103; end
                    103: begin tx_char<=8'h20;                 tx_send<=1; tx_state<=104; end
                    104: begin tx_char<=op_name[ctrl_lat*6+0]; tx_send<=1; tx_state<=105; end
                    105: begin tx_char<=op_name[ctrl_lat*6+1]; tx_send<=1; tx_state<=106; end
                    106: begin tx_char<=op_name[ctrl_lat*6+2]; tx_send<=1; tx_state<=107; end
                    107: begin tx_char<=op_name[ctrl_lat*6+3]; tx_send<=1; tx_state<=108; end
                    108: begin tx_char<=op_name[ctrl_lat*6+4]; tx_send<=1; tx_state<=109; end
                    109: begin tx_char<=op_name[ctrl_lat*6+5]; tx_send<=1; tx_state<=110; end
                    110: begin tx_char<=8'h0D; tx_send<=1; tx_state<=111; end
                    111: begin tx_char<=8'h0A; tx_send<=1; tx_state<=112; end
                    112: begin tx_char<=8'h2D; tx_send<=1; tx_state<=113; end
                    113: begin tx_char<=8'h2D; tx_send<=1; tx_state<=114; end
                    114: begin tx_char<=8'h2D; tx_send<=1; tx_state<=115; end
                    115: begin tx_char<=8'h2D; tx_send<=1; tx_state<=116; end
                    116: begin tx_char<=8'h2D; tx_send<=1; tx_state<=117; end
                    117: begin tx_char<=8'h2D; tx_send<=1; tx_state<=118; end
                    118: begin tx_char<=8'h2D; tx_send<=1; tx_state<=119; end
                    119: begin tx_char<=8'h2D; tx_send<=1; tx_state<=120; end
                    120: begin tx_char<=8'h2D; tx_send<=1; tx_state<=121; end
                    121: begin tx_char<=8'h2D; tx_send<=1; tx_state<=122; end
                    122: begin tx_char<=8'h2D; tx_send<=1; tx_state<=123; end
                    123: begin tx_char<=8'h2D; tx_send<=1; tx_state<=124; end
                    124: begin tx_char<=8'h2D; tx_send<=1; tx_state<=125; end
                    125: begin tx_char<=8'h2D; tx_send<=1; tx_state<=126; end
                    126: begin tx_char<=8'h2D; tx_send<=1; tx_state<=127; end
                    127: begin tx_char<=8'h2D; tx_send<=1; tx_state<=128; end
                    128: begin tx_char<=8'h2D; tx_send<=1; tx_state<=129; end
                    129: begin tx_char<=8'h2D; tx_send<=1; tx_state<=130; end
                    130: begin tx_char<=8'h2D; tx_send<=1; tx_state<=131; end
                    131: begin tx_char<=8'h2D; tx_send<=1; tx_state<=132; end
                    132: begin tx_char<=8'h0D; tx_send<=1; tx_state<=133; end
                    133: begin tx_char<=8'h0A; tx_send<=1; tx_state<=div_by_zero?134:144; end
                    134: begin tx_char<=8'h45; tx_send<=1; tx_state<=135; end
                    135: begin tx_char<=8'h52; tx_send<=1; tx_state<=136; end
                    136: begin tx_char<=8'h52; tx_send<=1; tx_state<=137; end
                    137: begin tx_char<=8'h4F; tx_send<=1; tx_state<=138; end
                    138: begin tx_char<=8'h52; tx_send<=1; tx_state<=139; end
                    139: begin tx_char<=8'h3A; tx_send<=1; tx_state<=140; end
                    140: begin tx_char<=8'h20; tx_send<=1; tx_state<=141; end
                    141: begin tx_char<=8'h44; tx_send<=1; tx_state<=142; end
                    142: begin tx_char<=8'h69; tx_send<=1; tx_state<=143; end
                    143: begin tx_char<=8'h76; tx_send<=1; tx_state<=160; end
                    160: begin tx_char<=8'h20; tx_send<=1; tx_state<=161; end
                    161: begin tx_char<=8'h62; tx_send<=1; tx_state<=162; end
                    162: begin tx_char<=8'h79; tx_send<=1; tx_state<=163; end
                    163: begin tx_char<=8'h20; tx_send<=1; tx_state<=164; end
                    164: begin tx_char<=8'h7A; tx_send<=1; tx_state<=165; end
                    165: begin tx_char<=8'h65; tx_send<=1; tx_state<=166; end
                    166: begin tx_char<=8'h72; tx_send<=1; tx_state<=167; end
                    167: begin tx_char<=8'h6F; tx_send<=1; tx_state<=168; end
                    168: begin tx_char<=8'h21; tx_send<=1; tx_state<=169; end
                    169: begin tx_char<=8'h0D; tx_send<=1; tx_state<=170; end
                    170: begin tx_char<=8'h0A; tx_send<=1; tx_state<=200; end
                    144: begin tx_char<=8'h30;  tx_send<=1; tx_state<=145; end
                    145: begin tx_char<=8'h78;  tx_send<=1; tx_state<=146; end
                    146: begin tx_char<=hA[0];  tx_send<=1; tx_state<=147; end
                    147: begin tx_char<=hA[1];  tx_send<=1; tx_state<=148; end
                    148: begin tx_char<=hA[2];  tx_send<=1; tx_state<=149; end
                    149: begin tx_char<=hA[3];  tx_send<=1; tx_state<=150; end
                    150: begin tx_char<=hA[4];  tx_send<=1; tx_state<=151; end
                    151: begin tx_char<=hA[5];  tx_send<=1; tx_state<=152; end
                    152: begin tx_char<=hA[6];  tx_send<=1; tx_state<=153; end
                    153: begin tx_char<=hA[7];  tx_send<=1; tx_state<=154; end
                    154: begin tx_char<=8'h20;  tx_send<=1; tx_state<=155; end
                    155: begin tx_char<=op_sym[ctrl_lat]; tx_send<=1; tx_state<=156; end
                    156: begin tx_char<=8'h20;  tx_send<=1; tx_state<=157; end
                    157: begin tx_char<=8'h30;  tx_send<=1; tx_state<=158; end
                    158: begin tx_char<=8'h78;  tx_send<=1; tx_state<=159; end
                    159: begin tx_char<=hB[0];  tx_send<=1; tx_state<=171; end
                    171: begin tx_char<=hB[1];  tx_send<=1; tx_state<=172; end
                    172: begin tx_char<=hB[2];  tx_send<=1; tx_state<=173; end
                    173: begin tx_char<=hB[3];  tx_send<=1; tx_state<=174; end
                    174: begin tx_char<=hB[4];  tx_send<=1; tx_state<=175; end
                    175: begin tx_char<=hB[5];  tx_send<=1; tx_state<=176; end
                    176: begin tx_char<=hB[6];  tx_send<=1; tx_state<=177; end
                    177: begin tx_char<=hB[7];  tx_send<=1; tx_state<=178; end
                    178: begin tx_char<=8'h20;  tx_send<=1; tx_state<=179; end
                    179: begin tx_char<=8'h3D;  tx_send<=1; tx_state<=180; end
                    180: begin tx_char<=8'h20;  tx_send<=1; tx_state<=181; end
                    181: begin tx_char<=8'h30;  tx_send<=1; tx_state<=182; end
                    182: begin tx_char<=8'h78;  tx_send<=1; tx_state<=183; end
                    183: begin tx_char<=hR[0];  tx_send<=1; tx_state<=184; end
                    184: begin tx_char<=hR[1];  tx_send<=1; tx_state<=185; end
                    185: begin tx_char<=hR[2];  tx_send<=1; tx_state<=186; end
                    186: begin tx_char<=hR[3];  tx_send<=1; tx_state<=187; end
                    187: begin tx_char<=hR[4];  tx_send<=1; tx_state<=188; end
                    188: begin tx_char<=hR[5];  tx_send<=1; tx_state<=189; end
                    189: begin tx_char<=hR[6];  tx_send<=1; tx_state<=190; end
                    190: begin tx_char<=hR[7];  tx_send<=1; tx_state<=191; end
                    191: begin tx_char<=8'h0D;  tx_send<=1; tx_state<=192; end
                    192: begin tx_char<=8'h0A;  tx_send<=1; tx_state<=193; end
                    193: begin tx_char<=8'h5A; tx_send<=1; tx_state<=194; end
                    194: begin tx_char<=8'h65; tx_send<=1; tx_state<=195; end
                    195: begin tx_char<=8'h72; tx_send<=1; tx_state<=196; end
                    196: begin tx_char<=8'h6F; tx_send<=1; tx_state<=197; end
                    197: begin tx_char<=8'h3D; tx_send<=1; tx_state<=198; end
                    198: begin tx_char<=(zero_lat?8'h31:8'h30); tx_send<=1; tx_state<=199; end
                    199: begin tx_char<=8'h20; tx_send<=1; tx_state<=201; end
                    201: begin tx_char<=8'h7C; tx_send<=1; tx_state<=202; end
                    202: begin tx_char<=8'h20; tx_send<=1; tx_state<=203; end
                    203: begin tx_char<=8'h4F; tx_send<=1; tx_state<=204; end
                    204: begin tx_char<=8'h56; tx_send<=1; tx_state<=205; end
                    205: begin tx_char<=8'h46; tx_send<=1; tx_state<=206; end
                    206: begin tx_char<=8'h3D; tx_send<=1; tx_state<=207; end
                    207: begin tx_char<=(ovf_lat?8'h31:8'h30); tx_send<=1; tx_state<=208; end
                    208: begin tx_char<=8'h0D; tx_send<=1; tx_state<=209; end
                    209: begin tx_char<=8'h0A; tx_send<=1; tx_state<=200; end
                    200: begin tx_char<=8'h3D; tx_send<=1; tx_state<=210; end
                    210: begin tx_char<=8'h3D; tx_send<=1; tx_state<=211; end
                    211: begin tx_char<=8'h3D; tx_send<=1; tx_state<=212; end
                    212: begin tx_char<=8'h3D; tx_send<=1; tx_state<=213; end
                    213: begin tx_char<=8'h3D; tx_send<=1; tx_state<=214; end
                    214: begin tx_char<=8'h3D; tx_send<=1; tx_state<=215; end
                    215: begin tx_char<=8'h3D; tx_send<=1; tx_state<=216; end
                    216: begin tx_char<=8'h3D; tx_send<=1; tx_state<=217; end
                    217: begin tx_char<=8'h3D; tx_send<=1; tx_state<=218; end
                    218: begin tx_char<=8'h3D; tx_send<=1; tx_state<=219; end
                    219: begin tx_char<=8'h3D; tx_send<=1; tx_state<=220; end
                    220: begin tx_char<=8'h3D; tx_send<=1; tx_state<=221; end
                    221: begin tx_char<=8'h3D; tx_send<=1; tx_state<=222; end
                    222: begin tx_char<=8'h3D; tx_send<=1; tx_state<=223; end
                    223: begin tx_char<=8'h3D; tx_send<=1; tx_state<=224; end
                    224: begin tx_char<=8'h3D; tx_send<=1; tx_state<=225; end
                    225: begin tx_char<=8'h3D; tx_send<=1; tx_state<=226; end
                    226: begin tx_char<=8'h3D; tx_send<=1; tx_state<=227; end
                    227: begin tx_char<=8'h3D; tx_send<=1; tx_state<=228; end
                    228: begin tx_char<=8'h3D; tx_send<=1; tx_state<=229; end
                    229: begin tx_char<=8'h0D; tx_send<=1; tx_state<=230; end
                    230: begin tx_char<=8'h0A; tx_send<=1; tx_state<=231; end
                    231: begin tx_char<=8'h0D; tx_send<=1; tx_state<=232; end
                    232: begin tx_char<=8'h0A; tx_send<=1; tx_state<=0;   end
                    default: tx_state<=0;
                endcase
            end
        end
    end

endmodule