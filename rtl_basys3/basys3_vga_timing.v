`timescale 1ns / 1ps

module basys3_vga_timing(
    input  wire       clk,
    input  wire       pixel_tick,
    input  wire       rst,
    output wire       hsync,
    output wire       vsync,
    output wire       visible,
    output wire [9:0] x,
    output wire [9:0] y
);

    localparam H_ACTIVE = 10'd640;
    localparam H_FRONT  = 10'd16;
    localparam H_SYNC   = 10'd96;
    localparam H_BACK   = 10'd48;
    localparam H_TOTAL  = 10'd800;

    localparam V_ACTIVE = 10'd480;
    localparam V_FRONT  = 10'd10;
    localparam V_SYNC   = 10'd2;
    localparam V_BACK   = 10'd33;
    localparam V_TOTAL  = 10'd525;

    reg [9:0] h_cnt;
    reg [9:0] v_cnt;

    assign visible = (h_cnt < H_ACTIVE) && (v_cnt < V_ACTIVE);
    assign x       = visible ? h_cnt : 10'd0;
    assign y       = visible ? v_cnt : 10'd0;

    assign hsync = ~((h_cnt >= H_ACTIVE + H_FRONT) &&
                     (h_cnt <  H_ACTIVE + H_FRONT + H_SYNC));
    assign vsync = ~((v_cnt >= V_ACTIVE + V_FRONT) &&
                     (v_cnt <  V_ACTIVE + V_FRONT + V_SYNC));

    always @(posedge clk) begin
        if (rst) begin
            h_cnt <= 10'd0;
            v_cnt <= 10'd0;
        end else if (pixel_tick) begin
            if (h_cnt == H_TOTAL - 1) begin
                h_cnt <= 10'd0;
                if (v_cnt == V_TOTAL - 1)
                    v_cnt <= 10'd0;
                else
                    v_cnt <= v_cnt + 1'b1;
            end else begin
                h_cnt <= h_cnt + 1'b1;
            end
        end
    end

endmodule
