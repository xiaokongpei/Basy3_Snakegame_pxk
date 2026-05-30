`timescale 1ns / 1ps

module basys3_sevenseg(
    input  wire       clk,
    input  wire       rst,
    input  wire [7:0] value,
    output reg  [3:0] an,
    output reg  [6:0] seg,
    output wire       dp
);

    reg [15:0] refresh_cnt;
    reg [3:0] digit;
    reg [7:0] tens_source;

    wire [3:0] ones     = value % 10;
    wire [3:0] tens     = (value / 10) % 10;
    wire [3:0] hundreds = (value / 100) % 10;

    assign dp = 1'b1;

    always @(posedge clk) begin
        if (rst)
            refresh_cnt <= 16'd0;
        else
            refresh_cnt <= refresh_cnt + 1'b1;
    end

    always @(*) begin
        an = 4'b1111;
        digit = 4'd0;
        tens_source = value;

        case (refresh_cnt[15:14])
            2'd0: begin
                an = 4'b1110;
                digit = ones;
            end
            2'd1: begin
                an = 4'b1101;
                digit = tens;
            end
            2'd2: begin
                an = 4'b1011;
                digit = hundreds;
            end
            default: begin
                an = 4'b0111;
                digit = 4'd0;
            end
        endcase

        case (digit)
            4'd0: seg = 7'b1000000;
            4'd1: seg = 7'b1111001;
            4'd2: seg = 7'b0100100;
            4'd3: seg = 7'b0110000;
            4'd4: seg = 7'b0011001;
            4'd5: seg = 7'b0010010;
            4'd6: seg = 7'b0000010;
            4'd7: seg = 7'b1111000;
            4'd8: seg = 7'b0000000;
            4'd9: seg = 7'b0010000;
            default: seg = 7'b1111111;
        endcase

        if ((refresh_cnt[15:14] == 2'd1) && (tens_source < 8'd10))
            seg = 7'b1111111;
        else if ((refresh_cnt[15:14] == 2'd2) && (tens_source < 8'd100))
            seg = 7'b1111111;
        else if (refresh_cnt[15:14] == 2'd3)
            seg = 7'b1111111;
    end

endmodule
