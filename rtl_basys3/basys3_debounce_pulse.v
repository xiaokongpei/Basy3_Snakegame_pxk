`timescale 1ns / 1ps

module basys3_debounce_pulse #(
    parameter integer STABLE_COUNT = 2000000
)(
    input  wire clk,
    input  wire rst,
    input  wire noisy,
    output reg  level,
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
            level        <= 1'b0;
            pulse        <= 1'b0;
            cnt          <= 21'd0;
        end else begin
            sync_0 <= noisy;
            sync_1 <= sync_0;
            pulse  <= 1'b0;

            if (sync_1 == stable_level) begin
                cnt <= 21'd0;
            end else if (cnt == STABLE_COUNT - 1) begin
                stable_level <= sync_1;
                level        <= sync_1;
                pulse        <= sync_1 & ~stable_level;
                cnt          <= 21'd0;
            end else begin
                cnt <= cnt + 1'b1;
            end
        end
    end

endmodule
