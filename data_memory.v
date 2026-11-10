// data_memory: byte-addressable read/write memory.
//
// Storage is a true array of bytes, not a word array with byte logic bolted
// on — `address` is a byte address and can be any value, not just a
// word-aligned one. A write touches up to 4 consecutive bytes starting at
// `address`, gated per-byte by `byte_enable` (bit 0 = the byte at `address`,
// bit 1 = `address + 1`, and so on). A read always returns the 4 bytes
// starting at `address`, packed the same way. Byte/halfword loads and
// stores (LB/LH/LW, SB/SH/SW) are expected to be built on top of this by
// whatever issues `address` and `byte_enable` — this module only knows
// about bytes, not instruction semantics (e.g. it has no idea of sign
// extension, which is a load-instruction concern, not a memory concern).
//
// MEM_SIZE_BYTES must be a power of two: addresses outside the array wrap
// via truncation to the low ADDR_BITS, the same way a real address decoder
// drops the high bits rather than computing a modulo (which would need a
// divider in hardware).
//
// Synchronous write / combinational read, matching RegisterFile's existing
// convention. Deliberately has no reset: real data memory doesn't reset —
// it holds whatever was last written, the same way actual RAM does — only
// CPU registers (RegisterFile, the ALU's internal state) reset. Adding a
// reset here that clears the whole array would both misrepresent how real
// memory behaves and not synthesize sensibly to block RAM.

module data_memory #(
    parameter MEM_SIZE_BYTES = 4096,
    parameter ADDR_WIDTH     = 32,
    parameter DATA_WIDTH     = 32
)(
    input  wire                   clock,
    input  wire                   write_enable,
    input  wire [3:0]             byte_enable,
    input  wire [ADDR_WIDTH-1:0]  address,
    input  wire [DATA_WIDTH-1:0]  write_data,
    output wire [DATA_WIDTH-1:0]  read_data
);

    localparam ADDR_BITS = $clog2(MEM_SIZE_BYTES);

    reg [7:0] mem [0:MEM_SIZE_BYTES-1];

    wire [ADDR_BITS-1:0] base_index = address[ADDR_BITS-1:0];

    // Truncating index arithmetic (not address + k directly) so each byte
    // lane independently wraps within the array on its own, matching the
    // "address decoder drops high bits" wraparound behavior described above
    // — this keeps a write starting near the top of the array well-defined
    // instead of running off the end.
    wire [ADDR_BITS-1:0] index_byte0 = base_index;
    wire [ADDR_BITS-1:0] index_byte1 = base_index + 1'b1;
    wire [ADDR_BITS-1:0] index_byte2 = base_index + 2'b10;
    wire [ADDR_BITS-1:0] index_byte3 = base_index + 2'b11;

    always @(posedge clock) begin
        if (write_enable) begin
            if (byte_enable[0]) mem[index_byte0] <= write_data[7:0];
            if (byte_enable[1]) mem[index_byte1] <= write_data[15:8];
            if (byte_enable[2]) mem[index_byte2] <= write_data[23:16];
            if (byte_enable[3]) mem[index_byte3] <= write_data[31:24];
        end
    end

    assign read_data = {mem[index_byte3], mem[index_byte2], mem[index_byte1], mem[index_byte0]};

endmodule
