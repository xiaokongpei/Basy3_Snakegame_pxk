`timescale 1ns / 1ps

module basys3_snake_top(
    input  wire        clk100,
    input  wire        btnU,
    input  wire        btnD,
    input  wire        btnL,
    input  wire        btnR,
    input  wire        btnC,
    input  wire [15:0] sw,
    output wire [3:0]  vgaRed,
    output wire [3:0]  vgaGreen,
    output wire [3:0]  vgaBlue,
    output wire        Hsync,
    output wire        Vsync,
    output wire [6:0]  seg,
    output wire        dp,
    output wire [3:0]  an,
    output wire [15:0] led
);

    reg rst_meta;
    reg rst_sync;

    always @(posedge clk100) begin
        rst_meta <= sw[15];
        rst_sync <= rst_meta;
    end

    wire rst = rst_sync;

    reg [1:0] pixel_div;
    always @(posedge clk100) begin
        if (rst)
            pixel_div <= 2'd0;
        else
            pixel_div <= pixel_div + 1'b1;
    end

    wire pixel_tick = (pixel_div == 2'd0);

    wire visible;
    wire [9:0] pixel_x;
    wire [9:0] pixel_y;

    wire up_pulse;
    wire down_pulse;
    wire left_pulse;
    wire right_pulse;
    wire start_pulse;

    wire [7:0] score;
    wire playing;
    wire game_over;

    wire [1:0] difficulty = (sw[1:0] == 2'd0) ? 2'd1 : sw[1:0];

    basys3_debounce_pulse u_db_up (
        .clk(clk100),
        .rst(rst),
        .noisy(btnU),
        .level(),
        .pulse(up_pulse)
    );

    basys3_debounce_pulse u_db_down (
        .clk(clk100),
        .rst(rst),
        .noisy(btnD),
        .level(),
        .pulse(down_pulse)
    );

    basys3_debounce_pulse u_db_left (
        .clk(clk100),
        .rst(rst),
        .noisy(btnL),
        .level(),
        .pulse(left_pulse)
    );

    basys3_debounce_pulse u_db_right (
        .clk(clk100),
        .rst(rst),
        .noisy(btnR),
        .level(),
        .pulse(right_pulse)
    );

    basys3_debounce_pulse u_db_start (
        .clk(clk100),
        .rst(rst),
        .noisy(btnC),
        .level(),
        .pulse(start_pulse)
    );

    basys3_vga_timing u_vga_timing (
        .clk(clk100),
        .pixel_tick(pixel_tick),
        .rst(rst),
        .hsync(Hsync),
        .vsync(Vsync),
        .visible(visible),
        .x(pixel_x),
        .y(pixel_y)
    );

    basys3_snake_game u_snake_game (
        .pixel_clk(clk100),
        .rst(rst),
        .start_pulse(start_pulse),
        .up_pulse(up_pulse),
        .down_pulse(down_pulse),
        .left_pulse(left_pulse),
        .right_pulse(right_pulse),
        .difficulty(difficulty),
        .visible(visible),
        .pixel_x(pixel_x),
        .pixel_y(pixel_y),
        .vga_r(vgaRed),
        .vga_g(vgaGreen),
        .vga_b(vgaBlue),
        .score(score),
        .playing(playing),
        .game_over(game_over)
    );

    basys3_sevenseg u_sevenseg (
        .clk(clk100),
        .rst(rst),
        .value(score),
        .an(an),
        .seg(seg),
        .dp(dp)
    );

    assign led[7:0]   = score;
    assign led[9:8]   = difficulty;
    assign led[14:10] = 5'd0;
    assign led[15]    = game_over | ~playing;

endmodule
