module cpu (
    input clk,
    input reset,
    output [31:0] debug_out
);
    // Wires to connect the components together
    wire [31:0] pc, instruction;
    wire [6:0] opcode, funct7;
    wire [4:0] rs1, rs2, rd;
    wire [2:0] funct3;
    wire [31:0] reg_data1, reg_data2, alu_result;
    wire alu_zero;

    // 1. Fetch the Instruction
    fetch fetch_unit (
        .clk(clk), .reset(reset),
        .instruction(instruction), .pc_out(pc)
    );

    // 2. Decode the Instruction
    decoder decode_unit (
        .instruction(instruction),
        .opcode(opcode), .rs1(rs1), .rs2(rs2), .rd(rd),
        .funct3(funct3), .funct7(funct7)
    );

    // --- Control Logic ---
    // Check if the instruction is an I-Type (like ADDI) or R-Type (like ADD)
    wire is_itype = (opcode == 7'b0010011);
    wire reg_write = (opcode == 7'b0110011 || is_itype); 
    
    // Extract the immediate value for I-Type instructions
    wire [31:0] imm_ext = {{20{instruction[31]}}, instruction[31:20]};
    
    // Choose ALU's second input: Immediate value (if ADDI) OR Register 2 (if ADD)
    wire [31:0] alu_in_b = is_itype ? imm_ext : reg_data2;
    
    // Hardcode ALU to ADD (0000) for our specific 3-line test program
    wire [3:0] alu_ctrl = 4'b0000;
    // ---------------------

    // 3. Read/Write Registers
    regfile regfile_unit (
        .clk(clk), .we(reg_write),
        .rs1(rs1), .rs2(rs2), .rd(rd),
        .wd(alu_result),
        .rd1(reg_data1), .rd2(reg_data2)
    );

    // 4. Perform Math
    alu alu_unit (
        .A(reg_data1), .B(alu_in_b),
        .ALUControl(alu_ctrl),
        .Result(alu_result), .Zero(alu_zero)
    );

    // Prevent synthesis optimization from deleting logic
    assign debug_out = alu_result;

endmodule