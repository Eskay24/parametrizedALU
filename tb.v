`timescale 1ns/10ps

module tb;
    reg clock; reg reset; reg [31:0] instruction;
    wire write_enable; wire [4:0] write_addr; wire [31:0] write_data;
    wire core_busy;
    wire retired_write_enable; wire [4:0] retired_write_addr; wire [31:0] retired_write_data;

    rv32_core dut (
        .clock(clock), .reset(reset), .instruction(instruction),
        .write_enable(write_enable), .write_addr(write_addr), .write_data(write_data),
        .core_busy(core_busy),
        .retired_write_enable(retired_write_enable), .retired_write_addr(retired_write_addr),
        .retired_write_data(retired_write_data)
    );

    initial begin clock = 0; forever #5 clock = ~clock; end

        initial begin
        $dumpfile("tb.vcd");
        $dumpvars(0,tb);
    end

    initial begin
        reset = 1; instruction = 0;
        @(posedge clock); #1; reset = 0;
        instruction = 32'h00500093;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("li   x1, 5           | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h00a00113;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("li   x2, 10          | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h002081b3;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("add  x3, x1, x2      | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'hffd00213;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("li   x4, -3          | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h001202b3;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("add  x5, x4, x1      | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h40110333;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("sub  x6, x2, x1      | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h402083b3;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("sub  x7, x1, x2      | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h0020e433;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("or   x8, x1, x2      | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h0020f4b3;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("and  x9, x1, x2      | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h0020c533;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("xor  x10, x1, x2     | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h4020e5b3;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("nor  x11, x1, x2     | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h4020f633;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("nand x12, x1, x2     | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h4020c6b3;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("xnor x13, x1, x2     | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h02208733;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("mul  x14, x1, x2     | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h02210833;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("mul  x16, x2, x2     | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h021148b3;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("div  x17, x2, x1     | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h0290c933;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("div  x18, x1, x9     | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h026749b3;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("div  x19, x14, x6    | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h0269ca33;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("div  x20, x19, x6    | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h02674ab3;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("div  x21, x14, x6    | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h015a8ab3;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("add  x21, x21, x21   | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h02630b33;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("mul  x22, x6, x6     | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h026b4bb3;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("div  x23, x22, x6    | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h02674c33;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("div  x24, x14, x6    | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h026c0cb3;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("mul  x25, x24, x6    | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h83000d13;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("li   x26, -2000      | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h00700d93;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("li   x27, 7          | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h03bd4e33;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("div  x28, x26, x27   | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        instruction = 32'h03adceb3;
        @(posedge clock); #1;
        while (core_busy) begin @(posedge clock); #1; end
        $display("div  x29, x27, x26   | we=%b addr=%0d data=%0d (0x%h)", retired_write_enable, retired_write_addr, $signed(retired_write_data), retired_write_data);
        $finish;
    end
endmodule
