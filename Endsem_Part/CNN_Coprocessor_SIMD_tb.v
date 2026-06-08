`timescale 1ns / 1ps

module CNN_Coprocessor_SIMD_tb;

    localparam CLK_PERIOD = 10;
    reg clk, rst_n, start_inference;
    wire inference_done;
    reg [31:0] cycle_counter;
    reg sim_finished;
    reg signed [31:0] final_logit_0, final_logit_1;

    CNN_Coprocessor_SIMD u_DUT_SIMD (
        .clk(clk),
        .rst_n(rst_n),
        .start_inference(start_inference),
        .inference_done(inference_done)
    );

    always begin
        clk = 0; #(CLK_PERIOD / 2);
        clk = 1; #(CLK_PERIOD / 2);
    end
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cycle_counter <= 0;
        end
        else if (start_inference) begin
             cycle_counter <= 0;
        end
        else if (sim_finished == 0) begin
            cycle_counter <= cycle_counter + 1;
        end
    end

    initial begin
        $display("--- SIMULATION START (NOVEL SIMD Model) ---");
        
        sim_finished = 0;
        start_inference = 0;
        rst_n = 0;
        #(CLK_PERIOD * 5);
        rst_n = 1;
        #(CLK_PERIOD * 10); // Wait for $readmemh

        $display("--- [%t] Asserting start_inference ---", $time);
        start_inference = 1;
        #(CLK_PERIOD);
        start_inference = 0;
        
        $display("--- [%t] Waiting for inference_done ---", $time);
        wait (inference_done == 1'b1);
        
        $display("--- [%t] inference_done received! ---", $time);
        sim_finished = 1;
        
        $display("--- SIMULATION COMPLETE ---");
        $display("NOVEL DESIGN LATENCY: %d cycles", cycle_counter);
        
        #(CLK_PERIOD * 2); 
        
        // Read final logits from DENSE2_OUT_BASE (Addr 0 and 1)
        // The FSM writes them to lane 0 of the 128-bit bus.
        final_logit_0 = u_DUT_SIMD.u_DataBuffer.buffer_mem[0][31:0];
        final_logit_1 = u_DUT_SIMD.u_DataBuffer.buffer_mem[1][31:0];
        
        $display("===================================================");
        $display("--- HARDWARE PREDICTION (NOVEL SIMD) ---");
        if (final_logit_1 > final_logit_0) begin
            $display("Predicted as: 1 (Seizure)");
        end
        else begin
            $display("Predicted as: 0 (Non-Seizure)");
        end
        $display("===================================================");
        
        $finish;
    end

endmodule