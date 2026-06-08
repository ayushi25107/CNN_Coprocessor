`timescale 1ns / 1ps

module Data_Buffer_tb;

    // --- Local Parameters ---
    localparam CLK_PERIOD = 10; // 10ns clock period

    // --- Signals to connect to the Data_Buffer ---
    reg clk;
    reg we;
    reg [10:0] addr;
    reg signed [31:0] data_in;
    wire signed [31:0] data_out;

    // --- Instantiate the Device Under Test (DUT) ---
    Data_Buffer u_DataBuffer (
        .clk(clk),
        .we(we),
        .addr(addr),
        .data_in(data_in),
        .data_out(data_out)
    );

    // --- Clock Generator ---
    always begin
        clk = 0; #(CLK_PERIOD / 2);
        clk = 1; #(CLK_PERIOD / 2);
    end

    // --- Main Test Sequence ---
    initial begin
        $display("--- SIMULATION START: Testing Data_Buffer RAM ---");
        
        // --- 1. Initialization ---
        clk = 0;
        we = 0;       // Start in read mode
        addr = 0;
        data_in = 0;
        #(CLK_PERIOD * 2); // Wait a couple cycles
        
        // --- 2. Write Operation ---
        // Let's write the value '12345' to address '50'
        $display("--- Test 1: Writing 12345 to address 50 ---");
        we = 1'b1;       // Enable Write Mode
        addr = 10'd50;
        data_in = 32'sd12345;
        
        #(CLK_PERIOD); // Wait one clock cycle for the write to complete
        
        // --- 3. Read Operation ---
        // Now, let's read back from address '50'
        $display("--- Test 2: Reading from address 50 ---");
        we = 1'b0;       // Enable Read Mode
        addr = 10'd50;
        data_in = 0;   // data_in doesn't matter during a read
        
        #(CLK_PERIOD); // Wait one cycle for the read to complete
        
        // The read logic in the RAM is combinational, but the
        // output register 'data_out' updates on the next clock.
        // We need to wait one more cycle to see the result.
        #(CLK_PERIOD);
        
        $display("Data out from addr 50: %d", data_out);
        
        // --- 4. Verification ---
        if (data_out == 32'sd12345) begin
            $display("--- TEST PASSED ---");
        end
        else begin
            $display("--- TEST FAILED --- (Expected 12345, got %d)", data_out);
        end

        #(CLK_PERIOD * 2);
        $display("--- SIMULATION COMPLETE ---");
        $finish;
    end

endmodule