`default_nettype none

module cpu (
    input  wire        clk,
    input  wire        reset,
    input  wire        imem_we,
    input  wire [6:0]  imem_waddr,
    input  wire [31:0] imem_wdata,
    input  wire [7:0]  ui_in,
    input  wire [7:0]  uio_in,
    output reg  [7:0]  uo_out,
    output reg  [7:0]  uio_out,
    output reg  [7:0]  uio_oe,
    output wire [31:0] debug_out
);
    wire [31:0] instruction;
    wire [31:0] pc;
    wire [6:0]  opcode;
    wire [4:0]  rs1, rs2, rd;
    wire [2:0]  funct3;
    wire [6:0]  funct7;

    wire [31:0] reg_data1, reg_data2;
    wire [31:0] alu_result;
    wire        alu_zero;

    reg  [31:0] dmem [0:63];
    reg  [31:0] cycle_cnt;

    // Immediate generation
    wire [31:0] imm_i = {{20{instruction[31]}}, instruction[31:20]};
    wire [31:0] imm_s = {{20{instruction[31]}}, instruction[31:25], instruction[11:7]};
    wire [31:0] imm_b = {{20{instruction[31]}}, instruction[7], instruction[30:25], instruction[11:8], 1'b0};
    wire [31:0] imm_u = {instruction[31:12], 12'b0};
    wire [31:0] imm_j = {{12{instruction[31]}}, instruction[19:12], instruction[20], instruction[30:21], 1'b0};

    // Opcodes
    localparam OP_R      = 7'b0110011;
    localparam OP_I_ALU  = 7'b0010011;
    localparam OP_LOAD   = 7'b0000011;
    localparam OP_STORE  = 7'b0100011;
    localparam OP_BRANCH = 7'b1100011;
    localparam OP_LUI    = 7'b0110111;
    localparam OP_AUIPC  = 7'b0010111;
    localparam OP_JAL    = 7'b1101111;
    localparam OP_JALR   = 7'b1100111;

    // ALU control
    reg [3:0] alu_ctrl;
    always @(*) begin
        case (opcode)
            OP_R:     alu_ctrl = {funct7[5], funct3};
            OP_I_ALU: alu_ctrl = (funct3 == 3'b101) ? {funct7[5], funct3} : {1'b0, funct3};
            default:  alu_ctrl = 4'b0000;
        endcase
    end

    wire [31:0] alu_in_b = (opcode == OP_R) ? reg_data2 : imm_i;

    // Effective load/store address
    wire [31:0] mem_addr = reg_data1 + ((opcode == OP_STORE) ? imm_s : imm_i);
    wire        is_mmio  = (mem_addr[31:28] == 4'h4);

    // Hardware cycle-deadline stall (SW to 0x40000014 stalls until cycle_cnt reaches rs2)
    wire wait_req   = (opcode == OP_STORE) && is_mmio && (mem_addr[7:2] == 6'h05);
    wire wait_stall = wait_req && ($signed(reg_data2 - cycle_cnt) > 0);

    // Branch evaluation
    reg branch_taken;
    always @(*) begin
        case (funct3)
            3'b000:  branch_taken = (reg_data1 == reg_data2);
            3'b001:  branch_taken = (reg_data1 != reg_data2);
            3'b100:  branch_taken = ($signed(reg_data1) <  $signed(reg_data2));
            3'b101:  branch_taken = ($signed(reg_data1) >= $signed(reg_data2));
            3'b110:  branch_taken = (reg_data1 <  reg_data2);
            3'b111:  branch_taken = (reg_data1 >= reg_data2);
            default: branch_taken = 1'b0;
        endcase
    end

    wire [31:0] pc_plus_4 = pc + 32'd4;
    reg  [31:0] pc_next;
    always @(*) begin
        case (opcode)
            OP_JAL:    pc_next = pc + imm_j;
            OP_JALR:   pc_next = (reg_data1 + imm_i) & 32'hFFFF_FFFE;
            OP_BRANCH: pc_next = branch_taken ? (pc + imm_b) : pc_plus_4;
            default:   pc_next = pc_plus_4;
        endcase
    end

    // Memory / MMIO read mux
    reg [31:0] mmio_rdata;
    always @(*) begin
        case (mem_addr[7:2])
            6'h00:   mmio_rdata = {24'b0, uo_out};
            6'h01:   mmio_rdata = {24'b0, uio_out};
            6'h02:   mmio_rdata = {24'b0, uio_oe};
            6'h03:   mmio_rdata = {16'b0, uio_in, ui_in};
            6'h04:   mmio_rdata = cycle_cnt;
            default: mmio_rdata = 32'b0;
        endcase
    end
    wire [31:0] load_data = is_mmio ? mmio_rdata : dmem[mem_addr[7:2]];

    // Writeback mux
    reg        reg_write;
    reg [31:0] wb_data;
    always @(*) begin
        reg_write = 1'b0;
        wb_data   = alu_result;
        if (!reset && !wait_stall) begin
            case (opcode)
                OP_R, OP_I_ALU: begin
                    reg_write = 1'b1;
                    wb_data   = alu_result;
                end
                OP_LOAD: begin
                    reg_write = 1'b1;
                    wb_data   = load_data;
                end
                OP_LUI: begin
                    reg_write = 1'b1;
                    wb_data   = imm_u;
                end
                OP_AUIPC: begin
                    reg_write = 1'b1;
                    wb_data   = pc + imm_u;
                end
                OP_JAL, OP_JALR: begin
                    reg_write = 1'b1;
                    wb_data   = pc_plus_4;
                end
                default: begin
                    reg_write = 1'b0;
                end
            endcase
        end
    end

    // Sequential MMIO, cycle counter, and DMEM writes
    always @(posedge clk) begin
        if (reset) begin
            uo_out    <= 8'b0;
            uio_out   <= 8'b0;
            uio_oe    <= 8'b0;
            cycle_cnt <= 32'b0;
        end else begin
            cycle_cnt <= cycle_cnt + 32'd1;
            if (!wait_stall && (opcode == OP_STORE)) begin
                if (is_mmio) begin
                    case (mem_addr[7:2])
                        6'h00: uo_out    <= reg_data2[7:0];
                        6'h01: uio_out   <= reg_data2[7:0];
                        6'h02: uio_oe    <= reg_data2[7:0];
                        6'h04: cycle_cnt <= reg_data2;
                        default: ;
                    endcase
                end else begin
                    dmem[mem_addr[7:2]] <= reg_data2;
                end
            end
        end
    end

    fetch fetch_unit (
        .clk(clk),
        .reset(reset),
        .stall(wait_stall),
        .imem_we(imem_we),
        .imem_waddr(imem_waddr),
        .imem_wdata(imem_wdata),
        .pc_next(pc_next),
        .instruction(instruction),
        .pc_out(pc)
    );

    decoder decoder_unit (
        .instruction(instruction),
        .opcode(opcode),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),
        .funct3(funct3),
        .funct7(funct7)
    );

    regfile regfile_unit (
        .clk(clk),
        .we(reg_write),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),
        .wd(wb_data),
        .rd1(reg_data1),
        .rd2(reg_data2)
    );

    alu alu_unit (
        .A(reg_data1),
        .B(alu_in_b),
        .ALUControl(alu_ctrl),
        .Result(alu_result),
        .Zero(alu_zero)
    );

    wire _unused_zero = alu_zero;
    assign debug_out = wb_data;
endmodule
