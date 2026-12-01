module fetch (
    input clk,
    input reset,
    output [31:0] instruction,
    output [31:0] pc_out
);
    reg [31:0] pc;
    // Create an array of 32 slots, each holding a 32-bit instruction
    reg [31:0] imem [0:31]; 

    initial begin
        // A tiny hardcoded RISC-V program
        imem[0] = 32'h00500093; // addi x1, x0, 5  (Register 1 = 5)
        imem[1] = 32'h00A00113; // addi x2, x0, 10 (Register 2 = 10)
        imem[2] = 32'h002081B3; // add x3, x1, x2  (Register 3 = 1 + 2)
        imem[3] = 32'h00000000; // nop (Do nothing)
    end

    always @(posedge clk) begin
        if (reset)
            pc <= 32'b0;      // Start at address 0 on reset
        else
            pc <= pc + 4;     // Move to the next instruction
    end

    assign pc_out = pc;
    
    // Fetch the instruction. We divide PC by 4 (using pc[6:2]) 
    // because memory arrays are word-addressable, not byte-addressable.
    assign instruction = imem[pc[6:2]]; 
endmodule