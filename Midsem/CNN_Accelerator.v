//
// Top-Level CNN Accelerator (Definitive Final Version)
//

module CNN_Accelerator(
    input wire clk,
    input wire rst,
    input wire start,
    output reg done
);

    // -- State Machine with 2 Wait States for PE Pipeline --
    localparam IDLE           = 5'b00000;
    localparam FETCH_DATA     = 5'b00001;
    localparam FETCH_WEIGHTS  = 5'b00010;
    localparam COMPUTE        = 5'b00011;
    localparam WAIT_COMPUTE_1 = 5'b00100; // Wait Cycle 1
    localparam WAIT_COMPUTE_2 = 5'b00101; // Wait Cycle 2
    localparam SUM_ACTIVATE   = 5'b00110;
    localparam STORE          = 5'b00111;

    reg [4:0] state, next_state;

    // -- Wires, Registers, and Memories --
    wire [31:0] param_read_data, data_read_data;
    reg  [12:0] param_addr;
    reg  [8:0]  data_addr;
    reg  [0:0]  data_write_en;
    reg  [31:0] data_write_data;
    reg signed [31:0] data_reg [0:2], weight_reg [0:2];
    reg [1:0] fetch_counter;
    wire signed [31:0] pe_output [0:2];
    reg signed [31:0] sum_stage1, final_sum;
    wire signed [31:0] relu_output;

    // -- Instantiate All Sub-Modules --
    design_1_wrapper memory_subsystem (
        .clka_0(clk), .ena_0(1'b1), .wea_0(data_write_en), .addra_0(data_addr), .dina_0(data_write_data), .douta_0(data_read_data),
        .clka_1(clk), .ena_1(1'b1), .wea_1(4'b0), .addra_1(param_addr), .dina_1(32'd0), .douta_1(param_read_data)
    );

    ProcessingElement pe0 (.clk(clk), .rst(rst), .data_in(data_reg[0]), .weight_in(weight_reg[0]), .psum_in(32'd0), .psum_out(pe_output[0]));
    ProcessingElement pe1 (.clk(clk), .rst(rst), .data_in(data_reg[1]), .weight_in(weight_reg[1]), .psum_in(32'd0), .psum_out(pe_output[1]));
    ProcessingElement pe2 (.clk(clk), .rst(rst), .data_in(data_reg[2]), .weight_in(weight_reg[2]), .psum_in(32'd0), .psum_out(pe_output[2]));

    ActivationUnit relu (.data_in(final_sum), .data_out(relu_output));

    // -- State Machine & Control Logic --
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= IDLE; fetch_counter <= 2'd0; sum_stage1 <= 32'd0; final_sum <= 32'd0;
        end else begin
            state <= next_state;
            if (next_state == FETCH_DATA && state != FETCH_DATA) fetch_counter <= 2'd0;
            else if (next_state == FETCH_WEIGHTS && state != FETCH_WEIGHTS) fetch_counter <= 2'd0;
            else if (state == FETCH_DATA || state == FETCH_WEIGHTS) fetch_counter <= fetch_counter + 1;
            
            if (state == FETCH_DATA) data_reg[fetch_counter] <= data_read_data;
            if (state == FETCH_WEIGHTS) weight_reg[fetch_counter] <= param_read_data;
            
            if (state == WAIT_COMPUTE_2) sum_stage1 <= pe_output[0] + pe_output[1];
            if (state == SUM_ACTIVATE) final_sum <= sum_stage1 + pe_output[2];
        end
    end

    always @(*) begin
        next_state = state;
        done = 1'b0; data_write_en = 1'b0; data_addr = 9'd0; param_addr = 13'd0;

        case (state)
            IDLE:           if (start) next_state = FETCH_DATA;
            FETCH_DATA:     begin data_addr = fetch_counter; if (fetch_counter == 2'd2) next_state = FETCH_WEIGHTS; end
            FETCH_WEIGHTS:  begin param_addr = fetch_counter; if (fetch_counter == 2'd2) next_state = COMPUTE; end
            COMPUTE:        next_state = WAIT_COMPUTE_1;
            WAIT_COMPUTE_1: next_state = WAIT_COMPUTE_2;
            WAIT_COMPUTE_2: next_state = SUM_ACTIVATE;
            SUM_ACTIVATE:   begin data_write_data = relu_output; next_state = STORE; end
            STORE:          begin data_write_en = 1'b1; data_addr = 9'd100; done = 1'b1; next_state = IDLE; end
            default:        next_state = IDLE;
        endcase
    end
endmodule