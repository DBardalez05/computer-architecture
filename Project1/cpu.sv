module cpu #(
        parameter IMEM_INIT_FILE_PREFIX = "Project1/arith_test"
)(
    input logic clk,
    input logic reset
);

    // The program counter signals
    logic [31:0] pc;
    logic [31:0] next_pc;
    logic pc_write_enable;

    // Mem signals
    logic [2:0] funct3;
    logic dmem_wren;
    logic [31:0] dmem_address;
    logic [31:0] dmem_data_in;
    logic [31:0] dmem_data_out;
    logic [31:0] imem_data_out;

    logic memory_reset;
    logic led;
    logic red;
    logic green;
    logic blue;

    // IR signals
    logic [31:0] instruction;
    logic ir_write_enable;

    // Instruction Decoder signals
    logic [6:0] opcode;
    logic [4:0] rd;
    logic [4:0] rs1;
    logic [4:0] rs2;
    logic [6:0] funct7;
    logic alu_b_sel;
    logic [3:0] alu_op;
    logic [1:0] alu_a_sel;
    logic [2:0] imm_sel;
    logic is_valid;

    // FSM signals
    logic reg_write_enable;
    logic alu_out_write_enable;
    logic branch_taken;
    logic [31:0] pc_plus_4;
    logic jump_taken;
    logic is_jalr;

    // Datapath signals
    logic [1:0] wb_sel;
    logic [31:0] alu_out;
    logic rs1_eq_rs2;
    logic rs1_lt_signed;
    logic rs1_lt_unsigned;

    // Connect the program counter
    program_counter pc_module (
        .clk(clk),
        .reset(reset),
        .pc_write_enable(pc_write_enable),
        .next_pc(next_pc),
        .pc(pc)
    );

    // Calculates the address of the next instruction
    assign pc_plus_4 = pc + 32'd4;
    // Check if the isntruction is JAL or JALR
    assign jump_taken = (opcode == 7'b1101111) || (opcode == 7'b1100111);
    // Check specifically if it is JALR
    assign is_jalr = (opcode == 7'b1100111);
    // Here we use a nested ternary operator to clar lowest bit if it is jalr since we need an even value and then will check if a branch or jump has taken place
    assign next_pc = (is_jalr ? {alu_out[31:1], 1'b0} : (branch_taken || jump_taken) ? alu_out : pc_plus_4);

    memory #(
        .IMEM_INIT_FILE_PREFIX(IMEM_INIT_FILE_PREFIX)
    ) mem (
        .clk(clk),
        .funct3(funct3),
        .dmem_wren(dmem_wren),
        .dmem_address(dmem_address),
        .dmem_data_in(dmem_data_in),
        .imem_address(pc),
        .imem_data_out(imem_data_out),
        .dmem_data_out(dmem_data_out),
        .reset(memory_reset),
        .led(led),
        .red(red),
        .green(green),
        .blue(blue)
    );

    // Connect instruction register
    instruction_register ir_module(
        .clk(clk),
        .reset(reset),
        .ir_write_enable(ir_write_enable),
        .imem_data_out(imem_data_out),
        .instruction(instruction)
    );

    // Connect the instruction decoder
    instruction_decoder decoder_module (
        .instruction(instruction),
        .opcode(opcode),
        .rd(rd),
        .rs1(rs1),
        .rs2(rs2),
        .funct3(funct3),
        .funct7(funct7),
        .alu_a_sel(alu_a_sel),
        .alu_b_sel(alu_b_sel),
        .imm_sel(imm_sel),
        .alu_op(alu_op),
        .wb_sel(wb_sel),
        .is_valid(is_valid)
    );

    // Connect the FSM
    control_unit cu_module (
        .clk(clk),
        .reset(reset),
        .opcode(opcode),
        .reg_write_enable(reg_write_enable),
        .ir_write_enable(ir_write_enable),
        .pc_write_enable(pc_write_enable),
        .alu_out_write_enable(alu_out_write_enable),
        .dmem_wren(dmem_wren),
        .funct3(funct3),
        .rs1_eq_rs2(rs1_eq_rs2),
        .rs1_lt_signed(rs1_lt_signed),
        .rs1_lt_unsigned(rs1_lt_unsigned),
        .branch_taken(branch_taken),
        .is_valid(is_valid)
    );

    // Connect datapath
    datapath dp_module (
        .clk(clk),
        .instruction(instruction),
        .pc(pc),
        .pc_plus_4(pc_plus_4),
        .alu_op(alu_op),
        .alu_a_sel(alu_a_sel),
        .alu_b_sel(alu_b_sel),
        .imm_sel(imm_sel),
        .reg_write_enable(reg_write_enable),
        .wb_sel(wb_sel),
        .alu_out_write_enable(alu_out_write_enable),
        .dmem_data_out(dmem_data_out),
        .dmem_address(dmem_address),
        .dmem_data_in(dmem_data_in),
        .alu_out(alu_out),
        .rs1_eq_rs2(rs1_eq_rs2),
        .rs1_lt_signed(rs1_lt_signed),
        .rs1_lt_unsigned(rs1_lt_unsigned)
    );

endmodule