`timescale 1ns / 1ps

module Parameters_Storage_SIMD(
    input clk,
    input [8:0] read_addr,
    output reg signed [127:0] data_out
    );

    // 9-bit address = 512 locations.
    // Our 'weights_128bit.hex' is small, but this is fine.
    reg signed [127:0] storage_mem [0:511];

    initial begin
        // Loads the 128-bit wide hex file
        $readmemh("weights_128bit.hex", storage_mem);
    end

    always @(posedge clk) begin
        data_out <= storage_mem[read_addr];
    end

endmodule