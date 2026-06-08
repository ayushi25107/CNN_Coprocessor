`timescale 1ns / 1ps

module Data_Buffer_SIMD(
    input clk,
    input we,                  
    input [9:0] addr,         // 10-bit address (1024 locations)
    
    input signed [127:0] data_in,
    output reg signed [127:0] data_out
    );

    // Memory: 1024 locations, 128 bits wide
    reg signed [127:0] buffer_mem [0:1023];

    always @(posedge clk) begin
        if (we) begin
            buffer_mem[addr] <= data_in;
        end
        else begin
            data_out <= buffer_mem[addr];
        end
    end

    // --- Initialzation (Pre-loads 'input.hex') ---
    integer i;
    // Temporary memory to load the 32-bit input
    reg signed [31:0] input_loader [0:177];
    
    initial begin
        // 1. Initialize all memory to 0
        for (i = 0; i < 1024; i = i + 1) begin
            buffer_mem[i] = 128'sd0;
        end
        
        // 2. Load the 32-bit 'input.hex'
        $readmemh("input.hex", input_loader, 0);
        
        // 3. Copy the 32-bit input data into "lane 0" ([31:0])
        //    at addresses 0-177.
        for (i = 0; i < 178; i = i + 1) begin
            buffer_mem[i][31:0] = input_loader[i];
        end
    end

endmodule