`timescale 1ns / 1ps

//
// This is the (FINAL, Corrected State Logic) FSM controller for the NOVEL SIMD architecture.
//
module CNN_Core_FSM_SIMD(
    input clk,
    input rst_n,
    input start_inference,
    output reg inference_done,
    
    // --- Control Signals to Datapath ---
    output reg [2:0]  pe_op_mode,
    output reg        pe_enable_adder_tree,
    output reg [9:0]  db_addr,
    output reg        db_we,
    output reg [8:0]  ps_addr,
    output reg [1:0]  sel_pe_a,
    output reg [0:0]  sel_pe_b,
    output reg [1:0]  sel_db_in
    );

    // --- FSM Main States ---
    localparam STATE_IDLE       = 5'd0;
    // STATE_LOAD_INPUT (5'd1) is skipped (auto-load)
    localparam STATE_CONV1      = 5'd2;
    localparam STATE_RELU1      = 5'd3;
    localparam STATE_MAXPOOL1   = 5'd4;
    localparam STATE_CONV2      = 5'd5;
    localparam STATE_RELU2      = 5'd6;
    localparam STATE_MAXPOOL2   = 5'd7;
    localparam STATE_DENSE1     = 5'd8;
    localparam STATE_RELU_DENSE = 5'd9;
    localparam STATE_DENSE2     = 5'd10;
    localparam STATE_DONE       = 5'd11;
    
    reg [4:0] current_state, next_state;

    // --- Sub-State Definitions ---
    localparam MAC_INIT      = 4'd0;
    localparam MAC_FETCH_IN  = 4'd1;
    localparam MAC_FETCH_WT  = 4'd2;
    localparam MAC_MUL       = 4'd3;
    localparam MAC_ACC_FETCH = 4'd4;
    localparam MAC_ACC_EXEC  = 4'd5;
    localparam MAC_WB_ACC    = 4'd6;
    localparam MAC_BIAS_FETCH_A = 4'd7;
    localparam MAC_BIAS_FETCH_B = 4'd8;
    localparam MAC_BIAS_EXEC = 4'd9;
    localparam MAC_WB_FINAL  = 4'd10;
    
    localparam C2_MAC_REDUCE = 4'd11; // Special for Conv2
    
    // ReLU
    localparam RELU_FETCH = 2'd0;
    localparam RELU_EXEC  = 2'd1;
    localparam RELU_WRITE = 2'd2;
    
    // MaxPool1 (k=3, s=2)
    localparam MP1_FETCH_A = 3'd0;
    localparam MP1_FETCH_B = 3'd1;
    localparam MP1_EXEC_MAX1 = 3'd2;
    localparam MP1_FETCH_C = 3'd3;
    localparam MP1_EXEC_MAX2 = 3'd4;
    localparam MP1_WRITE   = 3'd5;
    
    // MaxPool2 (k=5, s=5)
    localparam MP2_INIT_MAX   = 3'd0;
    localparam MP2_WRITE_INIT = 3'd1;
    localparam MP2_FETCH_VAL  = 3'd2;
    localparam MP2_FETCH_MAX  = 3'd3;
    localparam MP2_EXEC_MAX   = 3'd4;
    localparam MP2_WRITE_MAX  = 3'd5;
    localparam MP2_SAVE_FINAL = 3'd6;

    // --- Sub-State Registers ---
    reg [3:0] mac_state, mac_next_state;
    reg [1:0] relu_state, relu_next_state;
    reg [2:0] mp1_state, mp1_next_state;
    reg [2:0] mp2_state, mp2_next_state;

    // --- Counters ---
    reg [6:0] c1_out_pixel_count;  // 0-86
    reg [2:0] c1_kernel_tap_count; // 0-5
    reg [6:0] r1_counter; // 0-86 (87 lines)
    reg [5:0] mp1_pixel_count;  // 0-42
    reg [1:0] mp1_pool_tap_count; // 0-2
    reg [5:0] c2_out_pixel_count;  // 0-39
    reg [1:0] c2_kernel_tap_count; // 0-3
    reg [5:0] r2_counter; // 0-39
    reg [3:0] mp2_out_pixel_count; // 0-7
    reg [2:0] mp2_pool_tap_count;  // 0-4
    reg [2:0] d1_out_group_count; // 0-4 (5 groups of 4 neurons)
    reg [2:0] d1_in_neuron_count; // 0-7
    reg [2:0] rd_counter; // 0-4 (5 lines)
    reg [0:0] d2_out_neuron_count; // 0-1
    reg [2:0] d2_in_group_count; // 0-4 (5 groups of 4 inputs)

    // --- Memory Map Constants (10-bit address [9:0]) ---
    localparam ACCUM_ADDR_PAR = 10'd1023; // 128-bit wide accum
    localparam ACCUM_ADDR_SGL = 10'd1022; // 32-bit (scalar) accum
    
    localparam INPUT_BASE       = 10'd0;   // 0-177 (178)
    localparam CONV1_OUT_BASE   = 10'd178; // 178-264 (87)
    localparam MP1_OUT_BASE     = 10'd265; // 265-307 (43)
    localparam CONV2_OUT_BASE   = 10'd308; // 308-347 (40)
    localparam MP2_OUT_BASE     = 10'd0;   // 0-7 (8)
    localparam DENSE1_OUT_BASE  = 10'd348; // 348-352 (5 lines of 4 neurons)
    localparam DENSE2_OUT_BASE  = 10'd0;   // 0-1 (2)

    // --- Parameter Map (9-bit address for 128-bit wide ROM) ---
    localparam C1_WEIGHT_BASE = 9'd0;
    localparam C1_BIAS_BASE   = 9'd6;
    localparam C2_WEIGHT_BASE = 9'd7;
    localparam C2_BIAS_BASE   = 9'd11;
    localparam D1_WEIGHT_BASE = 9'd12;
    localparam D1_BIAS_BASE   = 9'd52;
    localparam D2_WEIGHT_BASE = 9'd57;
    localparam D2_BIAS_BASE   = 9'd67;
    
    // --- Helper Registers ---
    reg [9:0]  db_addr_a;
    reg [9:0]  db_addr_out;
    reg [8:0]  ps_addr_w, ps_addr_b;
    reg        last_mac_tap;
    
    // --- State Register ---
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            current_state <= STATE_IDLE;
            mac_state <= MAC_INIT;
            relu_state <= RELU_FETCH;
            mp1_state <= MP1_FETCH_A;
            mp2_state <= MP2_INIT_MAX;
            
            c1_out_pixel_count <= 0; c1_kernel_tap_count <= 0;
            r1_counter <= 0;
            mp1_pixel_count <= 0; mp1_pool_tap_count <= 0;
            c2_out_pixel_count <= 0; c2_kernel_tap_count <= 0;
            r2_counter <= 0;
            mp2_out_pixel_count <= 0; mp2_pool_tap_count <= 0;
            d1_out_group_count <= 0; d1_in_neuron_count <= 0;
            rd_counter <= 0;
            d2_out_neuron_count <= 0; d2_in_group_count <= 0;
        end
        else begin
            current_state <= next_state;
            
            if (next_state != current_state) begin
                mac_state <= MAC_INIT;
                relu_state <= RELU_FETCH;
                mp1_state <= MP1_FETCH_A;
                mp2_state <= MP2_INIT_MAX;
            end
            else begin
                case (current_state)
                    STATE_CONV1, STATE_DENSE1, STATE_DENSE2:
                        mac_state <= mac_next_state;
                    STATE_CONV2:
                        mac_state <= mac_next_state;
                    STATE_RELU1, STATE_RELU_DENSE, STATE_RELU2:
                        relu_state <= relu_next_state;
                    STATE_MAXPOOL1:
                        mp1_state <= mp1_next_state;
                    STATE_MAXPOOL2:
                        mp2_state <= mp2_next_state;
                endcase
            end
            
            // Latch counters
            case (current_state)
                STATE_CONV1: begin
                    if (mac_state == MAC_WB_FINAL && mac_next_state == MAC_INIT) begin
                        if (c1_out_pixel_count == 86) begin
                            c1_out_pixel_count <= 0;
                        end else begin
                            c1_out_pixel_count <= c1_out_pixel_count + 1;
                        end
                    end else if (mac_state == MAC_WB_ACC && mac_next_state == MAC_FETCH_IN) begin
                        c1_kernel_tap_count <= c1_kernel_tap_count + 1;
                    end else if (mac_state == MAC_INIT && mac_next_state == MAC_FETCH_IN) begin
                        c1_kernel_tap_count <= 0;
                    end
                end
                STATE_RELU1: begin
                    if (relu_state == RELU_WRITE && relu_next_state == RELU_FETCH) begin
                        r1_counter <= (r1_counter == 86) ? 0 : r1_counter + 1; // 87 lines
                    end
                end
                STATE_MAXPOOL1: begin
                    if (mp1_state == MP1_WRITE && mp1_next_state == MP1_FETCH_A) begin
                        if (mp1_pixel_count == 42) begin
                            mp1_pixel_count <= 0;
                        end else begin
                            mp1_pixel_count <= mp1_pixel_count + 1;
                        end
                    end else if (mp1_state == MP1_FETCH_A) mp1_pool_tap_count <= 0;
                      else if (mp1_state == MP1_FETCH_B) mp1_pool_tap_count <= 1;
                      else if (mp1_state == MP1_FETCH_C) mp1_pool_tap_count <= 2;
                end
                STATE_CONV2: begin
                    if (mac_state == MAC_WB_FINAL && mac_next_state == MAC_INIT) begin
                        if (c2_out_pixel_count == 39) begin
                            c2_out_pixel_count <= 0;
                        end else begin
                            c2_out_pixel_count <= c2_out_pixel_count + 1;
                        end
                    end else if (mac_state == MAC_WB_ACC && mac_next_state == MAC_FETCH_IN) begin
                        c2_kernel_tap_count <= c2_kernel_tap_count + 1;
                    end else if (mac_state == MAC_INIT && mac_next_state == MAC_FETCH_IN) begin
                        c2_kernel_tap_count <= 0;
                    end
                end
                STATE_RELU2: begin
                    if (relu_state == RELU_WRITE && relu_next_state == RELU_FETCH) begin
                        r2_counter <= (r2_counter == 39) ? 0 : r2_counter + 1;
                    end
                end
                STATE_MAXPOOL2: begin
                    if (mp2_state == MP2_SAVE_FINAL && mp2_next_state == MP2_INIT_MAX) begin
                        mp2_out_pixel_count <= (mp2_out_pixel_count == 7) ? 0 : mp2_out_pixel_count + 1;
                    end else if (mp2_state == MP2_WRITE_INIT) begin
                        mp2_pool_tap_count <= 1;
                    end else if (mp2_state == MP2_WRITE_MAX) begin
                        mp2_pool_tap_count <= mp2_pool_tap_count + 1;
                    end
                end
                STATE_DENSE1: begin
                    if (mac_state == MAC_WB_FINAL && mac_next_state == MAC_INIT) begin
                        if (d1_out_group_count == 4) begin
                            d1_out_group_count <= 0;
                        end else begin
                            d1_out_group_count <= d1_out_group_count + 1;
                        end
                    end else if (mac_state == MAC_WB_ACC && mac_next_state == MAC_FETCH_IN) begin
                        d1_in_neuron_count <= d1_in_neuron_count + 1;
                    end else if (mac_state == MAC_INIT && mac_next_state == MAC_FETCH_IN) begin
                        d1_in_neuron_count <= 0;
                    end
                end
                STATE_RELU_DENSE: begin
                    if (relu_state == RELU_WRITE && relu_next_state == RELU_FETCH) begin
                        rd_counter <= (rd_counter == 4) ? 0 : rd_counter + 1; // 5 lines
                    end
                end
                STATE_DENSE2: begin
                     if (mac_state == MAC_WB_FINAL && mac_next_state == MAC_INIT) begin
                        d2_out_neuron_count <= (d2_out_neuron_count == 1) ? 0 : d2_out_neuron_count + 1;
                    end else if (mac_state == MAC_WB_ACC && mac_next_state == MAC_FETCH_IN) begin
                        d2_in_group_count <= d2_in_group_count + 1;
                    end else if (mac_state == MAC_INIT && mac_next_state == MAC_FETCH_IN) begin
                        d2_in_group_count <= 0;
                    end
                end
            endcase
        end
    end

    // --- Next State Logic (BUG FIX IS HERE) ---
    always @(*) begin
        next_state = current_state;
        
        case (current_state)
            STATE_IDLE: begin
                if (start_inference) next_state = STATE_CONV1;
            end
            STATE_CONV1: begin
                // CORRECT: Wait for counter to finish
                if (c1_out_pixel_count == 86 && mac_state == MAC_WB_FINAL && mac_next_state == MAC_INIT)
                    next_state = STATE_RELU1;
            end
            STATE_RELU1: begin
                // CORRECT: Wait for counter to finish
                if (r1_counter == 86 && relu_state == RELU_WRITE && relu_next_state == RELU_FETCH)
                    next_state = STATE_MAXPOOL1;
            end
            STATE_MAXPOOL1: begin
                // CORRECT: Wait for counter to finish
                if (mp1_pixel_count == 42 && mp1_state == MP1_WRITE && mp1_next_state == MP1_FETCH_A)
                    next_state = STATE_CONV2;
            end
            STATE_CONV2: begin
                // CORRECT: Wait for counter to finish
                if (c2_out_pixel_count == 39 && mac_state == MAC_WB_FINAL && mac_next_state == MAC_INIT)
                    next_state = STATE_RELU2;
            end
            STATE_RELU2: begin
                // CORRECT: Wait for counter to finish
                if (r2_counter == 39 && relu_state == RELU_WRITE && relu_next_state == RELU_FETCH)
                    next_state = STATE_MAXPOOL2;
            end
            STATE_MAXPOOL2: begin
                // CORRECT: Wait for counter to finish
                if (mp2_out_pixel_count == 7 && mp2_state == MP2_SAVE_FINAL && mp2_next_state == MP2_INIT_MAX)
                    next_state = STATE_DENSE1;
            end
            STATE_DENSE1: begin
                // CORRECT: Wait for counter to finish
                if (d1_out_group_count == 4 && mac_state == MAC_WB_FINAL && mac_next_state == MAC_INIT)
                    next_state = STATE_RELU_DENSE;
            end
            STATE_RELU_DENSE: begin
                // CORRECT: Wait for counter to finish
                if (rd_counter == 4 && relu_state == RELU_WRITE && relu_next_state == RELU_FETCH)
                    next_state = STATE_DENSE2;
            end
            STATE_DENSE2: begin
                // CORRECT: Wait for counter to finish
                if (d2_out_neuron_count == 1 && mac_state == MAC_WB_FINAL && mac_next_state == MAC_INIT)
                    next_state = STATE_DONE;
            end
            STATE_DONE: next_state = STATE_IDLE;
            default: next_state = STATE_IDLE;
        endcase
    end
    // --- END BUG FIX ---

    // --- Sub-State FSM Logic ---
    always @(*) begin
        mac_next_state = mac_state;
        relu_next_state = relu_state;
        mp1_next_state = mp1_state;
        mp2_next_state = mp2_state;

        case (current_state)
            STATE_CONV1, STATE_DENSE1: begin
                case (mac_state)
                    MAC_INIT:       mac_next_state = MAC_FETCH_IN;
                    MAC_FETCH_IN:   mac_next_state = MAC_FETCH_WT;
                    MAC_FETCH_WT:   mac_next_state = MAC_MUL;
                    MAC_MUL:        mac_next_state = MAC_ACC_FETCH;
                    MAC_ACC_FETCH:  mac_next_state = MAC_ACC_EXEC;
                    MAC_ACC_EXEC:   mac_next_state = MAC_WB_ACC;
                    MAC_WB_ACC:     mac_next_state = (last_mac_tap) ? MAC_BIAS_FETCH_A : MAC_FETCH_IN;
                    MAC_BIAS_FETCH_A: mac_next_state = MAC_BIAS_FETCH_B;
                    MAC_BIAS_FETCH_B: mac_next_state = MAC_BIAS_EXEC;
                    MAC_BIAS_EXEC:  mac_next_state = MAC_WB_FINAL;
                    MAC_WB_FINAL:   mac_next_state = MAC_INIT;
                    default:        mac_next_state = MAC_INIT;
                endcase
            end
            STATE_CONV2, STATE_DENSE2: begin
                case (mac_state)
                    MAC_INIT:       mac_next_state = MAC_FETCH_IN;
                    MAC_FETCH_IN:   mac_next_state = MAC_FETCH_WT;
                    MAC_FETCH_WT:   mac_next_state = MAC_MUL;
                    MAC_MUL:        mac_next_state = C2_MAC_REDUCE;
                    C2_MAC_REDUCE:  mac_next_state = MAC_ACC_FETCH;
                    MAC_ACC_FETCH:  mac_next_state = MAC_ACC_EXEC;
                    MAC_ACC_EXEC:   mac_next_state = MAC_WB_ACC;
                    MAC_WB_ACC:     mac_next_state = (last_mac_tap) ? MAC_BIAS_FETCH_A : MAC_FETCH_IN;
                    MAC_BIAS_FETCH_A: mac_next_state = MAC_BIAS_FETCH_B;
                    MAC_BIAS_FETCH_B: mac_next_state = MAC_BIAS_EXEC;
                    MAC_BIAS_EXEC:  mac_next_state = MAC_WB_FINAL;
                    MAC_WB_FINAL:   mac_next_state = MAC_INIT;
                    default:        mac_next_state = MAC_INIT;
                endcase
            end
            STATE_RELU1, STATE_RELU_DENSE, STATE_RELU2: begin
                case (relu_state)
                    RELU_FETCH: relu_next_state = RELU_EXEC;
                    RELU_EXEC:  relu_next_state = RELU_WRITE;
                    RELU_WRITE: relu_next_state = RELU_FETCH;
                    default:    relu_next_state = RELU_FETCH;
                endcase
            end
            STATE_MAXPOOL1: begin
                 case (mp1_state)
                    MP1_FETCH_A:   mp1_next_state = MP1_FETCH_B;
                    MP1_FETCH_B:   mp1_next_state = MP1_EXEC_MAX1;
                    MP1_EXEC_MAX1: mp1_next_state = MP1_FETCH_C;
                    MP1_FETCH_C:   mp1_next_state = MP1_EXEC_MAX2;
                    MP1_EXEC_MAX2: mp1_next_state = MP1_WRITE;
                    MP1_WRITE:     mp1_next_state = MP1_FETCH_A;
                    default:       mp1_next_state = MP1_FETCH_A;
                endcase
            end
            STATE_MAXPOOL2: begin
                case (mp2_state)
                    MP2_INIT_MAX:   mp2_next_state = MP2_WRITE_INIT;
                    MP2_WRITE_INIT: mp2_next_state = MP2_FETCH_VAL;
                    MP2_FETCH_VAL:  mp2_next_state = MP2_FETCH_MAX;
                    MP2_FETCH_MAX:  mp2_next_state = MP2_EXEC_MAX;
                    MP2_EXEC_MAX:   mp2_next_state = MP2_WRITE_MAX;
                    MP2_WRITE_MAX:  mp2_next_state = (mp2_pool_tap_count == 4) ? MP2_SAVE_FINAL : MP2_FETCH_VAL;
                    MP2_SAVE_FINAL: mp2_next_state = MP2_INIT_MAX;
                    default:        mp2_next_state = MP2_INIT_MAX;
                endcase
            end
        endcase
    end
    
    // --- Address Calculation Logic ---
    always @(*) begin
        db_addr_a = 0;
        db_addr_out = 0;
        ps_addr_w = 0;
        ps_addr_b = 0;
        last_mac_tap = 1'b0;

        case (current_state)
            STATE_CONV1: begin
                db_addr_a   = INPUT_BASE + (c1_out_pixel_count * 2) + c1_kernel_tap_count;
                ps_addr_w   = C1_WEIGHT_BASE + c1_kernel_tap_count;
                ps_addr_b   = C1_BIAS_BASE;
                db_addr_out = CONV1_OUT_BASE + c1_out_pixel_count;
                last_mac_tap = (c1_kernel_tap_count == 5);
            end
            STATE_RELU1: begin
                db_addr_a = CONV1_OUT_BASE + r1_counter;
                db_addr_out = CONV1_OUT_BASE + r1_counter;
            end
            STATE_MAXPOOL1: begin
                db_addr_a = CONV1_OUT_BASE + (mp1_pixel_count * 2) + mp1_pool_tap_count;
                db_addr_out = MP1_OUT_BASE + mp1_pixel_count;
            end
            STATE_CONV2: begin
                db_addr_a   = MP1_OUT_BASE + (c2_out_pixel_count * 1) + c2_kernel_tap_count;
                ps_addr_w   = C2_WEIGHT_BASE + c2_kernel_tap_count;
                ps_addr_b   = C2_BIAS_BASE;
                db_addr_out = CONV2_OUT_BASE + c2_out_pixel_count;
                last_mac_tap = (c2_kernel_tap_count == 3);
            end
            STATE_RELU2: begin
                db_addr_a = CONV2_OUT_BASE + r2_counter;
                db_addr_out = CONV2_OUT_BASE + r2_counter;
            end
            STATE_MAXPOOL2: begin
                db_addr_a = CONV2_OUT_BASE + (mp2_out_pixel_count * 5) + mp2_pool_tap_count;
                db_addr_out = MP2_OUT_BASE + mp2_out_pixel_count;
            end
            STATE_DENSE1: begin
                db_addr_a   = MP2_OUT_BASE + d1_in_neuron_count;
                ps_addr_w   = D1_WEIGHT_BASE + (d1_in_neuron_count * 5) + d1_out_group_count;
                ps_addr_b   = D1_BIAS_BASE + d1_out_group_count;
                db_addr_out = DENSE1_OUT_BASE + d1_out_group_count;
                last_mac_tap = (d1_in_neuron_count == 7);
            end
            STATE_RELU_DENSE: begin
                db_addr_a = DENSE1_OUT_BASE + rd_counter;
                db_addr_out = DENSE1_OUT_BASE + rd_counter;
            end
            STATE_DENSE2: begin
                db_addr_a   = DENSE1_OUT_BASE + d2_in_group_count;
                ps_addr_w   = D2_WEIGHT_BASE + (d2_in_group_count * 2) + d2_out_neuron_count;
                ps_addr_b   = D2_BIAS_BASE;
                db_addr_out = DENSE2_OUT_BASE + d2_out_neuron_count;
                last_mac_tap = (d2_in_group_count == 4);
            end
        endcase
    end
    

    // --- Output Logic (SYNTAX CORRECTED) ---
    always @(*) begin
        pe_op_mode = 3'b000;
        pe_enable_adder_tree = 1'b0;
        db_addr = 10'd0;
        db_we = 1'b0;
        ps_addr = 9'd0;
        sel_pe_a = 2'b00;
        sel_pe_b = 1'b1;
        sel_db_in = 2'b00;
        inference_done = 1'b0;

        case (current_state)
            STATE_IDLE: begin end
            
            STATE_CONV1: begin
                case (mac_state)
                    MAC_INIT:       begin db_we=1'b1; db_addr=ACCUM_ADDR_PAR; sel_db_in=2'b10; end
                    MAC_FETCH_IN:   begin db_addr=db_addr_a; end
                    MAC_FETCH_WT:   begin ps_addr=ps_addr_w; end
                    MAC_MUL:        begin pe_op_mode=3'b010; sel_pe_a=2'b10; sel_pe_b=1'b1; end
                    MAC_ACC_FETCH:  begin db_addr=ACCUM_ADDR_PAR; end
                    MAC_ACC_EXEC:   begin pe_op_mode=3'b001; sel_pe_a=2'b01; sel_pe_b=1'b0; end
                    MAC_WB_ACC:     begin db_we=1'b1; db_addr=ACCUM_ADDR_PAR; sel_db_in=2'b00; end
                    MAC_BIAS_FETCH_A: begin db_addr=ACCUM_ADDR_PAR; end
                    MAC_BIAS_FETCH_B: begin ps_addr=ps_addr_b; end
                    MAC_BIAS_EXEC:  begin pe_op_mode=3'b001; sel_pe_a=2'b00; sel_pe_b=1'b1; end
                    MAC_WB_FINAL:   begin db_we=1'b1; db_addr=db_addr_out; sel_db_in=2'b00; end
                endcase
            end
            
            STATE_RELU1: begin
                case (relu_state)
                    RELU_FETCH: begin db_addr = db_addr_a; end
                    RELU_EXEC:  begin pe_op_mode = 3'b100; sel_pe_a = 2'b00; end
                    RELU_WRITE: begin db_we = 1'b1; db_addr = db_addr_out; sel_db_in = 2'b00; end
                endcase
            end
            
            STATE_MAXPOOL1: begin
                case (mp1_state)
                    MP1_FETCH_A:   begin db_addr = db_addr_a; end
                    MP1_FETCH_B:   begin db_addr = db_addr_a; end
                    MP1_EXEC_MAX1: begin pe_op_mode=3'b011; sel_pe_a=2'b01; sel_pe_b=1'b0; end
                    MP1_FETCH_C:   begin db_addr = db_addr_a; end
                    MP1_EXEC_MAX2: begin pe_op_mode=3'b011; sel_pe_a=2'b01; sel_pe_b=1'b0; end
                    MP1_WRITE:     begin db_we=1'b1; db_addr=db_addr_out; sel_db_in=2'b00; end
                endcase
            end
            
            STATE_CONV2: begin
                case (mac_state)
                    MAC_INIT:       begin db_we=1'b1; db_addr=ACCUM_ADDR_SGL; sel_db_in=2'b10; end
                    MAC_FETCH_IN:   begin db_addr=db_addr_a; end
                    MAC_FETCH_WT:   begin ps_addr=ps_addr_w; end
                    MAC_MUL:        begin pe_op_mode=3'b010; sel_pe_a=2'b00; sel_pe_b=1'b1; end
                    C2_MAC_REDUCE:  begin pe_op_mode=3'b001; pe_enable_adder_tree=1'b1; end
                    MAC_ACC_FETCH:  begin db_addr=ACCUM_ADDR_SGL; end
                    MAC_ACC_EXEC:   begin pe_op_mode=3'b001; sel_pe_a=2'b11; sel_pe_b=1'b0; end // sel_pe_b=DB
                    MAC_WB_ACC:     begin db_we=1'b1; db_addr=ACCUM_ADDR_SGL; sel_db_in=2'b01; end
                    MAC_BIAS_FETCH_A: begin db_addr=ACCUM_ADDR_SGL; end
                    MAC_BIAS_FETCH_B: begin ps_addr=ps_addr_b; end
                    MAC_BIAS_EXEC:  begin pe_op_mode=3'b001; sel_pe_a=2'b10; sel_pe_b=1'b1; end
                    MAC_WB_FINAL:   begin db_we=1'b1; db_addr=db_addr_out; sel_db_in=2'b01; end
                endcase
            end
            
            STATE_RELU2: begin
                case (relu_state)
                    RELU_FETCH: begin db_addr = db_addr_a; end
                    RELU_EXEC:  begin pe_op_mode = 3'b100; sel_pe_a = 2'b10; end
                    RELU_WRITE: begin db_we = 1'b1; db_addr = db_addr_out; sel_db_in = 2'b01; end
                endcase
            end
            
            STATE_MAXPOOL2: begin
                case (mp2_state)
                    MP2_INIT_MAX:   begin db_addr = db_addr_a; end
                    MP2_WRITE_INIT: begin db_we=1'b1; db_addr=ACCUM_ADDR_SGL; sel_db_in=2'b01; pe_op_mode=3'b001; sel_pe_a=2'b10; sel_pe_b=1'b0; end
                    MP2_FETCH_VAL:  begin db_addr = db_addr_a; end
                    MP2_FETCH_MAX:  begin db_addr = ACCUM_ADDR_SGL; end
                    MP2_EXEC_MAX:   begin pe_op_mode=3'b011; sel_pe_a=2'b01; sel_pe_b=1'b0; end
                    MP2_WRITE_MAX:  begin db_we=1'b1; db_addr=ACCUM_ADDR_SGL; sel_db_in=2'b01; end
                    MP2_SAVE_FINAL: begin db_we=1'b1; db_addr=db_addr_out; sel_db_in=2'b01; pe_op_mode=3'b001; sel_pe_a=2'b10; sel_pe_b=1'b0; end
                endcase
            end
            
            STATE_DENSE1: begin
                case (mac_state)
                    MAC_INIT:       begin db_we=1'b1; db_addr=ACCUM_ADDR_PAR; sel_db_in=2'b10; end
                    MAC_FETCH_IN:   begin db_addr=db_addr_a; end
                    MAC_FETCH_WT:   begin ps_addr=ps_addr_w; end
                    MAC_MUL:        begin pe_op_mode=3'b010; sel_pe_a=2'b10; sel_pe_b=1'b1; end
                    MAC_ACC_FETCH:  begin db_addr=ACCUM_ADDR_PAR; end
                    MAC_ACC_EXEC:   begin pe_op_mode=3'b001; sel_pe_a=2'b01; sel_pe_b=1'b0; end
                    MAC_WB_ACC:     begin db_we=1'b1; db_addr=ACCUM_ADDR_PAR; sel_db_in=2'b00; end
                    MAC_BIAS_FETCH_A: begin db_addr=ACCUM_ADDR_PAR; end
                    MAC_BIAS_FETCH_B: begin ps_addr=ps_addr_b; end
                    MAC_BIAS_EXEC:  begin pe_op_mode=3'b001; sel_pe_a=2'b00; sel_pe_b=1'b1; end
                    MAC_WB_FINAL:   begin db_we=1'b1; db_addr=db_addr_out; sel_db_in=2'b00; end
                endcase
            end
            
            STATE_RELU_DENSE: begin
                case (relu_state)
                    RELU_FETCH: begin db_addr = db_addr_a; end
                    RELU_EXEC:  begin pe_op_mode = 3'b100; sel_pe_a = 2'b00; end
                    RELU_WRITE: begin db_we = 1'b1; db_addr = db_addr_out; sel_db_in = 2'b00; end
                endcase
            end
            
            STATE_DENSE2: begin
                case (mac_state)
                    MAC_INIT:       begin db_we=1'b1; db_addr=ACCUM_ADDR_SGL; sel_db_in=2'b10; end
                    MAC_FETCH_IN:   begin db_addr=db_addr_a; end
                    MAC_FETCH_WT:   begin ps_addr=ps_addr_w; end
                    MAC_MUL:        begin pe_op_mode=3'b010; sel_pe_a=2'b00; sel_pe_b=1'b1; end
                    C2_MAC_REDUCE:  begin pe_op_mode=3'b001; pe_enable_adder_tree=1'b1; end
                    MAC_ACC_FETCH:  begin db_addr=ACCUM_ADDR_SGL; end
                    MAC_ACC_EXEC:   begin pe_op_mode=3'b001; sel_pe_a=2'b11; sel_pe_b=1'b0; end
                    MAC_WB_ACC:     begin db_we=1'b1; db_addr=ACCUM_ADDR_SGL; sel_db_in=2'b01; end
                    MAC_BIAS_FETCH_A: begin db_addr=ACCUM_ADDR_SGL; end
                    MAC_BIAS_FETCH_B: begin ps_addr=ps_addr_b; end
                    MAC_BIAS_EXEC:  begin pe_op_mode=3'b001; sel_pe_a=2'b10; sel_pe_b=1'b1; end
                    MAC_WB_FINAL:   begin db_we=1'b1; db_addr=db_addr_out; sel_db_in=2'b01; end
                endcase
            end
            
            STATE_DONE: begin
                inference_done = 1'b1;
            end
        endcase
    end

endmodule