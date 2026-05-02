// ============================================================
// Module: i2c_lcd  (V6 - Fixed I2C FSM + LCD Init)
// Description: LCD HD44780 qua I2C/PCF8574 (Address 0x27)
// Mapping: P7-4=D7-D4, P3=BL, P2=EN, P1=RW(0), P0=RS
// Fix: SCL timing đúng chuẩn, shift register không lệch bit,
//      thêm delay sau nibble 0x2 trong init sequence.
// ============================================================
module i2c_lcd #(
    parameter CLK_FREQ = 27_000_000,
    parameter AUTO_TEST = 1'b1
)(
    input            clk,
    input            rst_n,
    input      [31:0] alu_result,
    input            start_display,
    output           i2c_scl,
    inout            i2c_sda,
    output reg       busy
);

    // ---- I2C Config ----
    localparam I2C_ADDR  = 7'h27;
    // 50kHz I2C: mỗi half-period = CLK_FREQ / (2*50000)
    localparam HALF = CLK_FREQ / 100_000;   // half period
    localparam QTR  = HALF / 2;             // quarter period
    localparam BL   = 1'b1;                 // backlight on

    // Open-drain: oe=1 → kéo xuống 0, oe=0 → thả (pulled high)
    reg sda_oe, scl_oe;
    assign i2c_sda = sda_oe ? 1'b0 : 1'bz;
    assign i2c_scl = scl_oe ? 1'b0 : 1'bz;

    // ---- Helpers ----
    function [7:0] hex2ascii;
        input [3:0] h;
        begin
            if (h <= 4'd9) hex2ascii = h + 8'h30;
            else           hex2ascii = h + 8'h37;
        end
    endfunction

    // PCF8574 byte: {D7,D6,D5,D4, BL, EN, RW, RS}
    function [7:0] make_pcf;
        input [3:0] nibble;
        input       en;
        input       rs;
        begin
            make_pcf = {nibble, BL, en, 1'b0, rs};
        end
    endfunction

    // ============================================================
    // I2C Master FSM — gửi 1 byte (địa chỉ + data) mỗi lần
    // Giao tiếp với LCD FSM qua: i2c_byte, i2c_req, i2c_done
    // ============================================================
    reg [7:0]  i2c_byte;    // byte cần gửi (từ LCD FSM)
    reg        i2c_req;     // pulse 1 cycle để trigger gửi
    reg        i2c_done;    // pulse 1 cycle khi gửi xong

    // I2C internal
    reg [4:0]  iq;          // I2C state
    reg [7:0]  sr;          // shift register
    reg [3:0]  bit_cnt;
    reg [15:0] cnt;

    localparam IQ_IDLE   = 5'd0;
    localparam IQ_START1 = 5'd1;  // SDA xuống (SCL còn HIGH)
    localparam IQ_START2 = 5'd2;  // SCL xuống
    localparam IQ_ADDR   = 5'd3;  // gửi 8 bit address (7-bit + R/W=0)
    localparam IQ_BIT_LO = 5'd4;  // SCL LOW, set SDA
    localparam IQ_BIT_HI = 5'd5;  // SCL HIGH (sample)
    localparam IQ_BIT_LO2= 5'd6;  // SCL LOW sau sample
    localparam IQ_ACK_RL = 5'd7;  // release SDA để slave ACK
    localparam IQ_ACK_HI = 5'd8;  // SCL HIGH - đọc ACK
    localparam IQ_ACK_LO = 5'd9;  // SCL LOW sau ACK
    localparam IQ_DATA   = 5'd10; // gửi 8 bit data
    localparam IQ_ACK2RL = 5'd11;
    localparam IQ_ACK2HI = 5'd12;
    localparam IQ_ACK2LO = 5'd13;
    localparam IQ_STOP1  = 5'd14; // SCL HIGH
    localparam IQ_STOP2  = 5'd15; // SDA HIGH (STOP condition)
    localparam IQ_DONE   = 5'd16;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            iq       <= IQ_IDLE;
            i2c_done <= 1'b0;
            sda_oe   <= 1'b0;
            scl_oe   <= 1'b0;
            cnt      <= 16'd0;
            bit_cnt  <= 4'd0;
            sr       <= 8'd0;
        end else begin
            i2c_done <= 1'b0;

            case (iq)
                // ----- IDLE: chờ request -----
                IQ_IDLE: begin
                    sda_oe <= 1'b0;
                    scl_oe <= 1'b0;
                    if (i2c_req) begin
                        cnt <= QTR;
                        iq  <= IQ_START1;
                    end
                end

                // ----- START condition: kéo SDA xuống trong khi SCL HIGH -----
                IQ_START1: if (cnt == 0) begin
                    sda_oe <= 1'b1;     // SDA = 0
                    cnt    <= QTR;
                    iq     <= IQ_START2;
                end else cnt <= cnt - 1;

                IQ_START2: if (cnt == 0) begin
                    scl_oe  <= 1'b1;    // SCL = 0
                    cnt     <= QTR;
                    sr      <= {I2C_ADDR, 1'b0};  // address + W
                    bit_cnt <= 4'd7;
                    iq      <= IQ_BIT_LO;
                end else cnt <= cnt - 1;

                // ----- Gửi ADDRESS byte -----
                IQ_BIT_LO: if (cnt == 0) begin
                    sda_oe <= ~sr[7];   // set SDA theo bit MSB
                    sr     <= {sr[6:0], 1'b0};
                    cnt    <= HALF;
                    iq     <= IQ_BIT_HI;
                end else cnt <= cnt - 1;

                IQ_BIT_HI: if (cnt == 0) begin
                    scl_oe <= 1'b0;     // SCL = HIGH
                    cnt    <= HALF;
                    iq     <= IQ_BIT_LO2;
                end else cnt <= cnt - 1;

                IQ_BIT_LO2: if (cnt == 0) begin
                    scl_oe <= 1'b1;     // SCL = LOW
                    cnt    <= QTR;
                    if (bit_cnt == 0) begin
                        iq <= IQ_ACK_RL;
                    end else begin
                        bit_cnt <= bit_cnt - 1;
                        iq      <= IQ_BIT_LO;
                    end
                end else cnt <= cnt - 1;

                // ----- ACK từ slave (sau address) -----
                IQ_ACK_RL: if (cnt == 0) begin
                    sda_oe <= 1'b0;     // release SDA
                    cnt    <= HALF;
                    iq     <= IQ_ACK_HI;
                end else cnt <= cnt - 1;

                IQ_ACK_HI: if (cnt == 0) begin
                    scl_oe <= 1'b0;     // SCL = HIGH (sample ACK, ignored)
                    cnt    <= HALF;
                    iq     <= IQ_ACK_LO;
                end else cnt <= cnt - 1;

                IQ_ACK_LO: if (cnt == 0) begin
                    scl_oe  <= 1'b1;    // SCL = LOW
                    cnt     <= QTR;
                    sr      <= i2c_byte;
                    bit_cnt <= 4'd7;
                    iq      <= IQ_DATA;
                end else cnt <= cnt - 1;

                // ----- Gửi DATA byte -----
                IQ_DATA: if (cnt == 0) begin
                    sda_oe <= ~sr[7];
                    sr     <= {sr[6:0], 1'b0};
                    cnt    <= HALF;
                    iq     <= IQ_ACK2RL; // tái dùng IQ_BIT_HI logic
                end else cnt <= cnt - 1;

                // Dùng lại state machine giống address, nhưng cho data
                // Để đơn giản, unroll thành 3 state riêng
                IQ_ACK2RL: if (cnt == 0) begin
                    scl_oe <= 1'b0;     // SCL HIGH
                    cnt    <= HALF;
                    iq     <= IQ_ACK2HI;
                end else cnt <= cnt - 1;

                IQ_ACK2HI: if (cnt == 0) begin
                    scl_oe <= 1'b1;     // SCL LOW
                    cnt    <= QTR;
                    if (bit_cnt == 0) begin
                        iq <= IQ_ACK2LO;
                    end else begin
                        bit_cnt <= bit_cnt - 1;
                        iq      <= IQ_DATA;
                    end
                end else cnt <= cnt - 1;

                // ----- ACK sau data -----
                IQ_ACK2LO: if (cnt == 0) begin
                    sda_oe <= 1'b0;     // release SDA
                    cnt    <= HALF;
                    iq     <= IQ_STOP1;
                end else cnt <= cnt - 1;

                // (bỏ qua đọc ACK bit, chỉ clock 1 chu kỳ)
                IQ_STOP1: if (cnt == 0) begin
                    scl_oe <= 1'b0;     // SCL HIGH
                    cnt    <= HALF;
                    iq     <= IQ_STOP2;
                end else cnt <= cnt - 1;

                // ----- STOP condition: SDA lên trong khi SCL HIGH -----
                IQ_STOP2: if (cnt == 0) begin
                    sda_oe <= 1'b0;     // SDA HIGH → STOP
                    cnt    <= HALF;
                    iq     <= IQ_DONE;
                end else cnt <= cnt - 1;

                IQ_DONE: if (cnt == 0) begin
                    i2c_done <= 1'b1;
                    iq       <= IQ_IDLE;
                end else cnt <= cnt - 1;

                default: iq <= IQ_IDLE;
            endcase
        end
    end

    // ============================================================
    // LCD Controller FSM
    // Gửi nibble → EN pulse → nibble → EN pulse = 1 byte HD44780
    // ============================================================
    reg [8:0]  state;
    reg [8:0]  ret_state;
    reg [8:0]  byte_ret;
    reg [8:0]  delay_ret;
    reg [3:0]  nibble_data;
    reg        nibble_rs;
    reg [7:0]  lcd_byte;
    reg        lcd_rs;
    reg [2:0]  digit_idx;
    reg [31:0] delay_cnt;
    reg [3:0]  current_hex;

    // Timing
    localparam T_100MS = CLK_FREQ / 10;
    localparam T_15MS  = CLK_FREQ / 67;
    localparam T_10MS  = CLK_FREQ / 100;
    localparam T_5MS   = CLK_FREQ / 200;
    localparam T_2MS   = CLK_FREQ / 500;
    localparam T_1MS   = CLK_FREQ / 1000;
    localparam T_200US = CLK_FREQ / 5000;

    // MUX hex digit từ alu_result
    always @(*) begin
        case (digit_idx)
            3'd0: current_hex = alu_result[31:28];
            3'd1: current_hex = alu_result[27:24];
            3'd2: current_hex = alu_result[23:20];
            3'd3: current_hex = alu_result[19:16];
            3'd4: current_hex = alu_result[15:12];
            3'd5: current_hex = alu_result[11:8];
            3'd6: current_hex = alu_result[7:4];
            3'd7: current_hex = alu_result[3:0];
            default: current_hex = 4'd0;
        endcase
    end

    // ---- Gửi 1 nibble qua I2C (2 lần: EN=1 rồi EN=0) ----
    // State 240: gửi nibble với EN=1
    // State 241: chờ i2c_done
    // State 242: gửi nibble với EN=0
    // State 243: chờ i2c_done → về ret_state

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= 9'd0;
            busy      <= 1'b1;
            i2c_req   <= 1'b0;
            i2c_byte  <= 8'd0;
            digit_idx <= 3'd0;
            delay_cnt <= 32'd0;
        end else begin
            i2c_req <= 1'b0;

            case (state)
                // ---- Delay chung ----
                9'd250: begin
                    if (delay_cnt > 0) delay_cnt <= delay_cnt - 32'd1;
                    else               state     <= delay_ret;
                end

                // ---- Gửi nibble: EN=1 ----
                9'd240: begin
                    i2c_byte <= make_pcf(nibble_data, 1'b1, nibble_rs);
                    i2c_req  <= 1'b1;
                    state    <= 9'd241;
                end
                9'd241: if (i2c_done) begin
                    // EN=0
                    i2c_byte <= make_pcf(nibble_data, 1'b0, nibble_rs);
                    i2c_req  <= 1'b1;
                    state    <= 9'd242;
                end
                9'd242: if (i2c_done) begin
                    delay_cnt <= T_200US;
                    delay_ret <= ret_state;
                    state     <= 9'd250;
                end

                // ---- Gửi 1 byte LCD (2 nibble) ----
                9'd230: begin   // high nibble
                    nibble_data <= lcd_byte[7:4];
                    nibble_rs   <= lcd_rs;
                    ret_state   <= 9'd231;
                    state       <= 9'd240;
                end
                9'd231: begin   // low nibble
                    nibble_data <= lcd_byte[3:0];
                    nibble_rs   <= lcd_rs;
                    ret_state   <= 9'd232;
                    state       <= 9'd240;
                end
                9'd232: begin
                    delay_cnt <= T_200US;
                    delay_ret <= byte_ret;
                    state     <= 9'd250;
                end

                // ============================================================
                // INIT sequence HD44780 (datasheet page 46)
                // ============================================================

                // Bước 0: Chờ >40ms sau power-on
                9'd0: begin
                    delay_cnt <= T_100MS;
                    delay_ret <= 9'd1;
                    state     <= 9'd250;
                end

                // Bước 1: Gửi nibble 0x3 (Function Set 8-bit), chờ >4.1ms
                9'd1: begin
                    nibble_data <= 4'h3; nibble_rs <= 1'b0;
                    ret_state <= 9'd2; state <= 9'd240;
                end
                9'd2: begin
                    delay_cnt <= T_10MS; delay_ret <= 9'd3; state <= 9'd250;
                end

                // Bước 2: Gửi nibble 0x3 lần 2, chờ >100µs
                9'd3: begin
                    nibble_data <= 4'h3; nibble_rs <= 1'b0;
                    ret_state <= 9'd4; state <= 9'd240;
                end
                9'd4: begin
                    delay_cnt <= T_1MS; delay_ret <= 9'd5; state <= 9'd250;
                end

                // Bước 3: Gửi nibble 0x3 lần 3
                9'd5: begin
                    nibble_data <= 4'h3; nibble_rs <= 1'b0;
                    ret_state <= 9'd6; state <= 9'd240;
                end
                9'd6: begin
                    delay_cnt <= T_1MS; delay_ret <= 9'd7; state <= 9'd250;
                end

                // Bước 4: Chuyển sang 4-bit mode (nibble 0x2)
                // ** QUAN TRỌNG: phải chờ đủ sau bước này **
                9'd7: begin
                    nibble_data <= 4'h2; nibble_rs <= 1'b0;
                    ret_state <= 9'd8; state <= 9'd240;
                end
                9'd8: begin
                    delay_cnt <= T_2MS; delay_ret <= 9'd10; state <= 9'd250;
                end

                // Bước 5: Function Set — 4-bit, 2 dòng, 5x8 font
                9'd10: begin lcd_byte <= 8'h28; lcd_rs <= 1'b0; byte_ret <= 9'd11; state <= 9'd230; end
                9'd11: begin delay_cnt <= T_1MS; delay_ret <= 9'd12; state <= 9'd250; end

                // Bước 6: Display OFF
                9'd12: begin lcd_byte <= 8'h08; lcd_rs <= 1'b0; byte_ret <= 9'd13; state <= 9'd230; end
                9'd13: begin delay_cnt <= T_1MS; delay_ret <= 9'd14; state <= 9'd250; end

                // Bước 7: Clear Display (cần 2ms)
                9'd14: begin lcd_byte <= 8'h01; lcd_rs <= 1'b0; byte_ret <= 9'd15; state <= 9'd230; end
                9'd15: begin delay_cnt <= T_5MS; delay_ret <= 9'd16; state <= 9'd250; end

                // Bước 8: Entry Mode Set (cursor tăng, không shift)
                9'd16: begin lcd_byte <= 8'h06; lcd_rs <= 1'b0; byte_ret <= 9'd17; state <= 9'd230; end
                9'd17: begin delay_cnt <= T_1MS; delay_ret <= 9'd18; state <= 9'd250; end

                // Bước 9: Display ON, cursor OFF, blink OFF
                9'd18: begin lcd_byte <= 8'h0C; lcd_rs <= 1'b0; byte_ret <= 9'd20; state <= 9'd230; end

                // ============================================================
                // IDLE / DISPLAY
                // ============================================================
                9'd20: begin
                    busy <= 1'b0;
                    if (AUTO_TEST || start_display) begin
                        busy    <= 1'b1;
                        // Set DDRAM địa chỉ 0x00 (dòng 1, cột 0)
                        lcd_byte <= 8'h80; lcd_rs <= 1'b0;
                        byte_ret <= 9'd21;
                        state    <= 9'd230;
                    end
                end

                9'd21: begin delay_cnt <= T_1MS; delay_ret <= 9'd22; state <= 9'd250; end

                // In "R: " (0x52='R', 0x3A=':', 0x20=' ')
                9'd22: begin lcd_byte <= 8'h52; lcd_rs <= 1'b1; byte_ret <= 9'd23; state <= 9'd230; end
                9'd23: begin lcd_byte <= 8'h3A; lcd_rs <= 1'b1; byte_ret <= 9'd24; state <= 9'd230; end
                9'd24: begin
                    lcd_byte  <= 8'h20; lcd_rs <= 1'b1;
                    byte_ret  <= 9'd30;
                    digit_idx <= 3'd0;
                    state     <= 9'd230;
                end

                // In 8 chữ số hex của alu_result
                9'd30: begin
                    lcd_byte <= hex2ascii(current_hex);
                    lcd_rs   <= 1'b1;
                    byte_ret <= 9'd31;
                    state    <= 9'd230;
                end
                9'd31: begin
                    if (digit_idx < 3'd7) begin
                        digit_idx <= digit_idx + 3'd1;
                        state     <= 9'd30;
                    end else begin
                        busy  <= 1'b0;
                        state <= 9'd20;
                    end
                end

                default: state <= 9'd0;
            endcase
        end
    end

endmodule