
`timescale 1ns / 1ps

module ActivationUnit_tb;

    // Testbench signal declarations
    reg  signed [31:0] data_in_tb;
    wire signed [31:0] data_out_tb;

    // Instantiate the Design Under Test (DUT)
    ActivationUnit uut (
        .data_in(data_in_tb),
        .data_out(data_out_tb)
    );

    // Test sequence
    initial begin
        // Test Case 1: Positive Input
        // Expected output should be the same as the input (12345)
        data_in_tb = 32'd12345;
        #10; // Wait 10ns

        // Test Case 2: Negative Input
        // Expected output should be 0
        data_in_tb = -32'd54321;
        #10; // Wait 10ns

        // End the simulation
        $stop;
    end

endmodule