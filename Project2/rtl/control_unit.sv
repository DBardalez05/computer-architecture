module control_unit (
    input logic clk,
    input logic reset,
    input logic [6:0] opcode,
    input logic [2:0] funct3,
    input logic rs1_eq_rs2,
    input logic rs1_lt_signed,
    input logic rs1_lt_unsigned,
    input logic is_valid,
    output logic reg_write_enable,
    output logic ir_write_enable,
    output logic pc_write_enable,
    output logic alu_out_write_enable,
    output logic dmem_wren,
    output logic dmem_rden, // Project 2: 1 while a load reads memory / a peripheral
    output logic branch_taken
);
    // All the different states that state_t can be
    typedef enum logic [3:0] {
        FETCH,
        FETCH_LATCH,
        DECODE,
        EXECUTE,
        WRITEBACK,
        MEM_READ,
        MEM_WRITE,
        BRANCH,
        FENCE,
        HALT
    } state_t;
    // We keep track of the curent state we are in and that the state shoudl be on the next clock edge
    state_t state, next_state;

    // Here we change the current state at each rising clock edge
    always_ff @(posedge clk) begin
        if (reset) begin
            state <= FETCH; // We will start the CPU in FETCH
        end
        
        else begin
            state <= next_state; // Then we move to the next state
        end
    end

    //Now here we determine what is the next state that comes
    always_comb begin
        case (state)
            FETCH: next_state = FETCH_LATCH;
            FETCH_LATCH: next_state = DECODE;
            DECODE: begin
                if (!is_valid) begin // halt
                    next_state = HALT;
                end
                else if(opcode == 7'b0001111 && funct3 == 3'b000) begin // fence
                    next_state = FENCE;
                end
                else begin
                    next_state = EXECUTE;
                end
            end
            EXECUTE: begin
                if (opcode == 7'b0000011) begin // Load
                    next_state = MEM_READ;
                end
                else if (opcode == 7'b0100011) begin // Store
                    next_state = MEM_WRITE;
                end
                else if (opcode == 7'b1100011) begin // Branch
                    next_state = BRANCH;
                end
                else begin
                    next_state = WRITEBACK;
                end
            end
            MEM_READ: next_state = WRITEBACK;
            MEM_WRITE: next_state = FETCH;
            WRITEBACK: next_state = FETCH; 
            BRANCH: next_state = FETCH;
            FENCE: next_state = FETCH;
            HALT: next_state = HALT;

            default: next_state = FETCH;
        endcase
    end
    // When the state is wrtieback we enable out processor to write into registars
    assign reg_write_enable = (state == WRITEBACK);
    // Make it to where you can only save new instruction during fetch_latch
    assign ir_write_enable = (state == FETCH_LATCH);
    // Then we will only update the pc once the current instruction is finished
    // Storing the isntructions cna also finish in mem_write
    // Change PC when taking a branch
    assign pc_write_enable = (state == WRITEBACK) || (state == MEM_WRITE) || (state == BRANCH) || (state == FENCE);
    // Here we save teh result of the ALU calculation during the execute state  
    assign alu_out_write_enable = (state == EXECUTE);
    // Here we only allow for writing into memory during the mem_write state
    assign dmem_wren = (state == MEM_WRITE);
    // Project 2: tell the peripherals when a load really happens, so a
    // register like UART RX_DATA can remove a byte exactly once per load
    assign dmem_rden = (state == MEM_READ);

    // See if a branch condition has been satisfied
    always_comb begin
        branch_taken = 1'b0;

        if (opcode == 7'b1100011) begin
            case (funct3)
                3'b000: branch_taken = rs1_eq_rs2; // BEQ
                3'b001: branch_taken = !(rs1_eq_rs2); // BNE
                3'b100: branch_taken = rs1_lt_signed ; // BLT
                3'b101: branch_taken = !(rs1_lt_signed) ; // BGE
                3'b110: branch_taken = rs1_lt_unsigned ; // BLTU
                3'b111: branch_taken = !(rs1_lt_unsigned) ; // BGEU
                default: branch_taken = 1'b0;
            endcase
        end
    end

endmodule