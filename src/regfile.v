module regfile (
    input clk,
    input we,               // Write Enable
    input [4:0] rs1,        // Read Register 1 Address (5 bits for 32 registers)
    input [4:0] rs2,        // Read Register 2 Address
    input [4:0] rd,         // Write Register Address
    input [31:0] wd,        // Write Data
    output [31:0] rd1,      // Read Data 1 Output
    output [31:0] rd2       // Read Data 2 Output
);
    // Create an array of 32 registers, each 32 bits wide
    reg [31:0] registers [31:0];

    // Combinational reads (x0 is always 0)
    assign rd1 = (rs1 == 0) ? 32'b0 : registers[rs1];
    assign rd2 = (rs2 == 0) ? 32'b0 : registers[rs2];

    // Synchronous write on the rising edge of the clock
    always @(posedge clk) begin
        // Only write if Write Enable is high AND we aren't trying to overwrite x0
        if (we && rd != 0) begin
            registers[rd] <= wd;
        end
    end
endmodule