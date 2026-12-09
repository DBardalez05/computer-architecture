// control_unit.sv - the multicycle FSM (from Project 1).
//
//   every instruction: FETCH -> FETCH_LATCH -> DECODE -> ...
//   ALU / jumps:       EXECUTE -> WRITEBACK
//   loads:             EXECUTE -> MEM_READ -> WRITEBACK
//   stores:            EXECUTE -> MEM_WRITE
//   branches:          EXECUTE -> BRANCH
//   fence:             FENCE
//   unsupported:       HALT (stays there)

module control_unit (
    input  logic       clk,
    input  logic       reset,
    input  logic [6:0] opcode,
    input  logic [2:0] funct3,
    input  logic       rs1_eq_rs2,
    input  logic       rs1_lt_signed,
    input  logic       rs1_lt_unsigned,
    input  logic       is_valid,
    output logic       reg_write_enable,
    output logic       ir_write_enable,
    output logic       pc_write_enable,
    output logic       alu_out_write_enable,
    output logic       dmem_wren,
    output logic       dmem_rden,           // Project 2: 1 for the one clock a load reads
    output logic       branch_taken
);

    // Keep this order: the testbenches check FENCE = 8 and HALT = 9
    typedef enum logic [3:0] {
        FETCH, FETCH_LATCH, DECODE, EXECUTE, WRITEBACK,
        MEM_READ, MEM_WRITE, BRANCH, FENCE, HALT
    } state_t;

    state_t state, next_state;

    always_ff @(posedge clk) begin
        if (reset)
            state <= FETCH;
        else
            state <= next_state;
    end

    always_comb begin
        case (state)
            FETCH:       next_state = FETCH_LATCH;
            FETCH_LATCH: next_state = DECODE;
            DECODE: begin
                if (!is_valid)
                    next_state = HALT;
                else if (opcode == 7'b0001111)              // fence
                    next_state = FENCE;
                else
                    next_state = EXECUTE;
            end
            EXECUTE: begin
                if (opcode == 7'b0000011)                   // load
                    next_state = MEM_READ;
                else if (opcode == 7'b0100011)              // store
                    next_state = MEM_WRITE;
                else if (opcode == 7'b1100011)              // branch
                    next_state = BRANCH;
                else
                    next_state = WRITEBACK;
            end
            MEM_READ:    next_state = WRITEBACK;
            HALT:        next_state = HALT;
            default:     next_state = FETCH;                // WRITEBACK, MEM_WRITE, BRANCH, FENCE
        endcase
    end

    assign ir_write_enable      = (state == FETCH_LATCH);   // save the fetched instruction
    assign alu_out_write_enable = (state == EXECUTE);       // save the ALU result
    assign reg_write_enable     = (state == WRITEBACK);
    assign dmem_wren            = (state == MEM_WRITE);
    assign dmem_rden            = (state == MEM_READ);      // lets UART RX remove a byte once per load

    // The PC moves on in the last state of every instruction
    assign pc_write_enable = (state == WRITEBACK) || (state == MEM_WRITE) ||
                             (state == BRANCH)    || (state == FENCE);

    always_comb begin
        branch_taken = 1'b0;
        if (opcode == 7'b1100011) begin
            case (funct3)
                3'b000:  branch_taken =  rs1_eq_rs2;        // beq
                3'b001:  branch_taken = !rs1_eq_rs2;        // bne
                3'b100:  branch_taken =  rs1_lt_signed;     // blt
                3'b101:  branch_taken = !rs1_lt_signed;     // bge
                3'b110:  branch_taken =  rs1_lt_unsigned;   // bltu
                3'b111:  branch_taken = !rs1_lt_unsigned;   // bgeu
                default: branch_taken = 1'b0;
            endcase
        end
    end

endmodule
