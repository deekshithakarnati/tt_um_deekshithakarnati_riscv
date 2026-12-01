`default_nettype none

module tt_um_deekshithakarnati_riscv (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);
    assign uio_out = 8'b0;
    assign uio_oe  = 8'b0;
    wire _unused = &{ena, uio_in[7:3], 1'b0};

    reg [31:0] shift_in;
    always @(posedge clk) begin
        if (!rst_n)
            shift_in <= 32'b0;
        else if (uio_in[0])
            shift_in <= {shift_in[23:0], ui_in};
    end

    wire [31:0] cpu_debug_out;

    cpu u_cpu (
        .clk(clk),
        .reset(~rst_n),
        .debug_out(cpu_debug_out)
    );

    wire [31:0] obs_bus = cpu_debug_out[31:0];
    assign uo_out = (uio_in[2:1] == 2'b00) ? obs_bus[7:0]   :
                    (uio_in[2:1] == 2'b01) ? obs_bus[15:8]  :
                    (uio_in[2:1] == 2'b10) ? obs_bus[23:16] :
                                             obs_bus[31:24];
endmodule
