`timescale 1ns / 1ps

module Parameters_Storage(
    input clk,
    input [8:0] read_addr, // 9 bits is still correct (2^9 = 512)
    output reg signed [31:0] data_out
    );

    // --- Memory Definition ---
    // MODIFIED: Size is 267 (0 to 266)
    reg signed [31:0] storage_mem [0:266];

    // --- Memory Initialization ---
    initial begin
        // This will now load your new 267-line weights.hex
        $readmemh("weights.hex", storage_mem);
    end

    // --- Read Logic ---
    always @(posedge clk) begin
        data_out <= storage_mem[read_addr];
    end

endmodule