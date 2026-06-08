`timescale 1ns / 1ps

// This is the testbench module. It has no inputs or outputs.
module PE_tb;

    // --- Local Parameters ---
    localparam CLK_PERIOD = 10; // 10ns clock period (100MHz)
    
    // We re-define the operation codes here so we can use
    // the same human-readable names in our testbench.
    localparam OP_IDLE   = 3'b000;
    localparam OP_ADD    = 3'b001;
    localparam OP_MUL    = 3'b010;
    localparam OP_MAX    = 3'b011;
    localparam OP_RELU   = 3'b100;

    // --- Q16 Fixed-Point Test Values ---
    // *** THESE ARE MOVED TO THE CORRECT SCOPE ***
    // Q16 = float * 2^16
    // Example: 3.5 = 3.5 * 65536 = 229376
    localparam Q16_3_5    = 32'sd229376; // 3.5
    localparam Q16_2_0    = 32'sd131072; // 2.0
    // The minus sign must be *outside* the sized literal.
    localparam Q16_NEG_0_1  = -32'sd6554;  // -0.1
    localparam Q16_NEG_2_0  = -32'sd131072; // -2.0

    // --- Signals to connect to the PE ---
    
    // 'reg' types are used to *drive* the inputs of our PE
    reg clk;
    reg rst_n;
    reg signed [2:0] op_mode;
    reg signed [31:0] data_in_a;
    reg signed [31:0] data_in_b;

    // 'wire' types are used to *read* the outputs from our PE
    wire signed [31:0] data_out;

    // --- Instantiate the Device Under Test (DUT) ---
    // This is where we create an instance of our PE module
    // and connect our testbench signals to its ports.
    PE u_PE (
        .clk(clk),
        .rst_n(rst_n),
        .op_mode(op_mode),
        .data_in_a(data_in_a),
        .data_in_b(data_in_b),
        .data_out(data_out)
    );

    // --- Clock Generator ---
    // This 'always' block creates a continuous clock signal.
    // It flips 'clk' from 0 to 1, then 1 to 0, every 5ns.
    always begin
        clk = 0; #(CLK_PERIOD / 2);
        clk = 1; #(CLK_PERIOD / 2);
    end

    // --- Main Test Sequence ---
    // This 'initial' block runs once, at the start of the simulation.
    // This is where we write our test cases.
    initial begin
        
        // --- 1. Initialization and Reset ---
        $display("--- SIMULATION START ---");
        rst_n = 0;     // 1. Assert the (active-low) reset
        op_mode = OP_IDLE;
        data_in_a = 0;
        data_in_b = 0;
        #(CLK_PERIOD * 2); // Wait for 2 clock cycles
        rst_n = 1;     // 2. De-assert the reset
        #(CLK_PERIOD);    // Wait for 1 clock cycle for reset to apply

        // --- 2. Test OP_ADD ---
        // We expect 3.5 + 2.0 = 5.5 (Q16: 229376 + 131072 = 360448)
        $display("--- Test 1: ADD (3.5 + 2.0 = 5.5) ---");
        op_mode = OP_ADD;
        data_in_a = Q16_3_5;
        data_in_b = Q16_2_0;
        #(CLK_PERIOD); // Wait one cycle for the PE to calculate and register the output
        $display("A=%d, B=%d, Out=%d (Expected 360448)", data_in_a, data_in_b, data_out);

        // --- 3. Test OP_MUL ---
        // We expect 3.5 * 2.0 = 7.0 (Q16: 7 * 65536 = 458752)
        $display("--- Test 2: MUL (3.5 * 2.0 = 7.0) ---");
        op_mode = OP_MUL;
        data_in_a = Q16_3_5;
        data_in_b = Q16_2_0;
        #(CLK_PERIOD); 
        $display("A=%d, B=%d, Out=%d (Expected 458752)", data_in_a, data_in_b, data_out);
        
        // --- 4. Test OP_MAX (Positive) ---
        // We expect MAX(3.5, 2.0) = 3.5
        $display("--- Test 3: MAX (3.5, 2.0) ---");
        op_mode = OP_MAX;
        data_in_a = Q16_3_5;
        data_in_b = Q16_2_0;
        #(CLK_PERIOD); 
        $display("A=%d, B=%d, Out=%d (Expected %d)", data_in_a, data_in_b, data_out, Q16_3_5);

        // --- 5. Test OP_MAX (Negative) ---
        // We expect MAX(-0.1, -2.0) = -0.1
        $display("--- Test 4: MAX (-0.1, -2.0) ---");
        op_mode = OP_MAX;
        data_in_a = Q16_NEG_0_1;
        data_in_b = Q16_NEG_2_0;
        #(CLK_PERIOD); 
        $display("A=%d, B=%d, Out=%d (Expected %d)", data_in_a, data_in_b, data_out, Q16_NEG_0_1);

        // --- 6. Test OP_RELU (Positive) ---
        // We expect RELU(3.5) = 3.5
        $display("--- Test 5: RELU (3.5) ---");
        op_mode = OP_RELU;
        data_in_a = Q16_3_5;
        data_in_b = 0; // B is ignored for ReLU
        #(CLK_PERIOD); 
        $display("A=%d, Out=%d (Expected %d)", data_in_a, data_out, Q16_3_5);
        
        // --- 7. Test OP_RELU (Negative) ---
        // We expect RELU(-0.1) = 0.0
        $display("--- Test 6: RELU (-0.1) ---");
        op_mode = OP_RELU;
        data_in_a = Q16_NEG_0_1;
        data_in_b = 0; // B is ignored
        #(CLK_PERIOD); 
        $display("A=%d, Out=%d (Expected 0)", data_in_a, data_out);

        // --- 8. Test OP_IDLE ---
        // Output should hold its previous value (which was 0 from the last test)
        $display("--- Test 7: IDLE (Hold Value) ---");
        op_mode = OP_IDLE;
        data_in_a = Q16_3_5; // Change inputs, but output should not change
        data_in_b = Q16_3_5;
        #(CLK_PERIOD); 
        $display("A=%d, B=%d, Out=%d (Expected 0)", data_in_a, data_in_b, data_out);
        
        // --- 9. Finish Simulation ---
        #(CLK_PERIOD * 2); // Wait a final few cycles
        $display("--- SIMULATION COMPLETE ---");
        $finish; // End the simulation
    end

endmodule