`timescale 1ns / 1ps

module basys3_snake_game(
    input  wire       pixel_clk,
    input  wire       rst,
    input  wire       start_pulse,
    input  wire       up_pulse,
    input  wire       down_pulse,
    input  wire       left_pulse,
    input  wire       right_pulse,
    input  wire [1:0] difficulty,
    input  wire       visible,
    input  wire [9:0] pixel_x,
    input  wire [9:0] pixel_y,
    output reg  [3:0] vga_r,
    output reg  [3:0] vga_g,
    output reg  [3:0] vga_b,
    output reg  [7:0] score,
    output reg        playing,
    output reg        game_over
);

    localparam CELL_BITS = 4;
    localparam GRID_W    = 40;
    localparam GRID_H    = 30;
    localparam MAX_LEN   = 64;

    localparam DIR_UP    = 2'd0;
    localparam DIR_DOWN  = 2'd1;
    localparam DIR_LEFT  = 2'd2;
    localparam DIR_RIGHT = 2'd3;

    localparam EASY_DIV   = 25'd16666666; // 6 Hz at 100 MHz
    localparam NORMAL_DIV = 25'd10000000; // 10 Hz at 100 MHz
    localparam HARD_DIV   = 25'd6666666;  // 15 Hz at 100 MHz
    localparam INNER_CELLS = (GRID_W - 2) * (GRID_H - 2);

    reg [5:0] snake_x [0:MAX_LEN-1];
    reg [4:0] snake_y [0:MAX_LEN-1];
    reg [6:0] snake_len;
    reg [5:0] food_x;
    reg [4:0] food_y;
    reg [1:0] direction;
    reg [24:0] move_cnt;
    reg [15:0] lfsr;
    reg        food_search;
    reg [10:0] food_search_pos;

    reg [5:0] next_x;
    reg [4:0] next_y;
    reg [6:0] next_len;
    reg hit_wall;
    reg hit_self;
    reg ate_food;
    reg grow_snake;

    wire [5:0] cell_x = pixel_x[9:CELL_BITS];
    wire [4:0] cell_y = pixel_y[8:CELL_BITS];
    wire [5:0] search_food_x = 6'd1 + (food_search_pos % (GRID_W - 2));
    wire [4:0] search_food_y = 5'd1 + (food_search_pos / (GRID_W - 2));
    wire [24:0] move_limit =
        (difficulty == 2'd3) ? HARD_DIV :
        (difficulty == 2'd2) ? NORMAL_DIV : EASY_DIV;

    integer move_idx;
    integer draw_idx;
    integer food_idx;
    reg is_snake;
    reg food_busy;

    task init_game;
        integer j;
        begin
            snake_len <= 7'd3;
            snake_x[0] <= 6'd20;
            snake_y[0] <= 5'd15;
            snake_x[1] <= 6'd19;
            snake_y[1] <= 5'd15;
            snake_x[2] <= 6'd18;
            snake_y[2] <= 5'd15;
            for (j = 3; j < MAX_LEN; j = j + 1) begin
                snake_x[j] <= 6'd0;
                snake_y[j] <= 5'd0;
            end
            food_x    <= 6'd28;
            food_y    <= 5'd15;
            direction <= DIR_RIGHT;
            move_cnt  <= 25'd0;
            food_search <= 1'b0;
            food_search_pos <= 11'd0;
            score     <= 8'd0;
            playing   <= 1'b1;
            game_over <= 1'b0;
        end
    endtask

    always @(posedge pixel_clk) begin
        if (rst) begin
            lfsr <= 16'hace1;
            init_game();
            playing <= 1'b0;
        end else begin
            lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};

            if (start_pulse) begin
                init_game();
            end else if (food_search) begin
                food_busy = 1'b0;
                for (food_idx = 0; food_idx < MAX_LEN; food_idx = food_idx + 1) begin
                    if ((food_idx < snake_len) &&
                        (search_food_x == snake_x[food_idx]) &&
                        (search_food_y == snake_y[food_idx]))
                        food_busy = 1'b1;
                end

                if (!food_busy) begin
                    food_x <= search_food_x;
                    food_y <= search_food_y;
                    food_search <= 1'b0;
                end else if (food_search_pos == INNER_CELLS - 1) begin
                    food_search_pos <= 11'd0;
                end else begin
                    food_search_pos <= food_search_pos + 1'b1;
                end
            end else begin
                if (playing) begin
                    if (up_pulse && direction != DIR_DOWN)
                        direction <= DIR_UP;
                    else if (down_pulse && direction != DIR_UP)
                        direction <= DIR_DOWN;
                    else if (left_pulse && direction != DIR_RIGHT)
                        direction <= DIR_LEFT;
                    else if (right_pulse && direction != DIR_LEFT)
                        direction <= DIR_RIGHT;
                end

                if (playing) begin
                    if (move_cnt >= move_limit - 1) begin
                        move_cnt <= 25'd0;
                        next_x = snake_x[0];
                        next_y = snake_y[0];

                        case (direction)
                            DIR_UP:    next_y = snake_y[0] - 1'b1;
                            DIR_DOWN:  next_y = snake_y[0] + 1'b1;
                            DIR_LEFT:  next_x = snake_x[0] - 1'b1;
                            default:   next_x = snake_x[0] + 1'b1;
                        endcase

                        ate_food = (next_x == food_x) && (next_y == food_y);
                        grow_snake = ate_food && (snake_len < MAX_LEN);
                        hit_wall = (next_x == 6'd0) || (next_x == GRID_W - 1) ||
                                   (next_y == 5'd0) || (next_y == GRID_H - 1);
                        hit_self = 1'b0;
                        for (move_idx = 1; move_idx < MAX_LEN; move_idx = move_idx + 1) begin
                            if ((move_idx < snake_len) &&
                                (grow_snake || (move_idx != snake_len - 1)) &&
                                (next_x == snake_x[move_idx]) &&
                                (next_y == snake_y[move_idx]))
                                hit_self = 1'b1;
                        end

                        if (hit_wall || hit_self) begin
                            playing   <= 1'b0;
                            game_over <= 1'b1;
                        end else begin
                            if (grow_snake)
                                next_len = snake_len + 1'b1;
                            else
                                next_len = snake_len;

                            for (move_idx = MAX_LEN - 1; move_idx > 0; move_idx = move_idx - 1) begin
                                if (move_idx < next_len) begin
                                    snake_x[move_idx] <= snake_x[move_idx-1];
                                    snake_y[move_idx] <= snake_y[move_idx-1];
                                end
                            end

                            snake_x[0] <= next_x;
                            snake_y[0] <= next_y;
                            snake_len  <= next_len;

                            if (ate_food) begin
                                food_search <= 1'b1;
                                food_search_pos <= lfsr % INNER_CELLS;
                                score <= score + 1'b1;
                            end
                        end
                    end else begin
                        move_cnt <= move_cnt + 1'b1;
                    end
                end
            end
        end
    end

    always @(*) begin
        is_snake = 1'b0;
        for (draw_idx = 0; draw_idx < MAX_LEN; draw_idx = draw_idx + 1) begin
            if ((draw_idx < snake_len) && (cell_x == snake_x[draw_idx]) && (cell_y == snake_y[draw_idx]))
                is_snake = 1'b1;
        end

        if (!visible) begin
            {vga_r, vga_g, vga_b} = 12'h000;
        end else if ((cell_x == 6'd0) || (cell_x == GRID_W - 1) ||
                     (cell_y == 5'd0) || (cell_y == GRID_H - 1)) begin
            {vga_r, vga_g, vga_b} = game_over ? 12'hf22 : 12'h42f;
        end else if (is_snake) begin
            {vga_r, vga_g, vga_b} = 12'h2d5;
        end else if ((cell_x == food_x) && (cell_y == food_y)) begin
            {vga_r, vga_g, vga_b} = 12'he21;
        end else if (!playing && !game_over &&
                     (cell_x > 6'd15) && (cell_x < 6'd24) &&
                     (cell_y > 5'd12) && (cell_y < 5'd17)) begin
            {vga_r, vga_g, vga_b} = 12'h888;
        end else begin
            {vga_r, vga_g, vga_b} = 12'h111;
        end
    end

endmodule
