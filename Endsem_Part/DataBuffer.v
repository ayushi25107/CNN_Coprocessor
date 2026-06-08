`timescale 1ns / 1ps

module Data_Buffer(
    input clk,
    input we,                  
    input [9:0] addr,         // MODIFIED: 11 bits [10:0] -> 10 bits [9:0]
    input signed [31:0] data_in,
    output reg signed [31:0] data_out
    );

    // --- Memory Definition ---
    // MODIFIED: 2048 locations -> 1024 locations
    reg signed [31:0] buffer_mem [0:1023];

    // --- Read/Write Logic ---
    always @(posedge clk) begin
        if (we) begin
            buffer_mem[addr] <= data_in;
        end
        else begin
            data_out <= buffer_mem[addr];
        end
    end

    // --- Initialzation (for Simulation) ---
    integer i; // Declared outside for compatibility
    initial begin
        // MODIFIED: Loop to 1024
        for (i = 0; i < 1024; i = i + 1) begin
            buffer_mem[i] = 32'sd0;
        end
        
        // This will now load your new 178-line input.hex
        $readmemh("input.hex", buffer_mem, 0);
    end

endmodule