`timescale 1ns / 1ps

// This is the module definition Vivado created for us
module PE(
    input clk,
    input rst_n,
    input [2:0] op_mode,
    input signed [31:0] data_in_a,
    input signed [31:0] data_in_b,
    output reg signed [31:0] data_out
    );

    // --- Local Parameters for Operation Modes ---
    // We define human-readable names for our control signals.
    // This makes the code much easier to understand.
    localparam OP_IDLE   = 3'b000; // Do nothing
    localparam OP_ADD    = 3'b001; // A + B (For Bias add, Accumulation)
    localparam OP_MUL    = 3'b010; // A * B (For Convolution, Dense)
    localparam OP_MAX    = 3'b011; // A > B ? A : B (For Max-Pooling)
    localparam OP_RELU   = 3'b100; // A > 0 ? A : 0 (For ReLU Activation)
    
    // --- Internal Wires/Registers ---
    
    // This 'reg' will hold the result of the *combinational* math
    // logic before it gets saved to the final output register.
    reg signed [31:0] result_next;
    
    // The paper's Q16 format is 32 bits. A multiplication of
    // two 32-bit numbers results in a 64-bit number. We need
    // this wide register to hold the intermediate result.
    wire signed [63:0] mul_result_wide;


    // --- Core Logic Block (Combinational) ---
    
    // This block calculates the multiplication.
    // We treat the inputs as signed, and the result is 64 bits.
    assign mul_result_wide = data_in_a * data_in_b;
    
    // This 'always' block is combinational (note the '@*').
    // It acts like a big multiplexer, selecting which operation
    // to perform based on the 'op_mode' signal.
    always @(*) begin
        // By default, keep the result the same to avoid latches
        result_next = data_out; 
        
        case (op_mode)
            OP_ADD: begin
                // Fixed-point addition is just integer addition.
                result_next = data_in_a + data_in_b;
            end
            
            OP_MUL: begin
                // Q16 * Q16 = Q32. We must shift right by 16
                // to get back to Q16 format.
                // We take the 64-bit result and shift it.
                result_next = mul_result_wide >>> 16;
            end
            
            OP_MAX: begin
                // Fixed-point comparison is just integer comparison.
                if (data_in_a > data_in_b)
                    result_next = data_in_a;
                else
                    result_next = data_in_b;
            end
            
            OP_RELU: begin
                // ReLU: if (A > 0), output A, else output 0.
                // We compare against 0 (as a 32-bit signed number).
                if (data_in_a > 32'sd0)
                    result_next = data_in_a;
                else
                    result_next = 32'sd0;
            end
            
            OP_IDLE: begin
                // Do nothing, hold the previous output value.
                result_next = data_out;
            end
            
            default: begin
                // In case of an unknown op_mode, do nothing.
                result_next = data_out;
            end
        endcase
    end
    
    // --- Output Register Block (Sequential) ---
    
    // This 'always' block is sequential (clocked).
    // It saves the output of our combinational logic ('result_next')
    // into the final 'data_out' register on each rising clock edge.
    // This is a standard and safe hardware practice.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin // Active-low reset
            data_out <= 32'sd0; // Reset output to 0
        end
        else begin
            data_out <= result_next;
        end
    end

endmodule