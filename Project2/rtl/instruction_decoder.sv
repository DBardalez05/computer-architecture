// instruction_decoder.sv - turns an instruction into control signals.
// (Project 1 decoder, shortened: same outputs for every RV32I instruction.)
//
//   alu_a_sel  ALU input A: 00 = rs1, 01 = PC, 10 = zero
//   alu_b_sel  ALU input B: 0 = rs2, 1 = immediate
//   imm_sel    immediate format: 000 I, 001 S, 010 B, 011 U, 100 J
//   wb_sel     value written to rd: 00 = ALU, 01 = memory, 10 = PC + 4
//   is_valid   0 for an instruction we do not support (the CPU halts)

module instruction_decoder (
    input  logic [31:0] instruction,
    output logic [6:0]  opcode,
    output logic [2:0]  funct3,
    output logic [1:0]  alu_a_sel,
    output logic        alu_b_sel,
    output logic [2:0]  imm_sel,
    output logic [3:0]  alu_op,
    output logic [1:0]  wb_sel,
    output logic        is_valid
);

    // ALU operations (same codes as the ALU in datapath.sv)
    localparam [3:0] ADD = 4'b0000, SUB = 4'b0001, AND = 4'b0010, OR  = 4'b0011,
                     XOR = 4'b0100, SLL = 4'b0101, SRL = 4'b0110, SRA = 4'b0111,
                     SLT = 4'b1000, SLTU = 4'b1001;

    logic is_sub_or_sra;        // instruction bit 30 tells add/sub and srl/sra apart

    assign opcode        = instruction[6:0];
    assign funct3        = instruction[14:12];
    assign is_sub_or_sra = instruction[30];

    // The ALU operation for R-type and I-type arithmetic, chosen by funct3
    logic [3:0] arith_op;

    always_comb begin
        case (funct3)
            3'b000:  arith_op = ADD;
            3'b001:  arith_op = SLL;
            3'b010:  arith_op = SLT;
            3'b011:  arith_op = SLTU;
            3'b100:  arith_op = XOR;
            3'b101:  arith_op = is_sub_or_sra ? SRA : SRL;
            3'b110:  arith_op = OR;
            default: arith_op = AND;
        endcase
    end

    always_comb begin
        // Defaults: rs1 + rs2, I-type immediate, write back the ALU result
        alu_a_sel = 2'b00;
        alu_b_sel = 1'b0;
        imm_sel   = 3'b000;
        alu_op    = ADD;
        wb_sel    = 2'b00;
        is_valid  = 1'b1;

        case (opcode)
            7'b0110011: begin                               // R-type
                alu_op = (funct3 == 3'b000 && is_sub_or_sra) ? SUB : arith_op;
            end
            7'b0010011: begin                               // I-type arithmetic
                alu_b_sel = 1'b1;
                alu_op    = arith_op;                       // (addi has no subi)
            end
            7'b0110111: begin                               // lui: 0 + imm
                alu_a_sel = 2'b10;
                alu_b_sel = 1'b1;
                imm_sel   = 3'b011;
            end
            7'b0010111: begin                               // auipc: PC + imm
                alu_a_sel = 2'b01;
                alu_b_sel = 1'b1;
                imm_sel   = 3'b011;
            end
            7'b0000011: begin                               // loads: address = rs1 + imm
                alu_b_sel = 1'b1;
                wb_sel    = 2'b01;
            end
            7'b0100011: begin                               // stores: address = rs1 + imm
                alu_b_sel = 1'b1;
                imm_sel   = 3'b001;
            end
            7'b1100011: begin                               // branches: target = PC + imm
                alu_a_sel = 2'b01;
                alu_b_sel = 1'b1;
                imm_sel   = 3'b010;
            end
            7'b1101111: begin                               // jal: target = PC + imm
                alu_a_sel = 2'b01;
                alu_b_sel = 1'b1;
                imm_sel   = 3'b100;
                wb_sel    = 2'b10;
            end
            7'b1100111: begin                               // jalr: target = rs1 + imm
                alu_b_sel = 1'b1;
                wb_sel    = 2'b10;
            end
            7'b0001111: begin                               // fence
                is_valid = (funct3 == 3'b000);
            end
            default: begin
                is_valid = 1'b0;
            end
        endcase
    end

endmodule
