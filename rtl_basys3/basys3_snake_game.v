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

    // ================================================================
    //  Grid & game parameters
    // ================================================================
    localparam CELL_BITS = 4;
    localparam GRID_W    = 40;
    localparam GRID_H    = 30;
    localparam MAX_LEN   = 64;

    localparam DIR_UP    = 2'd0;
    localparam DIR_DOWN  = 2'd1;
    localparam DIR_LEFT  = 2'd2;
    localparam DIR_RIGHT = 2'd3;

    localparam EASY_DIV   = 25'd16666666;
    localparam NORMAL_DIV = 25'd10000000;
    localparam HARD_DIV   = 25'd6666666;
    localparam INNER_CELLS = (GRID_W - 2) * (GRID_H - 2);

    // ================================================================
    //  Color palette (12-bit: {R[3:0], G[3:0], B[3:0]})
    // ================================================================
    localparam BG_COLOR      = 12'h014; // cyber dark blue background
    localparam BORDER_NORM   = 12'hBA0; // border lavender
    localparam BORDER_OVER_A = 12'hF06; // game-over pulse A
    localparam BORDER_OVER_B = 12'hE05; // game-over pulse B
    localparam FOOD_COLOR    = 12'hFA0; // food coral orange
    localparam HEAD_COLOR    = 12'hF08; // snake head deep pink
    localparam EYE_WHITE     = 12'hFFF; // eye sclera
    localparam EYE_PUPIL     = 12'h111; // eye pupil
    localparam BTN_GRAY      = 12'h777; // start button
    localparam TEXT_WHITE     = 12'hFFF; // PLAY text
    localparam HEART_COLOR   = 12'hF66; // heart pink
    localparam CORNER_RADIUS = 4'd2;    // corner rounding in pixels

    // ================================================================
    //  Game state registers
    // ================================================================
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

    // ================================================================
    //  Animation counter
    // ================================================================
    reg [22:0] anim_cnt;

    // ================================================================
    //  PLAY text character row pattern (assigned in always @(*))
    // ================================================================
    reg [11:0] char_row_pattern;
    reg [2:0]  col_bits;

    // ================================================================
    //  Derived wires
    // ================================================================
    wire [5:0] cell_x = pixel_x[9:CELL_BITS];
    wire [4:0] cell_y = pixel_y[8:CELL_BITS];
    wire [3:0] px_in_cell = pixel_x[3:0];
    wire [3:0] py_in_cell = pixel_y[3:0];
    wire [1:0] px_lsb = px_in_cell[1:0];
    wire [1:0] py_lsb = py_in_cell[1:0];

    wire [5:0] search_food_x = 6'd1 + (food_search_pos % (GRID_W - 2));
    wire [4:0] search_food_y = 5'd1 + (food_search_pos / (GRID_W - 2));
    wire [24:0] move_limit =
        (difficulty == 2'd3) ? HARD_DIV :
        (difficulty == 2'd2) ? NORMAL_DIV : EASY_DIV;

    // ================================================================
    //  Local variables
    // ================================================================
    integer move_idx;
    integer draw_idx;
    integer food_idx;
    reg is_snake;
    reg food_busy;
    reg [6:0] match_idx;   // which body segment the current pixel belongs to

    // ================================================================
    //  init_game task
    // ================================================================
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

    // ================================================================
    //  Sequential logic: game engine + animation counter
    // ================================================================
    always @(posedge pixel_clk) begin
        if (rst) begin
            lfsr     <= 16'hace1;
            anim_cnt <= 23'd0;
            init_game();
            playing <= 1'b0;
        end else begin
            anim_cnt <= anim_cnt + 1'b1;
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
                // Direction input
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

                // Movement tick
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

    // ================================================================
    //  Combinational rendering
    // ================================================================
    always @(*) begin
        // Default
        char_row_pattern = 12'd0;

        // ---- Scan snake body (record matching segment index) ----
        is_snake = 1'b0;
        match_idx = 7'd0;
        for (draw_idx = 0; draw_idx < MAX_LEN; draw_idx = draw_idx + 1) begin
            if ((draw_idx < snake_len) && (cell_x == snake_x[draw_idx]) && (cell_y == snake_y[draw_idx])) begin
                is_snake = 1'b1;
                match_idx = draw_idx[6:0];
            end
        end

        // ================================================================
        //  Rendering priority chain
        // ================================================================
        if (!visible) begin
            {vga_r, vga_g, vga_b} = 12'h000;

        // ---- Border ----
        end else if ((cell_x == 6'd0) || (cell_x == GRID_W - 1) ||
                     (cell_y == 5'd0) || (cell_y == GRID_H - 1)) begin
            if (game_over)
                {vga_r, vga_g, vga_b} = anim_cnt[21] ? BORDER_OVER_A : BORDER_OVER_B;
            else
                {vga_r, vga_g, vga_b} = BORDER_NORM;

        // ---- Snake body (rounded corners + rainbow + eyes) ----
        end else if (is_snake &&
                     // Rounded corner skip (Manhattan distance test)
                     !((px_in_cell < CORNER_RADIUS) && (py_in_cell < CORNER_RADIUS) &&
                       (px_lsb + py_lsb > CORNER_RADIUS)) &&
                     !((px_in_cell > 4'd13) && (py_in_cell < CORNER_RADIUS) &&
                       (4'd15 - px_in_cell + py_lsb > CORNER_RADIUS)) &&
                     !((px_in_cell < CORNER_RADIUS) && (py_in_cell > 4'd13) &&
                       (px_lsb + 4'd15 - py_in_cell > CORNER_RADIUS)) &&
                     !((px_in_cell > 4'd13) && (py_in_cell > 4'd13) &&
                       (4'd15 - px_in_cell + 4'd15 - py_in_cell > CORNER_RADIUS))) begin

            // -- Snake head: draw eyes based on direction --
            if (cell_x == snake_x[0] && cell_y == snake_y[0]) begin
                if (direction == DIR_RIGHT) begin
                    if (((px_in_cell >= 4'd8) && (px_in_cell < 4'd11) &&
                         (py_in_cell >= 4'd3) && (py_in_cell < 4'd5)) ||
                        ((px_in_cell >= 4'd8) && (px_in_cell < 4'd11) &&
                         (py_in_cell >= 4'd11) && (py_in_cell < 4'd13))) begin
                        {vga_r, vga_g, vga_b} = (px_in_cell == 4'd10) ? EYE_PUPIL : EYE_WHITE;
                    end else begin
                        {vga_r, vga_g, vga_b} = HEAD_COLOR;
                    end
                end else if (direction == DIR_LEFT) begin
                    if (((px_in_cell >= 4'd5) && (px_in_cell < 4'd8) &&
                         (py_in_cell >= 4'd3) && (py_in_cell < 4'd5)) ||
                        ((px_in_cell >= 4'd5) && (px_in_cell < 4'd8) &&
                         (py_in_cell >= 4'd11) && (py_in_cell < 4'd13))) begin
                        {vga_r, vga_g, vga_b} = (px_in_cell == 4'd5) ? EYE_PUPIL : EYE_WHITE;
                    end else begin
                        {vga_r, vga_g, vga_b} = HEAD_COLOR;
                    end
                end else if (direction == DIR_UP) begin
                    if (((px_in_cell >= 4'd3) && (px_in_cell < 4'd5) &&
                         (py_in_cell >= 4'd5) && (py_in_cell < 4'd8)) ||
                        ((px_in_cell >= 4'd11) && (px_in_cell < 4'd13) &&
                         (py_in_cell >= 4'd5) && (py_in_cell < 4'd8))) begin
                        {vga_r, vga_g, vga_b} = (py_in_cell == 4'd5) ? EYE_PUPIL : EYE_WHITE;
                    end else begin
                        {vga_r, vga_g, vga_b} = HEAD_COLOR;
                    end
                end else begin // DIR_DOWN
                    if (((px_in_cell >= 4'd3) && (px_in_cell < 4'd5) &&
                         (py_in_cell >= 4'd8) && (py_in_cell < 4'd11)) ||
                        ((px_in_cell >= 4'd11) && (px_in_cell < 4'd13) &&
                         (py_in_cell >= 4'd8) && (py_in_cell < 4'd11))) begin
                        {vga_r, vga_g, vga_b} = (py_in_cell == 4'd10) ? EYE_PUPIL : EYE_WHITE;
                    end else begin
                        {vga_r, vga_g, vga_b} = HEAD_COLOR;
                    end
                end

            end else begin
                // -- Body: rainbow gradient by segment index --
                //   match_idx 0 = head (already handled above), 1 = neck, ...
                //   Scale: every 4 segments = one color band, 6 bands cycle
                case (match_idx[6:1])  // divide by 2
                    5'd0:    {vga_r, vga_g, vga_b} = 12'hF88; // deep pink
                    5'd1:    {vga_r, vga_g, vga_b} = 12'hFA6; // coral
                    5'd2:    {vga_r, vga_g, vga_b} = 12'hFD6; // gold
                    5'd3:    {vga_r, vga_g, vga_b} = 12'h8DA; // mint
                    5'd4:    {vga_r, vga_g, vga_b} = 12'h8BE; // sky blue
                    default: {vga_r, vga_g, vga_b} = 12'hB9D; // lavender
                endcase
            end

        // ---- Food (rounded corners + pulse animation) ----
        end else if ((cell_x == food_x) && (cell_y == food_y) &&
                     !((px_in_cell < CORNER_RADIUS) && (py_in_cell < CORNER_RADIUS) &&
                       (px_lsb + py_lsb > CORNER_RADIUS)) &&
                     !((px_in_cell > 4'd13) && (py_in_cell < CORNER_RADIUS) &&
                       (4'd15 - px_in_cell + py_lsb > CORNER_RADIUS)) &&
                     !((px_in_cell < CORNER_RADIUS) && (py_in_cell > 4'd13) &&
                       (px_lsb + 4'd15 - py_in_cell > CORNER_RADIUS)) &&
                     !((px_in_cell > 4'd13) && (py_in_cell > 4'd13) &&
                       (4'd15 - px_in_cell + 4'd15 - py_in_cell > CORNER_RADIUS))) begin
            {vga_r, vga_g, vga_b} = FOOD_COLOR;

        // ---- Start screen ----
        end else if (!playing && !game_over) begin
            // Heart shape at grid center (cells 18-21, row 8)
            if ((cell_y == 5'd8) && (cell_x >= 6'd18) && (cell_x <= 6'd21) &&
                (px_in_cell >= 4'd4) && (px_in_cell < 4'd12) &&
                (py_in_cell >= 4'd2) && (py_in_cell < 4'd14) &&
                // Rounded corners for heart
                !((px_in_cell == 4'd4) && (py_in_cell == 4'd2) && (px_lsb + py_lsb < CORNER_RADIUS)) &&
                !((px_in_cell == 4'd11) && (py_in_cell == 4'd2) && (4'd15 - px_in_cell + py_lsb < CORNER_RADIUS)) &&
                !((px_in_cell == 4'd4) && (py_in_cell == 4'd13) && (px_lsb + 4'd15 - py_in_cell < CORNER_RADIUS)) &&
                !((px_in_cell == 4'd11) && (py_in_cell == 4'd13) && (4'd15 - px_in_cell + 4'd15 - py_in_cell < CORNER_RADIUS))) begin
                // Heart: two rounded rectangles side by side
                if (cell_x == 6'd19 || cell_x == 6'd20) begin
                    if ((py_in_cell >= 4'd4) && (py_in_cell < 4'd10))
                        {vga_r, vga_g, vga_b} = HEART_COLOR;
                    else if ((py_in_cell >= 4'd3) && (py_in_cell < 4'd11) &&
                             (px_in_cell >= 4'd5) && (px_in_cell < 4'd11))
                        {vga_r, vga_g, vga_b} = HEART_COLOR;
                    else
                        {vga_r, vga_g, vga_b} = BG_COLOR;
                end else begin
                    // Side cells (18, 21): narrow heart wings
                    if ((py_in_cell >= 4'd4) && (py_in_cell < 4'd10) &&
                        (px_in_cell >= 4'd6) && (px_in_cell < 4'd10))
                        {vga_r, vga_g, vga_b} = HEART_COLOR;
                    else
                        {vga_r, vga_g, vga_b} = BG_COLOR;
                end

            // "PLAY" pixel text (rows 10-14, centered)
            end else if ((cell_y >= 5'd10) && (cell_y <= 5'd14) &&
                         (cell_x >= 6'd14) && (cell_x <= 6'd25) &&
                         (cell_x != 6'd17) && (cell_x != 6'd21)) begin
                // Select 12-bit row pattern by letter
                //   P=cells 14-16, L=cells 18-20, A=cells 22-24, Y=cell 25
                if ((cell_x >= 6'd14) && (cell_x <= 6'd16)) begin
                    case (cell_y - 5'd10)
                        5'd0: char_row_pattern = 12'b100_101_100_101;
                        5'd1: char_row_pattern = 12'b100_110_100_101;
                        5'd2: char_row_pattern = 12'b100_101_100_111;
                        5'd3: char_row_pattern = 12'b100_101_000_000;
                        default: char_row_pattern = 12'b100_101_000_000;
                    endcase
                end else if ((cell_x >= 6'd18) && (cell_x <= 6'd20)) begin
                    case (cell_y - 5'd10)
                        5'd0: char_row_pattern = 12'b100_100_100_111;
                        5'd1: char_row_pattern = 12'b100_100_100_111;
                        5'd2: char_row_pattern = 12'b100_100_100_111;
                        5'd3: char_row_pattern = 12'b100_100_100_111;
                        default: char_row_pattern = 12'b100_100_111_111;
                    endcase
                end else if ((cell_x >= 6'd22) && (cell_x <= 6'd24)) begin
                    case (cell_y - 5'd10)
                        5'd0: char_row_pattern = 12'b010_111_110_010;
                        5'd1: char_row_pattern = 12'b101_111_110_101;
                        5'd2: char_row_pattern = 12'b111_111_111_111;
                        5'd3: char_row_pattern = 12'b101_000_000_101;
                        default: char_row_pattern = 12'b101_000_000_101;
                    endcase
                end else begin
                    case (cell_y - 5'd10)
                        5'd0: char_row_pattern = 12'b101_000_000_101;
                        5'd1: char_row_pattern = 12'b101_000_000_101;
                        5'd2: char_row_pattern = 12'b010_111_110_010;
                        5'd3: char_row_pattern = 12'b010_000_000_010;
                        default: char_row_pattern = 12'b010_000_000_010;
                    endcase
                end
                // Extract 3-bit column from pattern via MUX
                begin
                    case (cell_x - 6'd14)
                        6'd0,  6'd4,  6'd8,  6'd11: col_bits = char_row_pattern[11:9];
                        6'd1,  6'd5,  6'd9:          col_bits = char_row_pattern[8:6];
                        default:                     col_bits = char_row_pattern[5:3];
                    endcase
                    {vga_r, vga_g, vga_b} = (|col_bits) ? TEXT_WHITE : BG_COLOR;
                end

            // START button (rounded rectangle at row 16)
            end else if ((cell_x >= 6'd17) && (cell_x <= 6'd22) && (cell_y == 6'd16) &&
                         (px_in_cell >= 4'd2) && (px_in_cell < 4'd14) &&
                         (py_in_cell >= 4'd4) && (py_in_cell < 4'd12) &&
                         // Rounded corners for button
                         !((px_in_cell < 4'd4) && (py_in_cell < 4'd6) &&
                           (px_lsb + py_lsb < CORNER_RADIUS + 4'd2)) &&
                         !((px_in_cell >= 4'd12) && (py_in_cell < 4'd6) &&
                           (4'd15 - px_in_cell + py_lsb < CORNER_RADIUS + 4'd2)) &&
                         !((px_in_cell < 4'd4) && (py_in_cell >= 4'd10) &&
                           (px_lsb + 4'd15 - py_in_cell < CORNER_RADIUS + 4'd2)) &&
                         !((px_in_cell >= 4'd12) && (py_in_cell >= 4'd10) &&
                           (4'd15 - px_in_cell + 4'd15 - py_in_cell < CORNER_RADIUS + 4'd2))) begin
                {vga_r, vga_g, vga_b} = BTN_GRAY;

            end else begin
                // Checkerboard background
                {vga_r, vga_g, vga_b} = BG_COLOR;
            end

        // ---- Default: in-game background ----
        end else begin
            {vga_r, vga_g, vga_b} = BG_COLOR;
        end
    end

endmodule
