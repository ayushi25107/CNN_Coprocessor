`timescale 1ns / 1ps

module CNN_Coprocessor_tb;

    // --- Local Parameters ---
    localparam CLK_PERIOD = 10; // 10ns clock period

    // --- Signals ---
    reg clk;
    reg rst_n;
    reg start_inference;
    wire inference_done;
    
    // Counter for latency
    reg [31:0] cycle_counter;
    reg sim_finished;
    
    // Registers to hold the final result
    reg signed [31:0] final_logit_0;
    reg signed [31:0] final_logit_1;


    // --- Instantiate the DUT ---
    // (This instance is correct for your new design)
    CNN_Coprocessor u_DUT (
        .clk(clk),
        .rst_n(rst_n),
        .start_inference(start_inference),
        .inference_done(inference_done)
    );

    // --- Clock Generator ---
    always begin
        clk = 0; #(CLK_PERIOD / 2);
        clk = 1; #(CLK_PERIOD / 2);
    end
    
    // --- Cycle Counter ---
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cycle_counter <= 0;
        end
        else if (start_inference) begin
             cycle_counter <= 0; // Reset counter on start
        end
        else if (sim_finished == 0) begin
            cycle_counter <= cycle_counter + 1;
        end
    end

    // --- Test Sequence ---
    initial begin
        $display("--- SIMULATION START (178-Input Model) ---");
        
        // 1. Initialize
        sim_finished = 0;
        start_inference = 0;
        rst_n = 0;
        #(CLK_PERIOD * 5);
        rst_n = 1;
        #(CLK_PERIOD * 5); // Wait for $readmemh

        // 2. Start Inference
        $display("--- [%t] Asserting start_inference ---", $time);
        start_inference = 1;
        #(CLK_PERIOD);
        start_inference = 0;
        
        // 3. Wait for Done
        $display("--- [%t] Waiting for inference_done ---", $time);
        wait (inference_done == 1'b1);
        
        $display("--- [%t] inference_done received! ---", $time);
        sim_finished = 1; // Stop the counter
        
        // 4. Report Latency
        $display("--- SIMULATION COMPLETE ---");
        $display("LATENCY: %d cycles", cycle_counter);
        
        // 5. Read Final Output Values
        #(CLK_PERIOD * 2); 
        
        // Read from the Data Buffer's internal memory
        // This path is correct as the new DENSE2_OUT_BASE is 0.
        // We are reading from buffer_mem[0] and buffer_mem[1]
        final_logit_0 = u_DUT.u_DataBuffer.buffer_mem[0];
        final_logit_1 = u_DUT.u_DataBuffer.buffer_mem[1];
        
        // --- FINAL PREDICTION BLOCK ---
        $display("===================================================");
        $display("--- HARDWARE PREDICTION ---");
        if (final_logit_1 > final_logit_0) begin
            // If logit 1 > logit 0, predict Class 1
            $display("Predicted as: 1 (Seizure)");
        end
        else begin
            // Otherwise, predict Class 0
            $display("Predicted as: 0 (Non-Seizure)");
        end
        $display("===================================================");
        
        $finish;
    end

endmodule