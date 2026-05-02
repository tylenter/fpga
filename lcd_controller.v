module lcd_controller #(
    parameter CLK_FREQ = 27_000_000
)(
    input            clk, 
    input            rst_n,
    input     [31:0] alu_result,
    input            start_display,
    output reg       lcd_rs, 
    output reg       lcd_en,
    output reg [3:0] lcd_data,
    output reg       busy
);

    // --- Hàm chuyển đổi Hex sang ASCII (Nhúng trực tiếp) ---
    function [7:0] hex2ascii;
        input [3:0] hex;
        begin
            if (hex <= 4'd9) hex2ascii = hex + 8'h30; // '0'-'9'
            else             hex2ascii = hex + 8'h37; // 'A'-'F'
        end
    endfunction

    // --- Khai báo thời gian delay (Tính theo xung clock 27MHz) ---
    localparam T_15MS = 405_000;
    localparam T_5MS  = 135_000;
    localparam T_1MS  = 27_000;
    localparam T_50US = 1_350;

    reg [19:0] timer;
    reg [7:0]  state;
    reg [7:0]  return_state; // Dùng để nhớ vị trí quay về sau khi gửi xong 1 Byte
    reg [7:0]  tx_byte;
    reg        tx_rs;
    
    reg [2:0]  digit_idx;
    reg [3:0]  current_hex;

    // --- Bộ MUX lấy từng số Hex từ kết quả 32-bit ---
    always @(*) begin
        case(digit_idx)
            3'd0: current_hex = alu_result[31:28];
            3'd1: current_hex = alu_result[27:24];
            3'd2: current_hex = alu_result[23:20];
            3'd3: current_hex = alu_result[19:16];
            3'd4: current_hex = alu_result[15:12];
            3'd5: current_hex = alu_result[11:8];
            3'd6: current_hex = alu_result[7:4];
            3'd7: current_hex = alu_result[3:0];
            default: current_hex = 4'h0;
        endcase
    end

    // --- MÁY TRẠNG THÁI (STATE MACHINE) CHÍNH ---
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= 0; timer <= 0; busy <= 1; 
            lcd_rs <= 0; lcd_en <= 0; lcd_data <= 0;
            digit_idx <= 0;
        end else begin
            case (state)
                // ==========================================
                // PHẦN 1: KHỞI TẠO LCD THEO CHUẨN (Bật nguồn phải đợi)
                // ==========================================
                0: if (timer < T_15MS) timer <= timer + 1; else begin timer <= 0; state <= 1; end
                
                // Gửi lệnh Wake up 1: 0x3 (4-bit mode init)
                1: begin lcd_rs <= 0; lcd_data <= 4'h3; lcd_en <= 1; state <= 2; end
                2: begin lcd_en <= 0; state <= 3; end
                3: if (timer < T_5MS) timer <= timer + 1; else begin timer <= 0; state <= 4; end

                // Gửi lệnh Wake up 2: 0x3
                4: begin lcd_rs <= 0; lcd_data <= 4'h3; lcd_en <= 1; state <= 5; end
                5: begin lcd_en <= 0; state <= 6; end
                6: if (timer < T_1MS) timer <= timer + 1; else begin timer <= 0; state <= 7; end

                // Gửi lệnh Wake up 3: 0x3
                7: begin lcd_rs <= 0; lcd_data <= 4'h3; lcd_en <= 1; state <= 8; end
                8: begin lcd_en <= 0; state <= 9; end
                9: if (timer < T_1MS) timer <= timer + 1; else begin timer <= 0; state <= 10; end

                // Bật chế độ 4-bit: 0x2
                10: begin lcd_rs <= 0; lcd_data <= 4'h2; lcd_en <= 1; state <= 11; end
                11: begin lcd_en <= 0; state <= 12; end
                12: if (timer < T_1MS) timer <= timer + 1; else begin timer <= 0; state <= 15; end

                // --- TỪ ĐÂY LCD ĐÃ Ở CHẾ ĐỘ 4-BIT, GỬI LỆNH QUA SUB-ROUTINE ---
                // Lệnh 0x28: Function Set (4-bit, 2 lines, 5x8 dots)
                15: begin tx_rs <= 0; tx_byte <= 8'h28; return_state <= 16; state <= 100; end
                // Lệnh 0x0C: Display ON, Cursor OFF, Blink OFF
                16: begin tx_rs <= 0; tx_byte <= 8'h0C; return_state <= 17; state <= 100; end
                // Lệnh 0x06: Entry Mode Set (Tăng con trỏ sang phải)
                17: begin tx_rs <= 0; tx_byte <= 8'h06; return_state <= 18; state <= 100; end
                // Lệnh 0x01: Clear Display
                18: begin tx_rs <= 0; tx_byte <= 8'h01; return_state <= 19; state <= 100; end
                
                // Chờ Clear Display hoàn tất (Cần 2ms)
                19: if (timer < T_5MS) timer <= timer + 1; else begin timer <= 0; busy <= 0; state <= 20; end

                // ==========================================
                // PHẦN 2: CHỜ LỆNH TỪ ALU (IDLE STATE)
                // ==========================================
                20: begin
                        if (start_display) begin
                            busy <= 1; 
                            // Gửi lệnh 0x80: Đưa con trỏ về đầu dòng 1
                            tx_rs <= 0; tx_byte <= 8'h80; return_state <= 21; state <= 100;
                        end
                    end
                
                // ==========================================
                // PHẦN 3: IN CHUỖI "R: "
                // ==========================================
                21: begin tx_rs <= 1; tx_byte <= 8'h52; return_state <= 22; state <= 100; end // Chữ 'R'
                22: begin tx_rs <= 1; tx_byte <= 8'h3A; return_state <= 23; state <= 100; end // Dấu ':'
                23: begin tx_rs <= 1; tx_byte <= 8'h20; return_state <= 30; state <= 100; digit_idx <= 0; end // Dấu ' '

                // ==========================================
                // PHẦN 4: IN KẾT QUẢ 32-BIT (8 CHỮ SỐ HEX)
                // ==========================================
                30: begin
                        tx_rs <= 1; 
                        tx_byte <= hex2ascii(current_hex); // Chuyển Hex -> ASCII
                        return_state <= 31; 
                        state <= 100; // Nhảy vào Sub-routine gửi Byte
                    end
                31: begin
                        if (digit_idx < 7) begin
                            digit_idx <= digit_idx + 1;
                            state <= 30; // Lặp lại cho số tiếp theo
                        end else begin
                            busy <= 0;
                            state <= 20; // Xong, quay về chờ phép tính mới
                        end
                    end

                // ==========================================
                // SUB-ROUTINE: GỬI 1 BYTE CHẾ ĐỘ 4-BIT (State 100 -> 105)
                // ==========================================
                100: begin lcd_rs <= tx_rs; lcd_data <= tx_byte[7:4]; lcd_en <= 1; state <= 101; end // Gửi 4 bit cao
                101: begin lcd_en <= 0; timer <= 0; state <= 102; end
                102: if (timer < T_50US) timer <= timer + 1; else begin timer <= 0; state <= 103; end
                
                103: begin lcd_data <= tx_byte[3:0]; lcd_en <= 1; state <= 104; end // Gửi 4 bit thấp
                104: begin lcd_en <= 0; timer <= 0; state <= 105; end
                105: if (timer < T_50US) timer <= timer + 1; else begin timer <= 0; state <= return_state; end // Trở về vị trí gọi
                
                default: state <= 0;
            endcase
        end
    end
endmodule