// core.sv - our Project 1 multicycle RV32I CPU, without the memory.
//
// This is Project 1's cpu.sv with one change: the memory module is no longer
// inside. Instead the two memory buses are ports, so soc.sv can connect the
// CPU to the memory AND to the Project 2 peripherals.
//
// Signal names match memory.sv:
//   dmem_data_in  = data going INTO memory  (what a store writes)
//   dmem_data_out = data coming OUT of memory (what a load reads)

module core (
    input  logic        clk,
    input  logic        reset,

    // Instruction memory bus
    output logic [31:0] imem_address,
    input  logic [31:0] imem_data_out,

    // Data memory bus
    output logic [31:0] dmem_address,
    output logic [31:0] dmem_data_in,
    output logic        dmem_wren,      // 1 for one clock during a store
    output logic        dmem_rden,      // 1 for one clock during a load
    output logic [2:0]  funct3,         // access size: byte / half / word
    input  logic [31:0] dmem_data_out
);

    // Program counter signals
    logic [31:0] pc;
    logic [31:0] next_pc;
    logic [31:0] pc_plus_4;
    logic        pc_write_enable;

    // Instruction register signals
    logic [31:0] instruction;
    logic        ir_write_enable;

    // Instruction decoder signals
    logic [6:0] opcode;
    logic [4:0] rd;
    logic [4:0] rs1;
    logic [4:0] rs2;
    logic [6:0] funct7;
    logic       alu_b_sel;
    logic [3:0] alu_op;
    logic [1:0] alu_a_sel;
    logic [2:0] imm_sel;
    logic [1:0] wb_sel;
    logic       is_valid;

    // Control unit (FSM) signals
    logic reg_write_enable;
    logic alu_out_write_enable;
    logic branch_taken;
    logic jump_taken;
    logic is_jalr;

    // Datapath signals
    logic [31:0] alu_out;
    logic        rs1_eq_rs2;
    logic        rs1_lt_signed;
    logic        rs1_lt_unsigned;

    // ---------------- Program counter ----------------
    program_counter pc_module (
        .clk             (clk),
        .reset           (reset),
        .pc_write_enable (pc_write_enable),
        .next_pc         (next_pc),
        .pc              (pc)
    );

    assign pc_plus_4 = pc + 32'd4;
    assign jump_taken = (opcode == 7'b1101111) || (opcode == 7'b1100111);  // JAL or JALR
    assign is_jalr    = (opcode == 7'b1100111);

    // JALR clears bit 0 of the target; branches and JAL use the ALU result
    assign next_pc = is_jalr                      ? {alu_out[31:1], 1'b0} :
                     (branch_taken || jump_taken) ? alu_out :
                                                    pc_plus_4;

    // Instructions are fetched from the address in the PC
    assign imem_address = pc;

    // ---------------- Instruction register ----------------
    instruction_register ir_module (
        .clk             (clk),
        .reset           (reset),
        .ir_write_enable (ir_write_enable),
        .imem_data_out   (imem_data_out),
        .instruction     (instruction)
    );

    // ---------------- Instruction decoder ----------------
    instruction_decoder decoder_module (
        .instruction (instruction),
        .opcode      (opcode),
        .rd          (rd),
        .rs1         (rs1),
        .rs2         (rs2),
        .funct3      (funct3),
        .funct7      (funct7),
        .alu_a_sel   (alu_a_sel),
        .alu_b_sel   (alu_b_sel),
        .imm_sel     (imm_sel),
        .alu_op      (alu_op),
        .wb_sel      (wb_sel),
        .is_valid    (is_valid)
    );

    // ---------------- Control unit (FSM) ----------------
    control_unit cu_module (
        .clk                  (clk),
        .reset                (reset),
        .opcode               (opcode),
        .funct3               (funct3),
        .rs1_eq_rs2           (rs1_eq_rs2),
        .rs1_lt_signed        (rs1_lt_signed),
        .rs1_lt_unsigned      (rs1_lt_unsigned),
        .is_valid             (is_valid),
        .reg_write_enable     (reg_write_enable),
        .ir_write_enable      (ir_write_enable),
        .pc_write_enable      (pc_write_enable),
        .alu_out_write_enable (alu_out_write_enable),
        .dmem_wren            (dmem_wren),
        .dmem_rden            (dmem_rden),
        .branch_taken         (branch_taken)
    );

    // ---------------- Datapath ----------------
    datapath dp_module (
        .clk                  (clk),
        .instruction          (instruction),
        .pc                   (pc),
        .pc_plus_4            (pc_plus_4),
        .alu_op               (alu_op),
        .alu_a_sel            (alu_a_sel),
        .alu_b_sel            (alu_b_sel),
        .imm_sel              (imm_sel),
        .reg_write_enable     (reg_write_enable),
        .wb_sel               (wb_sel),
        .alu_out_write_enable (alu_out_write_enable),
        .dmem_data_out        (dmem_data_out),
        .dmem_address         (dmem_address),
        .dmem_data_in         (dmem_data_in),
        .alu_out              (alu_out),
        .rs1_eq_rs2           (rs1_eq_rs2),
        .rs1_lt_signed        (rs1_lt_signed),
        .rs1_lt_unsigned      (rs1_lt_unsigned)
    );

endmodule
