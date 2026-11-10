`timescale 1ns/10ps

// rv32_core: RV32I(+M subset) core with a program counter, byte-addressable
// loads/stores, and multi-cycle MUL/DIV.
//
// Instructions
//   R-type   ADD SUB OR AND XOR            (real RV32I encodings)
//            NOR NAND XNOR                 (custom: same funct3 as OR/AND/XOR,
//                                           funct7 = 0100000, the same trick
//                                           RV32I uses to tell SUB from ADD)
//            MUL DIV                       (real RV32M encodings; DIV is true
//                                           signed division, truncating toward
//                                           zero, x/0 = -1, MIN_INT/-1 = MIN_INT)
//   I-type   ADDI                          ('li' is the pseudo-op ADDI rd,x0,imm)
//            LB LH LW LBU LHU              (load: rd = mem[rs1 + imm])
//   S-type   SB SH SW                      (store: mem[rs1 + imm] = rs2)
//   Anything else is treated as a NOP: no register or memory write, and the
//   PC still advances. (A trap/halt mechanism would be the real answer; there
//   is none yet.)
//
// Fetch and retirement
//   `pc` addresses the instruction memory, which returns the word at `pc`
//   combinationally on `instruction`. An instruction retires on exactly one
//   clock edge, and the PC advances to pc+4 on that edge:
//     - single-cycle instructions (everything except MUL/DIV): the edge on
//       which they are presented, which is also when their register or
//       memory write lands;
//     - MUL/DIV: the commit edge, one edge after mc_write_enable is set.
//   While a MUL/DIV is in flight the PC holds, so `instruction` stays stable.
//   Nothing retires, and no register or memory write happens, while `reset`
//   is asserted.
//
// Memory interface (see data_memory.v)
//   The effective address rs1 + imm is computed by the ALU (an ordinary ADD).
//   The memory is byte-addressed and little-endian, and a read always returns
//   the 4 bytes starting at `memory_address`, so:
//     SB/SH/SW  -> byte_enable 0001/0011/1111, write_data = rs2 (the memory
//                  puts write_data[7:0] at `memory_address`; no lane shifting)
//     LB/LH/LW  -> sign-extend byte0 / bytes[1:0] / take all 4 bytes
//     LBU/LHU   -> zero-extend byte0 / bytes[1:0]
//   Misaligned accesses are allowed: the memory is genuinely byte-addressed.
//
// MUL/DIV handshake
//   The ALU's MUL/DIV take ~32 cycles and need an explicit one-cycle `start`
//   (alu_start): launching on "opcode says MUL and state is IDLE" would
//   relaunch the instant a result is ready, because the opcode must stay
//   parked on MUL/DIV for out_mux to keep selecting the result.
//   alu_start fires only when a MUL/DIV is the current instruction, nothing is
//   in flight, and the previous one is not mid-commit (!mc_write_enable) --
//   after the commit edge the PC has moved on, so the instruction on the bus
//   is a genuinely new one, even if its encoding is identical.
//
//   mc_write_enable is a registered one-cycle commit pulse, so the register
//   file's write for a MUL/DIV lands one edge after it is set. core_busy is
//   mc_busy OR mc_write_enable so it stays high until that write has landed.
//
//   DIV sign handling: the ALU divider is unsigned, so operand_select feeds
//   it abs(rs1)/abs(rs2) and mc_div_negate (sign_a ^ sign_b, forced off for a
//   zero divisor, whose all-ones result is already right) negates the
//   quotient back at commit. MIN_INT/-1 needs no special case: abs(MIN_INT)
//   wraps to MIN_INT and the quotient comes out as MIN_INT with no negation.
//
// Observability
//   write_enable/write_addr/write_data are the live register-write bus. They
//   are combinational and, when rd is also a source register, they echo the
//   write's own effect after the edge (addi x8,x8,-696 reads back -1392 if
//   sampled late). retired_* are a registered copy of the bus, captured from
//   the same pre-edge values the register file's own write uses, so they are
//   immune to that echo; sample those, not the live bus.

module rv32_core #(
    parameter [31:0] RESET_PC = 32'h0000_0000
)(
    input  wire        clock,
    input  wire        reset,

    // instruction fetch
    output reg  [31:0] pc,
    input  wire [31:0] instruction,

    // data memory bus
    output wire [31:0] memory_address,
    output wire        memory_write_enable,
    output reg  [3:0]  memory_byte_enable,
    output wire [31:0] memory_write_data,
    input  wire [31:0] memory_read_data,

    // register write bus (live) and busy flag
    output reg         write_enable,
    output reg  [4:0]  write_addr,
    output reg  [31:0] write_data,
    output reg         core_busy,

    // register write bus (registered copy, one cycle later)
    output reg         retired_write_enable,
    output reg  [4:0]  retired_write_addr,
    output reg  [31:0] retired_write_data
);

    // ---------------------------------------------------------------------
    // Encodings
    // ---------------------------------------------------------------------
    localparam [6:0] OPCODE_LOAD   = 7'b0000011;
    localparam [6:0] OPCODE_OP_IMM = 7'b0010011;
    localparam [6:0] OPCODE_STORE  = 7'b0100011;
    localparam [6:0] OPCODE_OP     = 7'b0110011;

    // Decoded instruction class, 0-12. The ten ALU classes are numbered the
    // same as the ALU's own opcodes; ADDI/LOAD/STORE aren't ALU operations
    // (they drive the ALU with ADD) so they have no ALU opcode of their own.
    localparam [3:0] CLASS_ADD   = 4'd0;
    localparam [3:0] CLASS_SUB   = 4'd1;
    localparam [3:0] CLASS_OR    = 4'd2;
    localparam [3:0] CLASS_NOR   = 4'd3;
    localparam [3:0] CLASS_AND   = 4'd4;
    localparam [3:0] CLASS_NAND  = 4'd5;
    localparam [3:0] CLASS_XOR   = 4'd6;
    localparam [3:0] CLASS_XNOR  = 4'd7;
    localparam [3:0] CLASS_MUL   = 4'd8;
    localparam [3:0] CLASS_DIV   = 4'd9;
    localparam [3:0] CLASS_ADDI  = 4'd10;
    localparam [3:0] CLASS_LOAD  = 4'd11;
    localparam [3:0] CLASS_STORE = 4'd12;

    localparam [3:0] ALU_ADD  = 4'd0;
    localparam [3:0] ALU_SUB  = 4'd1;
    localparam [3:0] ALU_OR   = 4'd2;
    localparam [3:0] ALU_NOR  = 4'd3;
    localparam [3:0] ALU_AND  = 4'd4;
    localparam [3:0] ALU_NAND = 4'd5;
    localparam [3:0] ALU_XOR  = 4'd6;
    localparam [3:0] ALU_XNOR = 4'd7;
    localparam [3:0] ALU_MUL  = 4'd8;
    localparam [3:0] ALU_DIV  = 4'd9;

    // ---------------------------------------------------------------------
    // Instruction fields
    // ---------------------------------------------------------------------
    wire [6:0]  opcode = instruction[6:0];
    wire [4:0]  rd     = instruction[11:7];
    wire [2:0]  funct3 = instruction[14:12];
    wire [4:0]  rs1    = instruction[19:15];
    wire [4:0]  rs2    = instruction[24:20];
    wire [6:0]  funct7 = instruction[31:25];

    wire [31:0] imm_i  = {{20{instruction[31]}}, instruction[31:20]};
    wire [31:0] imm_s  = {{20{instruction[31]}}, instruction[31:25], instruction[11:7]};

    // ---------------------------------------------------------------------
    // Register file and ALU
    // ---------------------------------------------------------------------
    wire [4:0]  read_addr_port_a = rs1;
    wire [4:0]  read_addr_port_b = rs2;
    wire [31:0] read_data_port_a;
    wire [31:0] read_data_port_b;

    RegisterFile regfile_i0 (
        .clock(clock),
        .reset(reset),
        .write_enable(write_enable),
        .write_addr(write_addr),
        .write_data(write_data),
        .read_addr_port_a(read_addr_port_a),
        .read_data_port_a(read_data_port_a),
        .read_addr_port_b(read_addr_port_b),
        .read_data_port_b(read_data_port_b)
    );

    reg         alu_carry_in;
    reg  [3:0]  alu_opcode;
    reg  [31:0] alu_operand_a;
    reg  [31:0] alu_operand_b;
    wire [31:0] alu_result;
    wire        alu_busy;
    wire        alu_start;
    wire        alu_carry_out;
    wire        alu_negative;
    wire        alu_zero;
    wire        alu_overflow;

    alu alu_i0 (
        .data_in_1(alu_operand_a),
        .data_in_2(alu_operand_b),
        .carry_in(alu_carry_in),
        .operation_result(alu_result),
        .carry_out(alu_carry_out),
        .clock_signal(clock),
        .opcode(alu_opcode),
        .negative_flag(alu_negative),
        .zero_flag(alu_zero),
        .overflow_flag(alu_overflow),
        .busy(alu_busy),
        .start(alu_start),
        .reset(reset)
    );

    // Two's-complement negation, i.e. -value as a 32-bit pattern. Wraps for
    // MIN_INT (-MIN_INT == MIN_INT), which DIV's overflow case relies on.
    function [31:0] negate;
        input [31:0] value;
        begin
            negate = ~value + 32'd1;
        end
    endfunction

    // ---------------------------------------------------------------------
    // Decode
    //
    // instr_valid is False for anything unrecognized. It is needed because
    // instr_class is a single register: an unrecognized instruction has to
    // be told apart from a genuine ADD, or it would write a register.
    // ---------------------------------------------------------------------
    reg [3:0] instr_class;
    reg       instr_valid;

    always @* begin
        instr_valid = 1'b1;
        instr_class = CLASS_ADD;
        case (opcode)
            OPCODE_OP: begin
                case ({funct7, funct3})
                    {7'b0000000, 3'b000}: instr_class = CLASS_ADD;
                    {7'b0100000, 3'b000}: instr_class = CLASS_SUB;
                    {7'b0000000, 3'b110}: instr_class = CLASS_OR;
                    {7'b0000000, 3'b111}: instr_class = CLASS_AND;
                    {7'b0000000, 3'b100}: instr_class = CLASS_XOR;
                    {7'b0100000, 3'b110}: instr_class = CLASS_NOR;
                    {7'b0100000, 3'b111}: instr_class = CLASS_NAND;
                    {7'b0100000, 3'b100}: instr_class = CLASS_XNOR;
                    {7'b0000001, 3'b000}: instr_class = CLASS_MUL;
                    {7'b0000001, 3'b100}: instr_class = CLASS_DIV;
                    default:              instr_valid = 1'b0;
                endcase
            end
            OPCODE_OP_IMM: begin
                if (funct3 == 3'b000) instr_class = CLASS_ADDI;
                else                  instr_valid = 1'b0;
            end
            OPCODE_LOAD: begin
                case (funct3)
                    3'b000, 3'b001, 3'b010, 3'b100, 3'b101: instr_class = CLASS_LOAD;
                    default:                                instr_valid = 1'b0;
                endcase
            end
            OPCODE_STORE: begin
                case (funct3)
                    3'b000, 3'b001, 3'b010: instr_class = CLASS_STORE;
                    default:                instr_valid = 1'b0;
                endcase
            end
            default: instr_valid = 1'b0;
        endcase
    end

    wire multicycle_instruction = (instr_class == CLASS_MUL) || (instr_class == CLASS_DIV);

    // ---------------------------------------------------------------------
    // Multi-cycle (MUL/DIV) control
    // ---------------------------------------------------------------------
    reg        mc_busy;
    reg        mc_write_enable;
    reg        mc_div_negate;
    reg [3:0]  mc_op;
    reg [4:0]  mc_rd;

    assign alu_start = multicycle_instruction && !mc_busy && !mc_write_enable;

    always @(posedge clock) begin
        mc_write_enable <= 1'b0;                // one-cycle pulse
        if (reset) begin
            mc_busy       <= 1'b0;
            mc_div_negate <= 1'b0;
            mc_op         <= ALU_ADD;
            mc_rd         <= 5'd0;
        end
        else if (mc_busy) begin
            if (!alu_busy) begin
                // The ALU has finished and alu_result has settled; commit.
                mc_write_enable <= 1'b1;
                mc_busy         <= 1'b0;
            end
        end
        else if (alu_start) begin
            mc_busy       <= 1'b1;
            mc_op         <= (instr_class == CLASS_MUL) ? ALU_MUL : ALU_DIV;
            mc_rd         <= rd;
            mc_div_negate <= (instr_class == CLASS_DIV)
                          && (read_data_port_a[31] != read_data_port_b[31])
                          && (read_data_port_b != 32'd0);
        end
    end

    // ---------------------------------------------------------------------
    // Program counter
    //
    // Retires on the commit edge for MUL/DIV, otherwise on the edge the
    // instruction is presented (unless a MUL/DIV is launching or in flight).
    // ---------------------------------------------------------------------
    wire instruction_retiring = mc_write_enable
                             || (!mc_busy && !multicycle_instruction);

    always @(posedge clock) begin
        if (reset)
            pc <= RESET_PC;
        else if (instruction_retiring)
            pc <= pc + 32'd4;
    end

    // ---------------------------------------------------------------------
    // ALU operand selection
    // ---------------------------------------------------------------------
    always @* begin
        alu_carry_in  = 1'b0;
        alu_opcode    = ALU_ADD;
        alu_operand_a = read_data_port_a;
        alu_operand_b = read_data_port_b;

        if (mc_busy) begin
            // Hold the ALU's opcode on the in-flight operation.
            alu_opcode = mc_op;
        end
        else begin
            case (instr_class)
                CLASS_ADDI,
                CLASS_LOAD: begin                       // address / sum = rs1 + imm_i
                    alu_opcode    = ALU_ADD;
                    alu_operand_b = imm_i;
                end
                CLASS_STORE: begin                      // address = rs1 + imm_s
                    alu_opcode    = ALU_ADD;
                    alu_operand_b = imm_s;
                end
                CLASS_SUB:  alu_opcode = ALU_SUB;
                CLASS_OR:   alu_opcode = ALU_OR;
                CLASS_AND:  alu_opcode = ALU_AND;
                CLASS_XOR:  alu_opcode = ALU_XOR;
                CLASS_NOR:  alu_opcode = ALU_NOR;
                CLASS_NAND: alu_opcode = ALU_NAND;
                CLASS_XNOR: alu_opcode = ALU_XNOR;
                CLASS_MUL:  alu_opcode = ALU_MUL;
                CLASS_DIV: begin
                    // Unsigned divider: hand it the magnitudes. Only the
                    // launch edge matters; the ALU latches its own copies.
                    alu_opcode    = ALU_DIV;
                    alu_operand_a = read_data_port_a[31] ? negate(read_data_port_a) : read_data_port_a;
                    alu_operand_b = read_data_port_b[31] ? negate(read_data_port_b) : read_data_port_b;
                end
                default:    alu_opcode = ALU_ADD;       // ADD, or an unrecognized instruction
            endcase
        end
    end

    // ---------------------------------------------------------------------
    // Data memory interface
    // ---------------------------------------------------------------------
    assign memory_address      = alu_result;                       // rs1 + imm
    assign memory_write_enable = (instr_class == CLASS_STORE) && !reset;
    assign memory_write_data   = read_data_port_b;                 // rs2

    always @* begin
        case (funct3[1:0])
            2'b00:   memory_byte_enable = 4'b0001;                 // SB
            2'b01:   memory_byte_enable = 4'b0011;                 // SH
            default: memory_byte_enable = 4'b1111;                 // SW
        endcase
    end

    reg [31:0] load_value;
    always @* begin
        case (funct3)
            3'b000:  load_value = {{24{memory_read_data[7]}},  memory_read_data[7:0]};   // LB
            3'b001:  load_value = {{16{memory_read_data[15]}}, memory_read_data[15:0]};  // LH
            3'b100:  load_value = {24'd0, memory_read_data[7:0]};                        // LBU
            3'b101:  load_value = {16'd0, memory_read_data[15:0]};                       // LHU
            default: load_value = memory_read_data;                                      // LW
        endcase
    end

    // ---------------------------------------------------------------------
    // Register write bus
    // ---------------------------------------------------------------------
    always @* begin
        write_data = alu_result;

        if (mc_busy || mc_write_enable) begin
            write_addr   = mc_rd;
            write_enable = mc_write_enable;
            if ((mc_op == ALU_DIV) && mc_div_negate)
                write_data = negate(alu_result);
        end
        else begin
            write_addr   = rd;
            write_enable = instr_valid
                        && (instr_class != CLASS_MUL)
                        && (instr_class != CLASS_DIV)
                        && (instr_class != CLASS_STORE);
            if (instr_class == CLASS_LOAD)
                write_data = load_value;
        end

        if (reset)
            write_enable = 1'b0;

        core_busy = mc_busy || mc_write_enable;
    end

    always @(posedge clock) begin
        retired_write_enable <= write_enable;
        retired_write_addr   <= write_addr;
        retired_write_data   <= write_data;
    end

endmodule
