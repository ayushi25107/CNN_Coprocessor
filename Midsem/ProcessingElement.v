//
// Processing Element (PE) - Corrected 2-Stage Pipeline Version
//

module ProcessingElement(
    input wire          clk,
    input wire          rst,

    // Data inputs in 32Q16 format
    input wire signed [31:0]   data_in,
    input wire signed [31:0]   weight_in,
    input wire signed [31:0]   psum_in,

    // Output in 32Q16 format
    output reg signed [31:0]  psum_out
);

    // Pipeline registers
    reg signed [63:0] mult_result_reg; // Stage 1: Store multiplication result

    always @(posedge clk) begin
        if (rst) begin
            mult_result_reg <= 64'd0;
            psum_out        <= 32'd0;
        end else begin
            // -- Stage 1: Multiplication --
            // Perform multiplication and register the result.
            mult_result_reg <= data_in * weight_in;

            // -- Stage 2: Truncation and Accumulation --
            // Use the registered (stable) multiplication result from the previous cycle.
            psum_out <= mult_result_reg[47:16] + psum_in;
        end
    end

endmodule