module uart_rx #(
    parameter CLK_FREQ = 27_000_000,
    parameter BAUD     = 9600
)(
    input        clk,
    input        rst_n,
    input        rx,
    output reg [7:0] data,
    output reg   valid
);
    localparam DIVIDER      = CLK_FREQ / BAUD; 
    localparam HALF_DIVIDER = DIVIDER / 2;

    reg [15:0] clk_cnt; // Nâng lên 16-bit để đếm tới ~2812
    reg [3:0]  bit_cnt;
    reg [7:0]  shift_reg;
    reg        receiving;
    reg        rx_sync0, rx_sync1;

    // Khối đồng bộ hóa tín hiệu rx chống Metastability
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_sync0 <= 1'b1; rx_sync1 <= 1'b1;
        end else begin
            rx_sync0 <= rx; rx_sync1 <= rx_sync0;
        end
    end

    // Máy trạng thái nhận UART
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            receiving <= 1'b0; bit_cnt <= 4'd0; clk_cnt <= 16'd0;
            valid <= 1'b0; data <= 8'd0;
        end else begin
            valid <= 1'b0; // Luôn hạ cờ valid sau 1 xung nhịp
            
            if (!receiving) begin
                // Chờ sườn xuống của Start bit
                if (!rx_sync1) begin
                    receiving <= 1'b1; bit_cnt <= 4'd0; clk_cnt <= 16'd0;
                end
            end else begin
                if (clk_cnt < DIVIDER - 1) begin
                    clk_cnt <= clk_cnt + 16'd1;
                end else begin
                    clk_cnt <= 16'd0;
                    
                    if (bit_cnt == 4'd0) begin
                        // bit_cnt = 0: Đây là lúc lấy mẫu ở GIỮA Start bit
                        clk_cnt <= HALF_DIVIDER; // Đẩy bộ đếm dịch đi nửa nhịp
                        bit_cnt <= bit_cnt + 4'd1;
                    end else if (bit_cnt <= 4'd8) begin
                        // bit_cnt từ 1 đến 8: Lấy mẫu 8 bit dữ liệu
                        shift_reg <= {rx_sync1, shift_reg[7:1]};
                        bit_cnt   <= bit_cnt + 4'd1;
                    end else begin
                        // bit_cnt = 9: Trạng thái kiểm tra Stop bit
                        if (rx_sync1 == 1'b1) begin 
                            data <= shift_reg; 
                            valid <= 1'b1; // Chỉ kích hoạt khi Stop bit đúng
                        end
                        receiving <= 1'b0; // Kết thúc 1 frame
                    end
                end
            end
        end
    end
endmodule