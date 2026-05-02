// ============================================================
// Testbench: alu_tb
// Description: Kiểm tra tự động toàn bộ lệnh ALU RISC-V
//              So sánh kết quả với giá trị tham chiếu từ $signed/$unsigned
// ============================================================
`timescale 1ns/1ps
`include "alu_top.v"

module alu_tb;

    // --- DUT signals ---
    reg  [31:0] A, B;
    reg  [ 3:0] alu_ctrl;
    wire [31:0] Result;
    wire        Zero, Overflow;

    // --- Instantiate DUT ---
    alu_top dut (
        .A        (A),
        .B        (B),
        .alu_ctrl (alu_ctrl),
        .Result   (Result),
        .Zero     (Zero),
        .Overflow (Overflow)
    );

    // --- Biến đếm lỗi ---
    integer pass_count, fail_count;
    reg [31:0] expected;

    // --- Task kiểm tra ---
    task check;
        input [31:0] exp;
        input [127:0] test_name;
        begin
            expected = exp;
            #5; // chờ ổn định
            if (Result === exp) begin
                $display("PASS | %-20s | A=%08h B=%08h | Got=%08h", test_name, A, B, Result);
                pass_count = pass_count + 1;
            end else begin
                $display("FAIL | %-20s | A=%08h B=%08h | Expected=%08h Got=%08h", test_name, A, B, exp, Result);
                fail_count = fail_count + 1;
            end
        end
    endtask

    initial begin
        pass_count = 0;
        fail_count = 0;

        $display("========================================================");
        $display("          ALU RISC-V RV32I - Testbench                  ");
        $display("========================================================");

        // -----------------------------------------------
        // ADD (alu_ctrl = 4'b0000)
        // -----------------------------------------------
        $display("\n--- ADD ---");
        alu_ctrl = 4'b0000;

        A = 32'd10;   B = 32'd20;   check(32'd30,             "ADD pos+pos");
        A = 32'd0;    B = 32'd0;    check(32'd0,              "ADD zero+zero");
        A = 32'hFFFFFFFF; B = 32'd1; check(32'd0,             "ADD overflow wrap");
        A = 32'h7FFFFFFF; B = 32'd1; check(32'h80000000,      "ADD signed overflow");
        A = 32'hFFFFFFFF; B = 32'hFFFFFFFF; check(32'hFFFFFFFE, "ADD neg+neg");

        // -----------------------------------------------
        // SUB (alu_ctrl = 4'b0001)
        // -----------------------------------------------
        $display("\n--- SUB ---");
        alu_ctrl = 4'b0001;

        A = 32'd30;   B = 32'd10;   check(32'd20,             "SUB pos-pos");
        A = 32'd10;   B = 32'd30;   check(32'hFFFFFFEC,       "SUB negative result");
        A = 32'd0;    B = 32'd0;    check(32'd0,              "SUB zero");
        A = 32'h80000000; B = 32'd1; check(32'h7FFFFFFF,      "SUB signed overflow");

        // -----------------------------------------------
        // AND (alu_ctrl = 4'b0010)
        // -----------------------------------------------
        $display("\n--- AND ---");
        alu_ctrl = 4'b0010;

        A = 32'hFF00FF00; B = 32'h0F0F0F0F; check(32'h0F000F00, "AND mask");
        A = 32'hFFFFFFFF; B = 32'h12345678; check(32'h12345678, "AND all-ones");
        A = 32'h00000000; B = 32'hFFFFFFFF; check(32'h00000000, "AND all-zeros");

        // -----------------------------------------------
        // OR (alu_ctrl = 4'b0011)
        // -----------------------------------------------
        $display("\n--- OR ---");
        alu_ctrl = 4'b0011;

        A = 32'hF0F0F0F0; B = 32'h0F0F0F0F; check(32'hFFFFFFFF, "OR complement");
        A = 32'h00000000; B = 32'h12345678; check(32'h12345678, "OR zero");
        A = 32'hFFFFFFFF; B = 32'h00000000; check(32'hFFFFFFFF, "OR all-ones");

        // -----------------------------------------------
        // XOR (alu_ctrl = 4'b0100)
        // -----------------------------------------------
        $display("\n--- XOR ---");
        alu_ctrl = 4'b0100;

        A = 32'hFFFFFFFF; B = 32'hFFFFFFFF; check(32'h00000000, "XOR same");
        A = 32'hAAAAAAAA; B = 32'h55555555; check(32'hFFFFFFFF, "XOR complement");
        A = 32'h12345678; B = 32'h00000000; check(32'h12345678, "XOR zero");

        // -----------------------------------------------
        // SLL (alu_ctrl = 4'b0101)
        // -----------------------------------------------
        $display("\n--- SLL ---");
        alu_ctrl = 4'b0101;

        A = 32'h00000001; B = 32'd4;  check(32'h00000010, "SLL 1<<4");
        A = 32'h00000001; B = 32'd31; check(32'h80000000, "SLL 1<<31");
        A = 32'hFFFFFFFF; B = 32'd8;  check(32'hFFFFFF00, "SLL ff<<8");
        A = 32'h12345678; B = 32'd0;  check(32'h12345678, "SLL shift 0");

        // -----------------------------------------------
        // SRL (alu_ctrl = 4'b0110)
        // -----------------------------------------------
        $display("\n--- SRL ---");
        alu_ctrl = 4'b0110;

        A = 32'h80000000; B = 32'd1;  check(32'h40000000, "SRL MSB>>1 logical");
        A = 32'hFFFFFFFF; B = 32'd8;  check(32'h00FFFFFF, "SRL ff>>8");
        A = 32'h12345678; B = 32'd4;  check(32'h01234567, "SRL >>4");
        A = 32'h12345678; B = 32'd0;  check(32'h12345678, "SRL shift 0");

        // -----------------------------------------------
        // SRA (alu_ctrl = 4'b0111)
        // -----------------------------------------------
        $display("\n--- SRA ---");
        alu_ctrl = 4'b0111;

        A = 32'h80000000; B = 32'd1;  check(32'hC0000000, "SRA neg>>1");
        A = 32'hFFFFFFFF; B = 32'd8;  check(32'hFFFFFFFF, "SRA -1>>8");
        A = 32'h7FFFFFFF; B = 32'd1;  check(32'h3FFFFFFF, "SRA pos>>1");
        A = 32'hF0000000; B = 32'd4;  check(32'hFF000000, "SRA neg>>4");

        // -----------------------------------------------
        // SLT (alu_ctrl = 4'b1000)
        // -----------------------------------------------
        $display("\n--- SLT (signed) ---");
        alu_ctrl = 4'b1000;

        A = 32'd5;        B = 32'd10;       check(32'd1, "SLT 5<10");
        A = 32'd10;       B = 32'd5;        check(32'd0, "SLT 10<5");
        A = 32'd5;        B = 32'd5;        check(32'd0, "SLT 5<5 eq");
        A = 32'hFFFFFFFF; B = 32'd0;        check(32'd1, "SLT -1<0");
        A = 32'd0;        B = 32'hFFFFFFFF; check(32'd0, "SLT 0<-1");
        A = 32'h80000000; B = 32'h7FFFFFFF; check(32'd1, "SLT MIN<MAX");

        // -----------------------------------------------
        // SLTU (alu_ctrl = 4'b1001)
        // -----------------------------------------------
        $display("\n--- SLTU (unsigned) ---");
        alu_ctrl = 4'b1001;

        A = 32'd5;        B = 32'd10;       check(32'd1, "SLTU 5<10");
        A = 32'd10;       B = 32'd5;        check(32'd0, "SLTU 10<5");
        A = 32'd5;        B = 32'd5;        check(32'd0, "SLTU 5=5");
        A = 32'h00000000; B = 32'hFFFFFFFF; check(32'd1, "SLTU 0<MAX_U");
        A = 32'hFFFFFFFF; B = 32'h00000001; check(32'd0, "SLTU MAX_U<1");

        // -----------------------------------------------
        // Kiểm tra cờ Zero
        // -----------------------------------------------
        $display("\n--- Zero flag ---");
        alu_ctrl = 4'b0001; // SUB
        A = 32'd42; B = 32'd42;
        #5;
        if (Zero === 1'b1)
            $display("PASS | Zero flag set when Result=0");
        else
            $display("FAIL | Zero flag NOT set when Result=0");

        A = 32'd42; B = 32'd0;
        #5;
        if (Zero === 1'b0)
            $display("PASS | Zero flag clear when Result!=0");
        else
            $display("FAIL | Zero flag set incorrectly");

        // -----------------------------------------------
        // Tổng kết
        // -----------------------------------------------
        $display("\n========================================================");
        $display("  PASS: %0d   FAIL: %0d   TOTAL: %0d", pass_count, fail_count, pass_count+fail_count);
        $display("========================================================");

        if (fail_count == 0)
            $display("  >> TẤT CẢ TEST PASSED! ALU hoạt động đúng.");
        else
            $display("  >> CÓ %0d TEST FAILED! Kiểm tra lại RTL.", fail_count);

        $finish;
    end

    // Dump waveform (tương thích Gowin simulation / ModelSim / Icarus)
    initial begin
        $dumpfile("alu_wave.vcd");
        $dumpvars(0, alu_tb);
    end

endmodule
