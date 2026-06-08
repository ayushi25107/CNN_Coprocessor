`timescale 1ns / 1ps

//
// This is the (FINAL, CORRECTED) TOP-LEVEL module for the NOVEL SIMD architecture.
// The sel_db_in MUX logic is now correct.
//
module CNN_Coprocessor_SIMD(
    input clk,
    input rst_n,
    input start_inference,
    output reg inference_done
    );

    // --- FSM Control Signals ---
    wire [2:0]  fsm_pe_op_mode;
    wire        fsm_pe_enable_adder_tree;
    wire [9:0]  fsm_db_addr;
    wire        fsm_db_we;
    wire [8:0]  fsm_ps_addr;
    wire [1:0]  fsm_sel_pe_a;
    wire [0:0]  fsm_sel_pe_b;
    wire [1:0]  fsm_sel_db_in;
    wire        fsm_is_done;

    // --- Datapath Wires ---
    wire signed [127:0] db_data_out;
    wire signed [127:0] ps_data_out;
    reg  signed [127:0] db_data_in;
    
    reg  signed [31:0] pe_array_in_a_0, pe_array_in_a_1, pe_array_in_a_2, pe_array_in_a_3;
    reg  signed [31:0] pe_array_in_b_0, pe_array_in_b_1, pe_array_in_b_2, pe_array_in_b_3;
    
    wire signed [31:0] pe_array_out_0, pe_array_out_1, pe_array_out_2, pe_array_out_3;
    wire signed [31:0] pe_array_out_summed;

    // --- Instantiate Blocks ---
    PE_Array_SIMD u_PE_Array (
        .clk(clk), .rst_n(rst_n),
        .op_mode(fsm_pe_op_mode),
        .enable_adder_tree(fsm_pe_enable_adder_tree),
        .data_in_a_0(pe_array_in_a_0), .data_in_a_1(pe_array_in_a_1),
        .data_in_a_2(pe_array_in_a_2), .data_in_a_3(pe_array_in_a_3),
        .data_in_b_0(pe_array_in_b_0), .data_in_b_1(pe_array_in_b_1),
        .data_in_b_2(pe_array_in_b_2), .data_in_b_3(pe_array_in_b_3),
        .data_out_0(pe_array_out_0),   .data_out_1(pe_array_out_1),
        .data_out_2(pe_array_out_2),   .data_out_3(pe_array_out_3),
        .data_out_summed(pe_array_out_summed)
    );

    Data_Buffer_SIMD u_DataBuffer (
        .clk(clk), .we(fsm_db_we), .addr(fsm_db_addr),
        .data_in(db_data_in), .data_out(db_data_out)
    );

    Parameters_Storage_SIMD u_ParamStore (
        .clk(clk), .read_addr(fsm_ps_addr), .data_out(ps_data_out)
    );
    
    CNN_Core_FSM_SIMD u_FSM (
        .clk(clk), .rst_n(rst_n), .start_inference(start_inference),
        .inference_done(fsm_is_done),
        .pe_op_mode(fsm_pe_op_mode),
        .pe_enable_adder_tree(fsm_pe_enable_adder_tree),
        .db_addr(fsm_db_addr), .db_we(fsm_db_we), .ps_addr(fsm_ps_addr),
        .sel_pe_a(fsm_sel_pe_a), .sel_pe_b(fsm_sel_pe_b), .sel_db_in(fsm_sel_db_in)
    );

    // --- Datapath MUX Logic ---
    always @(*) begin // MUX for PE Array Input A
        case (fsm_sel_pe_a)
            2'b00: begin // Parallel Data (4 lanes from Data Buffer)
                pe_array_in_a_0 = db_data_out[31:0];
                pe_array_in_a_1 = db_data_out[63:32];
                pe_array_in_a_2 = db_data_out[95:64];
                pe_array_in_a_3 = db_data_out[127:96];
            end
            2'b01: begin // Parallel Accum (4 lanes from PE Array Output)
                pe_array_in_a_0 = pe_array_out_0;
                pe_array_in_a_1 = pe_array_out_1;
                pe_array_in_a_2 = pe_array_out_2;
                pe_array_in_a_3 = pe_array_out_3;
            end
            2'b10: begin // Broadcast Data (1 lane from DB [31:0])
                pe_array_in_a_0 = db_data_out[31:0];
                pe_array_in_a_1 = db_data_out[31:0];
                pe_array_in_a_2 = db_data_out[31:0];
                pe_array_in_a_3 = db_data_out[31:0];
            end
            2'b11: begin // Broadcast Sum (1 lane from PE Array Summed)
                pe_array_in_a_0 = pe_array_out_summed;
                pe_array_in_a_1 = pe_array_out_summed;
                pe_array_in_a_2 = pe_array_out_summed;
                pe_array_in_a_3 = pe_array_out_summed;
            end
            default: begin
                pe_array_in_a_0 = 32'sd0; pe_array_in_a_1 = 32'sd0;
                pe_array_in_a_2 = 32'sd0; pe_array_in_a_3 = 32'sd0;
            end
        endcase
    end
    always @(*) begin // MUX for PE Array Input B
        if (fsm_sel_pe_b == 1'b1) begin // From Param ROM
            pe_array_in_b_0 = ps_data_out[31:0];
            pe_array_in_b_1 = ps_data_out[63:32];
            pe_array_in_b_2 = ps_data_out[95:64];
            pe_array_in_b_3 = ps_data_out[127:96];
        end
        else begin // From Data RAM
            pe_array_in_b_0 = db_data_out[31:0];
            pe_array_in_b_1 = db_data_out[63:32];
            pe_array_in_b_2 = db_data_out[95:64];
            pe_array_in_b_3 = db_data_out[127:96];
        end
    end
    
    // MUX for Data Buffer Input
    always @(*) begin
        case (fsm_sel_db_in)
            2'b00: begin // Parallel write
                db_data_in[31:0]   = pe_array_out_0;
                db_data_in[63:32]  = pe_array_out_1;
                db_data_in[95:64]  = pe_array_out_2;
                db_data_in[127:96] = pe_array_out_3;
            end
            
            // *** THIS IS THE BUG FIX ***
            2'b01: begin // Scalar write (from SUMMED output)
                db_data_in[31:0]   = pe_array_out_summed; // <-- CORRECT
                db_data_in[63:32]  = 32'sd0;
                db_data_in[95:64]  = 32'sd0;
                db_data_in[127:96] = 32'sd0;
            end
            // *** END BUG FIX ***
            
            2'b10: begin // Constant 0
                db_data_in = 128'sd0;
            end
            default: begin
                db_data_in = 128'sd0;
            end
        endcase
    end
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) inference_done <= 1'b0;
        else        inference_done <= fsm_is_done;
    end

endmodule