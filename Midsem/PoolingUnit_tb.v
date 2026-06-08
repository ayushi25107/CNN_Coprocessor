
`timescale 1ns / 1ps

module PoolingUnit_tb;

    // Testbench signal declarations
    reg signed [31:0] data_in_A_tb;
    reg signed [31:0] data_in_B_tb;
    wire signed [31:0] data_out_tb;

    // Instantiate the Design Under Test (DUT)
    PoolingUnit uut (
        .data_in_A(data_in_A_tb),
        .data_in_B(data_in_B_tb),
        .data_out(data_out_tb)
    );

    // Test sequence
    initial begin
        // Test Case 1: A > B
        // Expected output should be 50000
        data_in_A_tb = 32'd50000;
        data_in_B_tb = 32'd10000;
        #10; // Wait 10ns

        // Test Case 2: B > A
        // Expected output should be 90000
        data_in_A_tb = 32'd20000;
        data_in_B_tb = 32'd90000;
        #10; // Wait 10ns
        
        // Test Case 3: B is negative, A is positive
        // Expected output should be 5000
        data_in_A_tb = 32'd5000;
        data_in_B_tb = -32'd8000;
        #10; // Wait 10ns

        // End the simulation
        $stop;
    end

endmodule