`timescale 1ns/10ps

// rv32_system: the core wired to its instruction memory and data memory.
//
//   core.pc          -> instruction_memory.address
//   instruction_memory.instruction -> core.instruction
//   core.memory_*    <-> data_memory
//
// The register-write bus of the core is left unconnected here; the retired_*
// copy is brought out (with pc and core_busy) so a testbench can watch
// execution.

module rv32_system #(
    parameter INSTRUCTION_MEMORY_WORDS = 1024,
    parameter INSTRUCTION_INIT_FILE    = "",
    parameter DATA_MEMORY_BYTES        = 4096,
    parameter [31:0] RESET_PC          = 32'h0000_0000
)(
    input  wire        clock,
    input  wire        reset,

    output wire [31:0] pc,
    output wire        core_busy,
    output wire        retired_write_enable,
    output wire [4:0]  retired_write_addr,
    output wire [31:0] retired_write_data
);

    wire [31:0] instruction;
    wire [31:0] memory_address;
    wire        memory_write_enable;
    wire [3:0]  memory_byte_enable;
    wire [31:0] memory_write_data;
    wire [31:0] memory_read_data;

    rv32_core #(.RESET_PC(RESET_PC)) core_i0 (
        .clock(clock),
        .reset(reset),
        .pc(pc),
        .instruction(instruction),
        .memory_address(memory_address),
        .memory_write_enable(memory_write_enable),
        .memory_byte_enable(memory_byte_enable),
        .memory_write_data(memory_write_data),
        .memory_read_data(memory_read_data),
        .write_enable(),
        .write_addr(),
        .write_data(),
        .core_busy(core_busy),
        .retired_write_enable(retired_write_enable),
        .retired_write_addr(retired_write_addr),
        .retired_write_data(retired_write_data)
    );

    instruction_memory #(
        .WORDS(INSTRUCTION_MEMORY_WORDS),
        .INIT_FILE(INSTRUCTION_INIT_FILE)
    ) instruction_memory_i0 (
        .address(pc),
        .instruction(instruction)
    );

    data_memory #(
        .MEM_SIZE_BYTES(DATA_MEMORY_BYTES),
        .ADDR_WIDTH(32),
        .DATA_WIDTH(32)
    ) data_memory_i0 (
        .clock(clock),
        .write_enable(memory_write_enable),
        .byte_enable(memory_byte_enable),
        .address(memory_address),
        .write_data(memory_write_data),
        .read_data(memory_read_data)
    );

endmodule
