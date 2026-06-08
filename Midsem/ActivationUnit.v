//
// Activation Unit for the CNN Accelerator
// Implements the Rectified Linear Unit (ReLU) function.
//

module ActivationUnit(
    input wire signed [31:0]  data_in,
    output wire signed [31:0] data_out
);

    // The ReLU logic is combinational.
    // If the most significant bit (sign bit) is 1, the number is negative, so output 0.
    // Otherwise, the number is positive or zero, so pass it through.
    assign data_out = (data_in[31] == 1'b1) ? 32'd0 : data_in;

endmodule