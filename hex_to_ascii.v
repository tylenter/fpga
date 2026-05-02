module hex_to_ascii (
    input      [3:0] hex,    // 4-bit nhị phân (0-15)
    output reg [7:0] ascii  // 8-bit mã ASCII của ký tự đó
);
    always @(*) begin
        if (hex <= 4'd9) 
            ascii = hex + 8'h30;      // 0-9 -> '0'-'9' (ASCII 0x30 - 0x39)
        else          
            ascii = hex + 8'h37;      // 10-15 (A-F) -> 'A'-'F' (ASCII 0x41 - 0x46)
    end
endmodule