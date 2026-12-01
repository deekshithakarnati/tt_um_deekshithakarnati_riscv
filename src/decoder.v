module decoder (
    input [31:0] instruction,
    output [6:0] opcode,
    output [4:0] rs1,
    output [4:0] rs2,
    output [4:0] rd,
    output [2:0] funct3,
    output [6:0] funct7
);
    // RISC-V R-Type and I-Type instruction slicing
    assign opcode = instruction[6:0];     // Bits 0-6:   Operation code
    assign rd     = instruction[11:7];    // Bits 7-11:  Destination register
    assign funct3 = instruction[14:12];   // Bits 12-14: Function modifier 3
    assign rs1    = instruction[19:15];   // Bits 15-19: Source register 1
    assign rs2    = instruction[24:20];   // Bits 20-24: Source register 2
    assign funct7 = instruction[31:25];   // Bits 25-31: Function modifier 7
endmodule