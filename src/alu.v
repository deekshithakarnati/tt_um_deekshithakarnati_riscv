module alu (
    input [31:0] A,
    input [31:0] B,
    input [3:0] ALUControl,
    output reg [31:0] Result,
    output Zero
);

    always @(*) begin
        case (ALUControl)
            4'b0000: Result = A + B;                            // ADD
            4'b1000: Result = A - B;                            // SUB
            4'b0001: Result = A << B[4:0];                      // SLL (Shift Left Logical)
            4'b0010: Result = ($signed(A) < $signed(B)) ? 1 : 0; // SLT (Set Less Than Signed)
            4'b0011: Result = (A < B) ? 1 : 0;                  // SLTU (Set Less Than Unsigned)
            4'b0100: Result = A ^ B;                            // XOR
            4'b0101: Result = A >> B[4:0];                      // SRL (Shift Right Logical)
            4'b1101: Result = $signed(A) >>> B[4:0];            // SRA (Shift Right Arithmetic)
            4'b0110: Result = A | B;                            // OR
            4'b0111: Result = A & B;                            // AND
            default: Result = 32'b0;
        endcase
    end

    // The Zero flag is critical for Branch instructions (e.g., BEQ)
    assign Zero = (Result == 32'b0);

endmodule