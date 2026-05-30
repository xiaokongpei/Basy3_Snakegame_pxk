`timescale 1ns / 1ps

module basys3_seg_snake_top(
    input  wire clk100,
    input  wire btnU,
    input  wire btnD,
    input  wire btnL,
    input  wire btnR,
    input  wire btnC,
    output reg  [6:0] seg,
    output wire       dp,
    output reg  [3:0] an
);

    localparam SEG_A = 3'd0;
    localparam SEG_B = 3'd1;
    localparam SEG_C = 3'd2;
    localparam SEG_D = 3'd3;
    localparam SEG_E = 3'd4;
    localparam SEG_F = 3'd5;

    wire up_pulse;
    wire down_pulse;
    wire left_pulse;
    wire right_pulse;
    wire center_pulse;

    reg [15:0] por_cnt = 16'd0;
    reg [1:0] digit_col;
    reg [2:0] head_seg;

    wire rst = ~&por_cnt;

    assign dp = 1'b1;

    always @(posedge clk100) begin
        if (rst)
            por_cnt <= por_cnt + 1'b1;
    end

    seg_snake_debounce_pulse u_db_up (
        .clk(clk100),
        .rst(rst),
        .noisy(btnU),
        .pulse(up_pulse)
    );

    seg_snake_debounce_pulse u_db_down (
        .clk(clk100),
        .rst(rst),
        .noisy(btnD),
        .pulse(down_pulse)
    );

    seg_snake_debounce_pulse u_db_left (
        .clk(clk100),
        .rst(rst),
        .noisy(btnL),
        .pulse(left_pulse)
    );

    seg_snake_debounce_pulse u_db_right (
        .clk(clk100),
        .rst(rst),
        .noisy(btnR),
        .pulse(right_pulse)
    );

    seg_snake_debounce_pulse u_db_center (
        .clk(clk100),
        .rst(rst),
        .noisy(btnC),
        .pulse(center_pulse)
    );

    always @(posedge clk100) begin
        if (rst || center_pulse) begin
            digit_col <= 2'd0;
            head_seg  <= SEG_A;
        end else if (up_pulse) begin
            case (head_seg)
                SEG_B: head_seg <= SEG_A;
                SEG_C: head_seg <= SEG_B;
                SEG_E: head_seg <= SEG_F;
                SEG_F: head_seg <= SEG_A;
                default: head_seg <= head_seg;
            endcase
        end else if (down_pulse) begin
            case (head_seg)
                SEG_A: head_seg <= SEG_D;
                SEG_B: head_seg <= SEG_C;
                SEG_F: head_seg <= SEG_E;
                SEG_E: head_seg <= SEG_D;
                default: head_seg <= head_seg;
            endcase
        end else if (left_pulse) begin
            case (head_seg)
                SEG_A: head_seg <= SEG_F;
                SEG_D: head_seg <= SEG_E;
                SEG_B: head_seg <= SEG_A;
                SEG_C: head_seg <= SEG_D;
                SEG_F: begin
                    if (digit_col != 2'd0) begin
                        digit_col <= digit_col - 1'b1;
                        head_seg <= SEG_B;
                    end
                end
                SEG_E: begin
                    if (digit_col != 2'd0) begin
                        digit_col <= digit_col - 1'b1;
                        head_seg <= SEG_C;
                    end
                end
                default: head_seg <= head_seg;
            endcase
        end else if (right_pulse) begin
            case (head_seg)
                SEG_A: head_seg <= SEG_B;
                SEG_D: head_seg <= SEG_C;
                SEG_F: head_seg <= SEG_A;
                SEG_E: head_seg <= SEG_D;
                SEG_B: begin
                    if (digit_col != 2'd3) begin
                        digit_col <= digit_col + 1'b1;
                        head_seg <= SEG_F;
                    end
                end
                SEG_C: begin
                    if (digit_col != 2'd3) begin
                        digit_col <= digit_col + 1'b1;
                        head_seg <= SEG_E;
                    end
                end
                default: head_seg <= head_seg;
            endcase
        end
    end

    always @(*) begin
        case (digit_col)
            2'd0: an = 4'b0111; // AN3, leftmost
            2'd1: an = 4'b1011; // AN2
            2'd2: an = 4'b1101; // AN1
            default: an = 4'b1110; // AN0, rightmost
        endcase

        seg = 7'b1111111;
        case (head_seg)
            SEG_A: seg[0] = 1'b0;
            SEG_B: seg[1] = 1'b0;
            SEG_C: seg[2] = 1'b0;
            SEG_D: seg[3] = 1'b0;
            SEG_E: seg[4] = 1'b0;
            SEG_F: seg[5] = 1'b0;
            default: seg = 7'b1111111;
        endcase
    end

endmodule

module seg_snake_debounce_pulse #(
    parameter integer STABLE_COUNT = 2000000
)(
    input  wire clk,
    input  wire rst,
    input  wire noisy,
    output reg  pulse
);

    reg sync_0;
    reg sync_1;
    reg stable_level;
    reg [20:0] cnt;

    always @(posedge clk) begin
        if (rst) begin
            sync_0       <= 1'b0;
            sync_1       <= 1'b0;
            stable_level <= 1'b0;
            pulse        <= 1'b0;
            cnt          <= 21'd0;
        end else begin
            sync_0 <= noisy;
            sync_1 <= sync_0;
            pulse  <= 1'b0;

            if (sync_1 == stable_level) begin
                cnt <= 21'd0;
            end else if (cnt == STABLE_COUNT - 1) begin
                pulse        <= sync_1 & ~stable_level;
                stable_level <= sync_1;
                cnt          <= 21'd0;
            end else begin
                cnt <= cnt + 1'b1;
            end
        end
    end

endmodule
