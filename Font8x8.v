// ============================================================
// Module: font8x8 - Font ROM 8x8 pixel
// Hỗ trợ: 0-9, A-F, space, =, >, <, +, -, *, /, %, &, |, ^
// ============================================================
module font8x8 (
    input      [6:0] char_code,
    input      [2:0] row,
    output reg [7:0] pixels
);
    always @(*) begin
        case ({char_code, row})
            // Space 0x20
            {7'h20,3'd0}:pixels=8'h00; {7'h20,3'd1}:pixels=8'h00;
            {7'h20,3'd2}:pixels=8'h00; {7'h20,3'd3}:pixels=8'h00;
            {7'h20,3'd4}:pixels=8'h00; {7'h20,3'd5}:pixels=8'h00;
            {7'h20,3'd6}:pixels=8'h00; {7'h20,3'd7}:pixels=8'h00;
            // 0x30 = '0'
            {7'h30,3'd0}:pixels=8'h3C; {7'h30,3'd1}:pixels=8'h66;
            {7'h30,3'd2}:pixels=8'h6E; {7'h30,3'd3}:pixels=8'h76;
            {7'h30,3'd4}:pixels=8'h66; {7'h30,3'd5}:pixels=8'h66;
            {7'h30,3'd6}:pixels=8'h3C; {7'h30,3'd7}:pixels=8'h00;
            // '1'
            {7'h31,3'd0}:pixels=8'h18; {7'h31,3'd1}:pixels=8'h38;
            {7'h31,3'd2}:pixels=8'h18; {7'h31,3'd3}:pixels=8'h18;
            {7'h31,3'd4}:pixels=8'h18; {7'h31,3'd5}:pixels=8'h18;
            {7'h31,3'd6}:pixels=8'h7E; {7'h31,3'd7}:pixels=8'h00;
            // '2'
            {7'h32,3'd0}:pixels=8'h3C; {7'h32,3'd1}:pixels=8'h66;
            {7'h32,3'd2}:pixels=8'h06; {7'h32,3'd3}:pixels=8'h0C;
            {7'h32,3'd4}:pixels=8'h18; {7'h32,3'd5}:pixels=8'h30;
            {7'h32,3'd6}:pixels=8'h7E; {7'h32,3'd7}:pixels=8'h00;
            // '3'
            {7'h33,3'd0}:pixels=8'h3C; {7'h33,3'd1}:pixels=8'h66;
            {7'h33,3'd2}:pixels=8'h06; {7'h33,3'd3}:pixels=8'h1C;
            {7'h33,3'd4}:pixels=8'h06; {7'h33,3'd5}:pixels=8'h66;
            {7'h33,3'd6}:pixels=8'h3C; {7'h33,3'd7}:pixels=8'h00;
            // '4'
            {7'h34,3'd0}:pixels=8'h0C; {7'h34,3'd1}:pixels=8'h1C;
            {7'h34,3'd2}:pixels=8'h3C; {7'h34,3'd3}:pixels=8'h6C;
            {7'h34,3'd4}:pixels=8'h7E; {7'h34,3'd5}:pixels=8'h0C;
            {7'h34,3'd6}:pixels=8'h0C; {7'h34,3'd7}:pixels=8'h00;
            // '5'
            {7'h35,3'd0}:pixels=8'h7E; {7'h35,3'd1}:pixels=8'h60;
            {7'h35,3'd2}:pixels=8'h7C; {7'h35,3'd3}:pixels=8'h06;
            {7'h35,3'd4}:pixels=8'h06; {7'h35,3'd5}:pixels=8'h66;
            {7'h35,3'd6}:pixels=8'h3C; {7'h35,3'd7}:pixels=8'h00;
            // '6'
            {7'h36,3'd0}:pixels=8'h1C; {7'h36,3'd1}:pixels=8'h30;
            {7'h36,3'd2}:pixels=8'h60; {7'h36,3'd3}:pixels=8'h7C;
            {7'h36,3'd4}:pixels=8'h66; {7'h36,3'd5}:pixels=8'h66;
            {7'h36,3'd6}:pixels=8'h3C; {7'h36,3'd7}:pixels=8'h00;
            // '7'
            {7'h37,3'd0}:pixels=8'h7E; {7'h37,3'd1}:pixels=8'h06;
            {7'h37,3'd2}:pixels=8'h0C; {7'h37,3'd3}:pixels=8'h18;
            {7'h37,3'd4}:pixels=8'h18; {7'h37,3'd5}:pixels=8'h18;
            {7'h37,3'd6}:pixels=8'h18; {7'h37,3'd7}:pixels=8'h00;
            // '8'
            {7'h38,3'd0}:pixels=8'h3C; {7'h38,3'd1}:pixels=8'h66;
            {7'h38,3'd2}:pixels=8'h66; {7'h38,3'd3}:pixels=8'h3C;
            {7'h38,3'd4}:pixels=8'h66; {7'h38,3'd5}:pixels=8'h66;
            {7'h38,3'd6}:pixels=8'h3C; {7'h38,3'd7}:pixels=8'h00;
            // '9'
            {7'h39,3'd0}:pixels=8'h3C; {7'h39,3'd1}:pixels=8'h66;
            {7'h39,3'd2}:pixels=8'h66; {7'h39,3'd3}:pixels=8'h3E;
            {7'h39,3'd4}:pixels=8'h06; {7'h39,3'd5}:pixels=8'h0C;
            {7'h39,3'd6}:pixels=8'h38; {7'h39,3'd7}:pixels=8'h00;
            // 'A' 0x41
            {7'h41,3'd0}:pixels=8'h18; {7'h41,3'd1}:pixels=8'h3C;
            {7'h41,3'd2}:pixels=8'h66; {7'h41,3'd3}:pixels=8'h7E;
            {7'h41,3'd4}:pixels=8'h66; {7'h41,3'd5}:pixels=8'h66;
            {7'h41,3'd6}:pixels=8'h66; {7'h41,3'd7}:pixels=8'h00;
            // 'B' 0x42
            {7'h42,3'd0}:pixels=8'h7C; {7'h42,3'd1}:pixels=8'h66;
            {7'h42,3'd2}:pixels=8'h66; {7'h42,3'd3}:pixels=8'h7C;
            {7'h42,3'd4}:pixels=8'h66; {7'h42,3'd5}:pixels=8'h66;
            {7'h42,3'd6}:pixels=8'h7C; {7'h42,3'd7}:pixels=8'h00;
            // 'C' 0x43
            {7'h43,3'd0}:pixels=8'h3C; {7'h43,3'd1}:pixels=8'h66;
            {7'h43,3'd2}:pixels=8'h60; {7'h43,3'd3}:pixels=8'h60;
            {7'h43,3'd4}:pixels=8'h60; {7'h43,3'd5}:pixels=8'h66;
            {7'h43,3'd6}:pixels=8'h3C; {7'h43,3'd7}:pixels=8'h00;
            // 'D' 0x44
            {7'h44,3'd0}:pixels=8'h78; {7'h44,3'd1}:pixels=8'h6C;
            {7'h44,3'd2}:pixels=8'h66; {7'h44,3'd3}:pixels=8'h66;
            {7'h44,3'd4}:pixels=8'h66; {7'h44,3'd5}:pixels=8'h6C;
            {7'h44,3'd6}:pixels=8'h78; {7'h44,3'd7}:pixels=8'h00;
            // 'E' 0x45
            {7'h45,3'd0}:pixels=8'h7E; {7'h45,3'd1}:pixels=8'h60;
            {7'h45,3'd2}:pixels=8'h60; {7'h45,3'd3}:pixels=8'h78;
            {7'h45,3'd4}:pixels=8'h60; {7'h45,3'd5}:pixels=8'h60;
            {7'h45,3'd6}:pixels=8'h7E; {7'h45,3'd7}:pixels=8'h00;
            // 'F' 0x46
            {7'h46,3'd0}:pixels=8'h7E; {7'h46,3'd1}:pixels=8'h60;
            {7'h46,3'd2}:pixels=8'h60; {7'h46,3'd3}:pixels=8'h78;
            {7'h46,3'd4}:pixels=8'h60; {7'h46,3'd5}:pixels=8'h60;
            {7'h46,3'd6}:pixels=8'h60; {7'h46,3'd7}:pixels=8'h00;
            // 'L' 0x4C
            {7'h4C,3'd0}:pixels=8'h60; {7'h4C,3'd1}:pixels=8'h60;
            {7'h4C,3'd2}:pixels=8'h60; {7'h4C,3'd3}:pixels=8'h60;
            {7'h4C,3'd4}:pixels=8'h60; {7'h4C,3'd5}:pixels=8'h60;
            {7'h4C,3'd6}:pixels=8'h7E; {7'h4C,3'd7}:pixels=8'h00;
            // 'M' 0x4D
            {7'h4D,3'd0}:pixels=8'h63; {7'h4D,3'd1}:pixels=8'h77;
            {7'h4D,3'd2}:pixels=8'h7F; {7'h4D,3'd3}:pixels=8'h6B;
            {7'h4D,3'd4}:pixels=8'h63; {7'h4D,3'd5}:pixels=8'h63;
            {7'h4D,3'd6}:pixels=8'h63; {7'h4D,3'd7}:pixels=8'h00;
            // 'O' 0x4F
            {7'h4F,3'd0}:pixels=8'h3C; {7'h4F,3'd1}:pixels=8'h66;
            {7'h4F,3'd2}:pixels=8'h66; {7'h4F,3'd3}:pixels=8'h66;
            {7'h4F,3'd4}:pixels=8'h66; {7'h4F,3'd5}:pixels=8'h66;
            {7'h4F,3'd6}:pixels=8'h3C; {7'h4F,3'd7}:pixels=8'h00;
            // 'P' 0x50
            {7'h50,3'd0}:pixels=8'h7C; {7'h50,3'd1}:pixels=8'h66;
            {7'h50,3'd2}:pixels=8'h66; {7'h50,3'd3}:pixels=8'h7C;
            {7'h50,3'd4}:pixels=8'h60; {7'h50,3'd5}:pixels=8'h60;
            {7'h50,3'd6}:pixels=8'h60; {7'h50,3'd7}:pixels=8'h00;
            // 'R' 0x52
            {7'h52,3'd0}:pixels=8'h7C; {7'h52,3'd1}:pixels=8'h66;
            {7'h52,3'd2}:pixels=8'h66; {7'h52,3'd3}:pixels=8'h7C;
            {7'h52,3'd4}:pixels=8'h6C; {7'h52,3'd5}:pixels=8'h66;
            {7'h52,3'd6}:pixels=8'h66; {7'h52,3'd7}:pixels=8'h00;
            // 'S' 0x53
            {7'h53,3'd0}:pixels=8'h3C; {7'h53,3'd1}:pixels=8'h66;
            {7'h53,3'd2}:pixels=8'h60; {7'h53,3'd3}:pixels=8'h3C;
            {7'h53,3'd4}:pixels=8'h06; {7'h53,3'd5}:pixels=8'h66;
            {7'h53,3'd6}:pixels=8'h3C; {7'h53,3'd7}:pixels=8'h00;
            // 'T' 0x54
            {7'h54,3'd0}:pixels=8'h7E; {7'h54,3'd1}:pixels=8'h18;
            {7'h54,3'd2}:pixels=8'h18; {7'h54,3'd3}:pixels=8'h18;
            {7'h54,3'd4}:pixels=8'h18; {7'h54,3'd5}:pixels=8'h18;
            {7'h54,3'd6}:pixels=8'h18; {7'h54,3'd7}:pixels=8'h00;
            // 'U' 0x55
            {7'h55,3'd0}:pixels=8'h66; {7'h55,3'd1}:pixels=8'h66;
            {7'h55,3'd2}:pixels=8'h66; {7'h55,3'd3}:pixels=8'h66;
            {7'h55,3'd4}:pixels=8'h66; {7'h55,3'd5}:pixels=8'h66;
            {7'h55,3'd6}:pixels=8'h3C; {7'h55,3'd7}:pixels=8'h00;
            // 'X' 0x58
            {7'h58,3'd0}:pixels=8'h66; {7'h58,3'd1}:pixels=8'h66;
            {7'h58,3'd2}:pixels=8'h3C; {7'h58,3'd3}:pixels=8'h18;
            {7'h58,3'd4}:pixels=8'h3C; {7'h58,3'd5}:pixels=8'h66;
            {7'h58,3'd6}:pixels=8'h66; {7'h58,3'd7}:pixels=8'h00;
            // '+' 0x2B
            {7'h2B,3'd0}:pixels=8'h00; {7'h2B,3'd1}:pixels=8'h18;
            {7'h2B,3'd2}:pixels=8'h18; {7'h2B,3'd3}:pixels=8'h7E;
            {7'h2B,3'd4}:pixels=8'h18; {7'h2B,3'd5}:pixels=8'h18;
            {7'h2B,3'd6}:pixels=8'h00; {7'h2B,3'd7}:pixels=8'h00;
            // '-' 0x2D
            {7'h2D,3'd0}:pixels=8'h00; {7'h2D,3'd1}:pixels=8'h00;
            {7'h2D,3'd2}:pixels=8'h00; {7'h2D,3'd3}:pixels=8'h7E;
            {7'h2D,3'd4}:pixels=8'h00; {7'h2D,3'd5}:pixels=8'h00;
            {7'h2D,3'd6}:pixels=8'h00; {7'h2D,3'd7}:pixels=8'h00;
            // '*' 0x2A
            {7'h2A,3'd0}:pixels=8'h00; {7'h2A,3'd1}:pixels=8'h66;
            {7'h2A,3'd2}:pixels=8'h3C; {7'h2A,3'd3}:pixels=8'hFF;
            {7'h2A,3'd4}:pixels=8'h3C; {7'h2A,3'd5}:pixels=8'h66;
            {7'h2A,3'd6}:pixels=8'h00; {7'h2A,3'd7}:pixels=8'h00;
            // '/' 0x2F
            {7'h2F,3'd0}:pixels=8'h02; {7'h2F,3'd1}:pixels=8'h06;
            {7'h2F,3'd2}:pixels=8'h0C; {7'h2F,3'd3}:pixels=8'h18;
            {7'h2F,3'd4}:pixels=8'h30; {7'h2F,3'd5}:pixels=8'h60;
            {7'h2F,3'd6}:pixels=8'h40; {7'h2F,3'd7}:pixels=8'h00;
            // '=' 0x3D
            {7'h3D,3'd0}:pixels=8'h00; {7'h3D,3'd1}:pixels=8'h00;
            {7'h3D,3'd2}:pixels=8'h7E; {7'h3D,3'd3}:pixels=8'h00;
            {7'h3D,3'd4}:pixels=8'h7E; {7'h3D,3'd5}:pixels=8'h00;
            {7'h3D,3'd6}:pixels=8'h00; {7'h3D,3'd7}:pixels=8'h00;
            // '>' 0x3E
            {7'h3E,3'd0}:pixels=8'h40; {7'h3E,3'd1}:pixels=8'h60;
            {7'h3E,3'd2}:pixels=8'h70; {7'h3E,3'd3}:pixels=8'h78;
            {7'h3E,3'd4}:pixels=8'h70; {7'h3E,3'd5}:pixels=8'h60;
            {7'h3E,3'd6}:pixels=8'h40; {7'h3E,3'd7}:pixels=8'h00;
            // '<' 0x3C (dùng cho SLT)
            {7'h3C,3'd0}:pixels=8'h02; {7'h3C,3'd1}:pixels=8'h06;
            {7'h3C,3'd2}:pixels=8'h0E; {7'h3C,3'd3}:pixels=8'h1E;
            {7'h3C,3'd4}:pixels=8'h0E; {7'h3C,3'd5}:pixels=8'h06;
            {7'h3C,3'd6}:pixels=8'h02; {7'h3C,3'd7}:pixels=8'h00;
            // '%' 0x25
            {7'h25,3'd0}:pixels=8'h62; {7'h25,3'd1}:pixels=8'h64;
            {7'h25,3'd2}:pixels=8'h08; {7'h25,3'd3}:pixels=8'h10;
            {7'h25,3'd4}:pixels=8'h26; {7'h25,3'd5}:pixels=8'h46;
            {7'h25,3'd6}:pixels=8'h00; {7'h25,3'd7}:pixels=8'h00;
            // '&' 0x26
            {7'h26,3'd0}:pixels=8'h38; {7'h26,3'd1}:pixels=8'h6C;
            {7'h26,3'd2}:pixels=8'h68; {7'h26,3'd3}:pixels=8'h36;
            {7'h26,3'd4}:pixels=8'h6E; {7'h26,3'd5}:pixels=8'h66;
            {7'h26,3'd6}:pixels=8'h3B; {7'h26,3'd7}:pixels=8'h00;
            // '|' 0x7C
            {7'h7C,3'd0}:pixels=8'h18; {7'h7C,3'd1}:pixels=8'h18;
            {7'h7C,3'd2}:pixels=8'h18; {7'h7C,3'd3}:pixels=8'h18;
            {7'h7C,3'd4}:pixels=8'h18; {7'h7C,3'd5}:pixels=8'h18;
            {7'h7C,3'd6}:pixels=8'h18; {7'h7C,3'd7}:pixels=8'h00;
            // '^' 0x5E
            {7'h5E,3'd0}:pixels=8'h18; {7'h5E,3'd1}:pixels=8'h3C;
            {7'h5E,3'd2}:pixels=8'h66; {7'h5E,3'd3}:pixels=8'h00;
            {7'h5E,3'd4}:pixels=8'h00; {7'h5E,3'd5}:pixels=8'h00;
            {7'h5E,3'd6}:pixels=8'h00; {7'h5E,3'd7}:pixels=8'h00;
            // '_' 0x5F (dùng cho cursor)
            {7'h5F,3'd0}:pixels=8'h00; {7'h5F,3'd1}:pixels=8'h00;
            {7'h5F,3'd2}:pixels=8'h00; {7'h5F,3'd3}:pixels=8'h00;
            {7'h5F,3'd4}:pixels=8'h00; {7'h5F,3'd5}:pixels=8'h00;
            {7'h5F,3'd6}:pixels=8'hFF; {7'h5F,3'd7}:pixels=8'h00;
            // '?' 0x3F (ERR)
            {7'h3F,3'd0}:pixels=8'h3C; {7'h3F,3'd1}:pixels=8'h66;
            {7'h3F,3'd2}:pixels=8'h06; {7'h3F,3'd3}:pixels=8'h0C;
            {7'h3F,3'd4}:pixels=8'h18; {7'h3F,3'd5}:pixels=8'h00;
            {7'h3F,3'd6}:pixels=8'h18; {7'h3F,3'd7}:pixels=8'h00;
            default: pixels=8'h00;
        endcase
    end
endmodule