`timescale 1ns / 1ps

module Parameters_Storage_tb;

    // --- Local Parameters ---
    localparam CLK_PERIOD = 10; // 10ns clock period

    // --- Signals ---
    reg clk;
    reg [8:0] read_addr;
    wire signed [31:0] data_out;

    // --- Instantiate the DUT (Parameters_Storage) ---
    Parameters_Storage u_ParamStore (
        .clk(clk),
        .read_addr(read_addr),
        .data_out(data_out)
    );

    // --- Clock Generator ---
    always begin
        clk = 0; #(CLK_PERIOD / 2);
        clk = 1; #(CLK_PERIOD / 2);
    end

    // --- Test Sequence ---
    initial begin
        $display("--- SIMULATION START: Reading Parameters Storage ---");
        
        // Initialize
        read_addr = 0;
        #(CLK_PERIOD * 2); // Wait for reset/startup
        
        // We will just read the first 10 addresses to verify
        // Reading all 315 would be too much spam.
        $display("--- Reading first 10 addresses ---");
        for (integer i = 0; i < 10; i = i + 1) begin
            read_addr = i;
            #(CLK_PERIOD); // Wait for the read to complete
            $display("Address: %d, Data (hex): %h, Data (dec): %d", read_addr, data_out, data_out);
        end
        
        // Let's also check the 29th address (start of conv2)
        $display("--- Reading start of conv2 (address 28) ---");
        read_addr = 28;
        #(CLK_PERIOD);
        $display("Address: %d, Data (hex): %h, Data (dec): %d", read_addr, data_out, data_out);
        
        #(CLK_PERIOD * 2);
        $display("--- SIMULATION COMPLETE ---");
        $finish;
    end

endmodule