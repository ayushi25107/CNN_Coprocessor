`timescale 1ns / 1ps

module CNN_Accelerator_tb;
    reg clk;
    reg rst;
    reg start;
    wire done;

    CNN_Accelerator uut (
        .clk(clk), .rst(rst), .start(start), .done(done)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin
        rst = 1;
        start = 0;
        #20;
        rst = 0;

        @(posedge clk);

        start = 1;
        @(posedge clk);
        start = 0;

        wait (done == 1'b1);
        #20;

        $display("SUCCESS: Simulation completed. Check the waveform.");
        $stop;
    end
endmodule