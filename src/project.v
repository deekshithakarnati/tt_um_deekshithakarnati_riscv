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
    wire _unused = &{ena, 1'b0};

    // uio_in[7] = prog_mode (1: load 32-bit instructions byte-by-byte via ui_in on uio_in[6] rising edge)
    wire prog_mode = uio_in[7];
    wire cpu_reset = (~rst_n) | prog_mode;

    reg [2:0]  stb_sync;
    reg [31:0] shift_reg;
    reg [1:0]  byte_cnt;
    reg [6:0]  wr_addr;
    reg        imem_we;
    reg [6:0]  imem_waddr;
    reg [31:0] imem_wdata;

    wire stb_rise = (stb_sync[2:1] == 2'b01);

    always @(posedge clk) begin
        if (!rst_n) begin
            stb_sync   <= 3'b0;
            shift_reg  <= 32'b0;
            byte_cnt   <= 2'b0;
            wr_addr    <= 7'b0;
            imem_we    <= 1'b0;
            imem_waddr <= 7'b0;
            imem_wdata <= 32'b0;
        end else begin
            stb_sync <= {stb_sync[1:0], uio_in[6]};
            imem_we  <= 1'b0;
            if (!prog_mode) begin
                byte_cnt <= 2'b0;
                wr_addr  <= 7'b0;
            end else if (stb_rise) begin
                shift_reg <= {ui_in, shift_reg[31:8]};
                if (byte_cnt == 2'd3) begin
                    imem_we    <= 1'b1;
                    imem_waddr <= wr_addr;
                    imem_wdata <= {ui_in, shift_reg[31:8]};
                    wr_addr    <= wr_addr + 7'd1;
                    byte_cnt   <= 2'b0;
                end else begin
                    byte_cnt <= byte_cnt + 2'd1;
                end
            end
        end
    end

    wire [7:0]  cpu_uo_out;
    wire [7:0]  cpu_uio_out;
    wire [7:0]  cpu_uio_oe;
    wire [31:0] cpu_debug;
    wire _unused_dbg = &{cpu_debug, 1'b0};

    cpu u_cpu (
        .clk(clk),
        .reset(cpu_reset),
        .imem_we(imem_we),
        .imem_waddr(imem_waddr),
        .imem_wdata(imem_wdata),
        .ui_in(ui_in),
        .uio_in(uio_in),
        .uo_out(cpu_uo_out),
        .uio_out(cpu_uio_out),
        .uio_oe(cpu_uio_oe),
        .debug_out(cpu_debug)
    );

    assign uo_out  = cpu_uo_out;
    assign uio_out = prog_mode ? 8'b0 : {1'b0, cpu_uio_out[6:0]};
    assign uio_oe  = prog_mode ? 8'b0 : {1'b0, cpu_uio_oe[6:0]};
endmodule
