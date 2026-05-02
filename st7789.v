// ============================================================
// Module: st7789 - SPI driver cho màn hình TFT ST7789
// ============================================================
module st7789 #(
    parameter CLK_FREQ = 27_000_000
)(
    input         clk,
    input         rst_n,
    output reg    sck,
    output reg    sda,
    output reg    res,
    output reg    dc,
    input         cmd_valid,
    input         dat_valid,
    input  [7:0]  byte_in,
    output reg    busy,
    output reg    done
);
    localparam DIV = 2;
    localparam [19:0] T_RST = CLK_FREQ / 100;

    reg [7:0]  shift;
    reg [3:0]  bit_cnt;
    reg [3:0]  div_cnt;
    reg [1:0]  state;
    reg [19:0] rst_cnt;
    reg [1:0]  rst_state;
    reg        ready;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            res<=0; rst_cnt<=0; rst_state<=0; ready<=0;
        end else begin
            case (rst_state)
                0: begin res<=0; rst_cnt<=T_RST; rst_state<=1; end
                1: if (rst_cnt==0) begin res<=1; rst_cnt<=T_RST; rst_state<=2; end
                   else rst_cnt<=rst_cnt-1;
                2: if (rst_cnt==0) begin ready<=1; rst_state<=3; end
                   else rst_cnt<=rst_cnt-1;
                3: ready<=1;
            endcase
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sck<=1; sda<=0; dc<=0; busy<=0; done<=0;
            shift<=0; bit_cnt<=0; div_cnt<=0; state<=0;
        end else begin
            done <= 0;
            case (state)
                0: begin
                    sck <= 1;
                    if (ready && (cmd_valid || dat_valid)) begin
                        dc    <= dat_valid ? 1'b1 : 1'b0;
                        shift <= byte_in;
                        bit_cnt <= 8;
                        div_cnt <= DIV;
                        busy  <= 1;
                        state <= 1;
                    end
                end
                1: if (div_cnt==0) begin
                    sck<=0; sda<=shift[7]; shift<={shift[6:0],1'b0};
                    div_cnt<=DIV; state<=2;
                end else div_cnt<=div_cnt-1;
                2: if (div_cnt==0) begin
                    sck<=1; bit_cnt<=bit_cnt-1; div_cnt<=DIV;
                    if (bit_cnt==1) state<=3;
                    else state<=1;
                end else div_cnt<=div_cnt-1;
                3: begin busy<=0; done<=1; state<=0; end
            endcase
        end
    end
endmodule