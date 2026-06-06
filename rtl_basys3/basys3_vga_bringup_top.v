`timescale 1ns / 1ps

module basys3_vga_bringup_top(
    input  wire       clk100,
    output reg  [3:0] vgaRed,
    output reg  [3:0] vgaGreen,
    output reg  [3:0] vgaBlue,
    output wire       Hsync,
    output wire       Vsync
);

    reg [1:0] pixel_div = 2'd0;

    always @(posedge clk100) begin
        pixel_div <= pixel_div + 1'b1;
    end

    wire pixel_tick = (pixel_div == 2'd0);
    wire visible;
    wire [9:0] pixel_x;
    wire [9:0] pixel_y;

    basys3_vga_timing u_vga_timing (
        .clk(clk100),
        .pixel_tick(pixel_tick),
        .rst(1'b0),
        .hsync(Hsync),
        .vsync(Vsync),
        .visible(visible),
        .x(pixel_x),
        .y(pixel_y)
    );

    wire border =
        (pixel_x < 10'd8) || (pixel_x >= 10'd632) ||
        (pixel_y < 10'd8) || (pixel_y >= 10'd472);

    wire checker = pixel_x[5] ^ pixel_y[5];

    always @(*) begin
        if (!visible) begin
            {vgaRed, vgaGreen, vgaBlue} = 12'h000;
        end else if (border) begin
            {vgaRed, vgaGreen, vgaBlue} = 12'h04f;
        end else if (pixel_y >= 10'd360) begin
            {vgaRed, vgaGreen, vgaBlue} = checker ? 12'h888 : 12'h222;
        end else if (pixel_x < 10'd160) begin
            {vgaRed, vgaGreen, vgaBlue} = 12'hf00;
        end else if (pixel_x < 10'd320) begin
            {vgaRed, vgaGreen, vgaBlue} = 12'h0f0;
        end else if (pixel_x < 10'd480) begin
            {vgaRed, vgaGreen, vgaBlue} = 12'h00f;
        end else begin
            {vgaRed, vgaGreen, vgaBlue} = 12'hfff;
        end
    end

endmodule
