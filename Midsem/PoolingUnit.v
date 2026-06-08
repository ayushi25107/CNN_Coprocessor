//
// Pooling Unit for the CNN Accelerator
// Finds the maximum of two input values (a basic 2-input MaxPool).
//

module PoolingUnit(
    input wire signed [31:0]  data_in_A,
    input wire signed [31:0]  data_in_B,
    output reg signed [31:0] data_out
);

    // This is a combinational block that updates whenever an input changes.
    always @(*) begin
        if (data_in_A > data_in_B) begin
            data_out = data_in_A;
        end else begin
            data_out = data_in_B;
        end
    end

endmodule