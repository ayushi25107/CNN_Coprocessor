`timescale 1ns / 1ps

module CNN_Coprocessor(
    input clk,
    input rst_n,
    input start_inference,
    output reg inference_done
    );

    // --- FSM Control Signals ---
    wire [2:0]  fsm_pe_op_mode;
    wire [9:0]  fsm_db_addr;    // MODIFIED: [10:0] -> [9:0]
    wire        fsm_db_we;
    wire [8:0]  fsm_ps_addr;    // [8:0] is still correct
    wire [1:0]  fsm_sel_pe_a;
    wire [0:0]  fsm_sel_pe_b;
    wire [0:0]  fsm_sel_db_in;
    wire        fsm_is_done;

    // --- Datapath Wires ---
    wire signed [31:0] pe_data_out;
    wire signed [31:0] db_data_out;
    wire signed [31:0] ps_data_out;

    reg  signed [31:0] pe_data_in_a;
    reg  signed [31:0] pe_data_in_b;
    reg  signed [31:0] db_data_in;

    // --- Instantiate the 3 Building Blocks ---

    // 1. Processing Element (No change)
    PE u_PE (
        .clk(clk),
        .rst_n(rst_n),
        .op_mode(fsm_pe_op_mode),
        .data_in_a(pe_data_in_a),
        .data_in_b(pe_data_in_b),
        .data_out(pe_data_out)
    );

    // 2. Data Buffer (RAM)
    Data_Buffer u_DataBuffer (
        .clk(clk),
        .we(fsm_db_we),
        .addr(fsm_db_addr),       // Connects to new [9:0] wire
        .data_in(db_data_in),
        .data_out(db_data_out)
    );

    // 3. Parameter Storage (ROM)
    Parameters_Storage u_ParamStore (
        .clk(clk),
        .read_addr(fsm_ps_addr),  // Connects to [8:0] wire
        .data_out(ps_data_out)
    );

    // 4. Instantiate the FSM (The "Manager")
    CNN_Core_FSM u_FSM (
        .clk(clk),
        .rst_n(rst_n),
        .start_inference(start_inference),
        .inference_done(fsm_is_done),
        
        .pe_op_mode(fsm_pe_op_mode),
        .db_addr(fsm_db_addr),    // Connects to new [9:0] wire
        .db_we(fsm_db_we),
        .ps_addr(fsm_ps_addr),
        .sel_pe_a(fsm_sel_pe_a),
        .sel_pe_b(fsm_sel_pe_b),
        .sel_db_in(fsm_sel_db_in)
    );

    // --- Datapath MUX Logic (No change) ---
    always @(*) begin
        case (fsm_sel_pe_a)
            2'b00:   pe_data_in_a = db_data_out;
            2'b01:   pe_data_in_a = pe_data_out;
            2'b10:   pe_data_in_a = 32'sd0;
            default: pe_data_in_a = 32'sd0;
        endcase
    end
    always @(*) begin
        case (fsm_sel_pe_b)
            1'b0:    pe_data_in_b = db_data_out;
            1'b1:    pe_data_in_b = ps_data_out;
            default: pe_data_in_b = 32'sd0;
        endcase
    end
    always @(*) begin
        case (fsm_sel_db_in)
            1'b0:    db_data_in = pe_data_out;
            1'b1:    db_data_in = 32'sd0;
            default: db_data_in = 32'sd0;
        endcase
    end
    
    // --- Top-Level Output Logic (No change) ---
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            inference_done <= 1'b0;
        end
        else begin
            inference_done <= fsm_is_done;
        end
    end

endmodule