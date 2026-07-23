from myhdl import *
@block
def barrell(inp,shft,clk,outp,dir):
    @always(clk.posedge)
    def logic():
        n_shft = shft % width
        if dir==0:
             outp.next = (inp << n_shft) 
        else:
            outp.next = (inp >> n_shft) 
    return logic 
width = 8
inp = Signal(intbv(0)[width:])
outp = Signal(intbv(0)[width:])
shft = Signal(intbv(0)[width:])
clk = Signal(bool(0))
dir = Signal(bool(0))
import random
@block
def bar_test():
    width = 8
    inp = Signal(intbv(0)[width:])
    outp = Signal(intbv(0)[width:])
    shft = Signal(intbv(0)[width:])
    clk = Signal(bool(0))
    dir = Signal(bool(0))

    barrell_inst = barrell(inp,shft,clk,outp,dir)

    @always(delay(5))
    def clkgen():
        clk.next = not clk

    @instance
    def stim():
        print("Inp| Out| Shft | dir")
        for i in range(4):
            shft.next = random.randrange(width)
            inp.next = random.randrange(2**width)
            dir.next = random.choice([0, 1])

            yield clk.posedge  
            yield delay(1)  

            print(f"{bin(inp,width)}  | {bin(outp,width)} | {int(shft)} | {bin(dir,1)}")
        yield clk.posedge
        raise StopSimulation() 
    return barrell_inst, clkgen, stim

'''tb = bar_test()
tb.config_sim(trace=True)
tb.run_sim()'''

if __name__ == "__main__":
    tb = bar_test()
    tb.config_sim(trace=True)
    tb.run_sim()