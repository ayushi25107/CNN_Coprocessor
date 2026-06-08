`timescale 1ns / 1ps

module PE_Array_SIMD(
    input clk,
    input rst_n,
    input [2:0] op_mode, 
    input enable_adder_tree, 
    
    input signed [31:0] data_in_a_0,
    input signed [31:0] data_in_a_1,
    input signed [31:0] data_in_a_2,
    input signed [31:0] data_in_a_3,
    
    input signed [31:0] data_in_b_0,
    input signed [31:0] data_in_b_1,
    input signed [31:0] data_in_b_2,
    input signed [31:0] data_in_b_3,
    
    output reg signed [31:0] data_out_0,
    output reg signed [31:0] data_out_1,
    output reg signed [31:0] data_out_2,
    output reg signed [31:0] data_out_3,
    output reg signed [31:0] data_out_summed
    );

    wire signed [31:0] pe_out_0;
    wire signed [31:0] pe_out_1;
    wire signed [31:0] pe_out_2;
    wire signed [31:0] pe_out_3;

    PE u_PE0 (
        .clk(clk), .rst_n(rst_n), .op_mode(op_mode),
        .data_in_a(data_in_a_0), .data_in_b(data_in_b_0), .data_out(pe_out_0)
    );
    PE u_PE1 (
        .clk(clk), .rst_n(rst_n), .op_mode(op_mode),
        .data_in_a(data_in_a_1), .data_in_b(data_in_b_1), .data_out(pe_out_1)
    );
    PE u_PE2 (
        .clk(clk), .rst_n(rst_n), .op_mode(op_mode),
        .data_in_a(data_in_a_2), .data_in_b(data_in_b_2), .data_out(pe_out_2)
    );
    PE u_PE3 (
        .clk(clk), .rst_n(rst_n), .op_mode(op_mode),
        .data_in_a(data_in_a_3), .data_in_b(data_in_b_3), .data_out(pe_out_3)
    );

    reg signed [31:0] sum_stage1_a;
    reg signed [31:0] sum_stage1_b;
    reg signed [31:0] sum_stage2;

    always @(*) begin
        sum_stage1_a = pe_out_0 + pe_out_1;
        sum_stage1_b = pe_out_2 + pe_out_3;
        sum_stage2 = sum_stage1_a + sum_stage1_b;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            data_out_0 <= 32'sd0;
            data_out_1 <= 32'sd0;
            data_out_2 <= 32'sd0;
            data_out_3 <= 32'sd0;
            data_out_summed <= 32'sd0;
        end
        else begin
            data_out_0 <= pe_out_0;
            data_out_1 <= pe_out_1;
            data_out_2 <= pe_out_2;
            data_out_3 <= pe_out_3;
            
            if (enable_adder_tree) begin
                data_out_summed <= sum_stage2;
            end
            else begin
                data_out_summed <= data_out_summed; 
            end
        end
    end
    
endmodule