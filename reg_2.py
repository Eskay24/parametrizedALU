from myhdl import *

@block
def RegisterFile(
        clock, reset,
        write_enable, write_addr, write_data,
        read_addr_port_a, read_data_port_a,
        read_addr_port_b, read_data_port_b,
        NUM_REGISTERS=8, DATA_WIDTH=8):
    """
    Synchronous register file with:
      - 1 synchronous  write port
      - 2 asynchronous read ports
      - synchronous active-high reset
      - register 0 hardwired to 0
    """

    ADDR_WIDTH  = (NUM_REGISTERS - 1).bit_length()
    register_array = [Signal(intbv(0)[DATA_WIDTH:]) for _ in range(NUM_REGISTERS)]

    # ── Write port (synchronous) ──────────────────────────────────────────────
    @always(clock.posedge)
    def synchronous_write():
        if reset == 1:
            for reg_index in range(NUM_REGISTERS):
                register_array[reg_index].next = 0
        elif write_enable == 1:
            if write_addr != 0:        # register 0 is hardwired to 0
                register_array[write_addr].next = write_data

    # ── Read port A (asynchronous) ────────────────────────────────────────────
    @always_comb
    def combinational_read_port_a():
        if read_addr_port_a == 0:
            read_data_port_a.next = 0
        else:
            read_data_port_a.next = register_array[read_addr_port_a]

    # ── Read port B (asynchronous) ────────────────────────────────────────────
    @always_comb
    def combinational_read_port_b():
        if read_addr_port_b == 0:
            read_data_port_b.next = 0
        else:
            read_data_port_b.next = register_array[read_addr_port_b]

    return synchronous_write, combinational_read_port_a, combinational_read_port_b


# ── Testbench ─────────────────────────────────────────────────────────────────

@block
def testbench():
    NUM_REGISTERS = 8
    DATA_WIDTH    = 8
    ADDR_WIDTH    = (NUM_REGISTERS - 1).bit_length()

    clock            = Signal(bool(0))
    reset            = Signal(bool(0))
    write_enable     = Signal(bool(0))
    write_addr       = Signal(intbv(0)[ADDR_WIDTH:])
    write_data       = Signal(intbv(0)[DATA_WIDTH:])
    read_addr_port_a = Signal(intbv(0)[ADDR_WIDTH:])
    read_addr_port_b = Signal(intbv(0)[ADDR_WIDTH:])
    read_data_port_a = Signal(intbv(0)[DATA_WIDTH:])
    read_data_port_b = Signal(intbv(0)[DATA_WIDTH:])

    dut = RegisterFile(
            clock, reset,
            write_enable, write_addr, write_data,
            read_addr_port_a, read_data_port_a,
            read_addr_port_b, read_data_port_b,
            NUM_REGISTERS=NUM_REGISTERS, DATA_WIDTH=DATA_WIDTH)

    @always(delay(5))
    def clock_generator():
        clock.next = not clock

    @instance
    def stimulus():
        # ── Reset all registers ───────────────────────────────────────────
        reset.next = 1
        yield clock.posedge
        reset.next = 0
        yield clock.posedge

        # ── Write test values into r1 and r2 ─────────────────────────────
        write_enable.next = 1

        write_addr.next = 1
        write_data.next = 0xAB
        yield clock.posedge

        write_addr.next = 2
        write_data.next = 0x55
        yield clock.posedge

        write_enable.next = 0

        # ── Read r1 and r2 simultaneously on both ports ───────────────────
        read_addr_port_a.next = 1
        read_addr_port_b.next = 2
        yield delay(1)          # allow combinational read to settle
        print(f"r1 via port_a = {hex(read_data_port_a)}, "
              f"r2 via port_b = {hex(read_data_port_b)}")

        # ── Verify r0 stays hardwired to 0 ────────────────────────────────
        write_enable.next = 1
        write_addr.next   = 0
        write_data.next   = 0xFF   # attempt to overwrite r0
        yield clock.posedge
        write_enable.next = 0

        read_addr_port_a.next = 0
        yield delay(1)
        print(f"r0 via port_a = {hex(read_data_port_a)}  (expected 0x0)")

        raise StopSimulation

    return dut, clock_generator, stimulus


sim = Simulation(testbench())
sim.run()