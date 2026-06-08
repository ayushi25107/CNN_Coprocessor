
`timescale 1ns / 1ps

module PE_tb;

    // Testbench signal declarations
    reg clk;
    reg rst;
    reg signed [31:0] data_in_tb;
    reg signed [31:0] weight_in_tb;
    reg signed [31:0] psum_in_tb;
    wire signed [31:0] psum_out_tb;

    // Instantiate the Design Under Test (DUT)
    ProcessingElement uut (
        .clk(clk),
        .rst(rst),
        .data_in(data_in_tb),
        .weight_in(weight_in_tb),
        .psum_in(psum_in_tb),
        .psum_out(psum_out_tb)
    );

    // Clock generator
    initial begin
        clk = 0;
        forever #5 clk = ~clk; // Create a 10ns period clock (100 MHz)
    end

    // Test sequence
    initial begin
        // 1. Initialize all inputs
        rst = 1; // Assert reset
        data_in_tb = 0;
        weight_in_tb = 0;
        psum_in_tb = 0;
        #20; // Wait for 20ns

        // 2. De-assert reset
        rst = 0;
        #10;

        // 3. Apply a test case
        // Let's test with the values from your Colab notebook.
        // Float: data=1.5, weight=0.40363, psum_in=0
        // Fixed-point (Q16): data=98304, weight=26452, psum_in=0
        // Expected result: (1.5 * 0.40363) + 0 = 0.605445 -> 39679 in Q16
        data_in_tb   = 32'd98304;
        weight_in_tb = 32'd26452;
        psum_in_tb   = 32'd0;
        #20; // Wait for the calculation to complete

        // 4. End the simulation
        $stop;
    end

endmodule