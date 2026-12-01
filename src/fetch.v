`default_nettype none

module fetch (
    input  wire        clk,
    input  wire        reset,
    input  wire        stall,
    input  wire        imem_we,
    input  wire [6:0]  imem_waddr,
    input  wire [31:0] imem_wdata,
    input  wire [31:0] pc_next,
    output wire [31:0] instruction,
    output wire [31:0] pc_out
);
    reg [31:0] pc;
    reg [31:0] imem [0:127];

    always @(posedge clk) begin
        if (imem_we)
            imem[imem_waddr] <= imem_wdata;
    end

    always @(posedge clk) begin
        if (reset)
            pc <= 32'b0;
        else if (!stall)
            pc <= pc_next;
    end

    assign pc_out      = pc;
    assign instruction = imem[pc[8:2]];
endmodule
