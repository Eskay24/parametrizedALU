`timescale 1ns/10ps

// instruction_memory: word-addressed instruction store with a combinational
// read, addressed by the core's program counter.
//
// `address` is a byte address (the PC); the low two bits are ignored, so a
// misaligned PC fetches the word it falls inside. WORDS must be a power of
// two: addresses past the end wrap via bit truncation, like the data memory.
//
// Contents come from INIT_FILE (a $readmemh hex file, one 32-bit word per
// entry) if given, and/or from a testbench writing `words[...]` directly.
// Words that are never written read as X, which the core decodes as an
// unrecognized instruction (a NOP).

module instruction_memory #(
    parameter WORDS     = 1024,
    parameter INIT_FILE = ""
)(
    input  wire [31:0] address,
    output wire [31:0] instruction
);

    localparam INDEX_BITS = $clog2(WORDS);

    reg [31:0] words [0:WORDS-1];

    assign instruction = words[address[INDEX_BITS+1:2]];

    initial begin
        if (INIT_FILE != "")
            $readmemh(INIT_FILE, words);
    end

endmodule
