`timescale 1ns / 1ps

// ================================================================
//  模块名称：basys3_seg_snake_top
//  功    能：Basys3 七段数码管贪吃蛇调试版顶层模块
//  说    明：仅使用七段数码管和五个方向按键，不依赖 VGA。
//            蛇头在 4 位数码管的 6 个外圈段 (A~F) 之间移动，
//            通过按键控制方向，验证按键消抖与数码管显示逻辑。
//  硬件平台：Basys3 FPGA 开发板 (xc7a35tcpg236-1)
//  时钟频率：100 MHz 板载时钟
// ================================================================

module basys3_seg_snake_top(
    input  wire        clk100,     // 100 MHz 系统时钟
    input  wire        btnU,       // 上方向按键（未消抖）
    input  wire        btnD,       // 下方向按键（未消抖）
    input  wire        btnL,       // 左方向按键（未消抖）
    input  wire        btnR,       // 右方向按键（未消抖）
    input  wire        btnC,       // 中心按键（复位）
    output reg  [6:0]  seg,        // 七段数码管段选 (a~g)，低电平有效
    output wire        dp,         // 小数点，始终熄灭
    output reg  [3:0]  an          // 数码管位选，低电平有效
);

    // ============================================================
    //  七段数码管段定义
    //  七段数码管布局：
    //       A
    //     F   B
    //       G
    //     E   C
    //       D
    //  SEG_A~SEG_F 对应外圈 6 个段，中间段 G 不使用
    // ============================================================
    localparam SEG_A = 3'd0;       // 顶部横段
    localparam SEG_B = 3'd1;       // 右上竖段
    localparam SEG_C = 3'd2;       // 右下竖段
    localparam SEG_D = 3'd3;       // 底部横段
    localparam SEG_E = 3'd4;       // 左下竖段
    localparam SEG_F = 3'd5;       // 左上竖段

    // ============================================================
    //  按键消抖后脉冲信号
    //  每个按键经消抖模块处理后输出一个单周期脉冲
    // ============================================================
    wire up_pulse;                  // 上键消抖脉冲
    wire down_pulse;                // 下键消抖脉冲
    wire left_pulse;                // 左键消抖脉冲
    wire right_pulse;               // 右键消抖脉冲
    wire center_pulse;              // 中心键消抖脉冲

    // ============================================================
    //  内部状态寄存器
    // ============================================================
    reg [15:0] por_cnt = 16'd0;    // 上电复位计数器
    reg [1:0]  digit_col;           // 当前蛇头所在数码管列 (0~3)
    reg [2:0]  head_seg;            // 当前蛇头所在段 (SEG_A~SEG_F)
    reg [2:0]  trans_target_seg;    // 竖线段过渡结束后落到的横线段 (A 或 D)
    reg [1:0]  trans_state;         // 过渡态状态机
                                   //   00 = 空闲
                                   //   01 = 横线段过渡（等待左右键选竖线段）
                                   //   10 = 竖线段过渡（等待左右键选 A/D 横线段）

    // ============================================================
    //  上电复位逻辑
    //  上电后 por_cnt 从 0 累加到全 1（约 65536 个周期 ≈ 0.65ms），
    //  期间 rst 保持高电平，完成上电复位
    // ============================================================
    wire rst = ~&por_cnt;           // 当 por_cnt 未全为 1 时 rst=1

    // ============================================================
    //  小数点：始终熄灭（高电平 = 灭）
    // ============================================================
    assign dp = 1'b1;

    // ============================================================
    //  上电复位计数器递增
    // ============================================================
    always @(posedge clk100) begin
        if (rst)
            por_cnt <= por_cnt + 1'b1;
    end

    // ============================================================
    //  按键消抖模块实例化
    //  使用计数器延时消抖，稳定计数 2000000 次（约 20ms @100MHz）
    //  输出 pulse：按键稳定按下后的单周期脉冲
    // ============================================================
    seg_snake_debounce_pulse u_db_up (
        .clk    (clk100),
        .rst    (rst),
        .noisy  (btnU),
        .pulse  (up_pulse)
    );

    seg_snake_debounce_pulse u_db_down (
        .clk    (clk100),
        .rst    (rst),
        .noisy  (btnD),
        .pulse  (down_pulse)
    );

    seg_snake_debounce_pulse u_db_left (
        .clk    (clk100),
        .rst    (rst),
        .noisy  (btnL),
        .pulse  (left_pulse)
    );

    seg_snake_debounce_pulse u_db_right (
        .clk    (clk100),
        .rst    (rst),
        .noisy  (btnR),
        .pulse  (right_pulse)
    );

    seg_snake_debounce_pulse u_db_center (
        .clk    (clk100),
        .rst    (rst),
        .noisy  (btnC),
        .pulse  (center_pulse)
    );

    // ============================================================
    //  方向控制状态机
    // ============================================================
    //
    //  导航模型：
    //    四位数码管从左到右编号 0~3，每个数码管有 6 个外圈段。
    //    蛇头位置由 (digit_col, head_seg) 二维坐标表示。
    //
    //  横线段 (A/D) 导航规则：
    //    A + ↓ → 过渡态，等 ← → 选 F（左上）或 B（右上）
    //    D + ↑ → 过渡态，等 ← → 选 E（左下）或 C（右下）
    //    A + ↑ / D + ↓ → 无效
    //    左右键 → 跨数码管平移（保持当前段）
    //
    //  竖线段 (B/C/E/F) 导航规则：
    //    同侧上下切换：F ↔ E（左侧），B ↔ C（右侧）
    //    异侧方向键 → 过渡态，等 ← → 选目标数码管 A 段
    //    F + ↓ → E，E + ↑ → F（左侧同侧切换）
    //    B + ↓ → C，C + ↑ → B（右侧同侧切换）
    //    F/B + ↑ → 过渡态（上侧异侧）
    //    E/C + ↓ → 过渡态（下侧异侧）
    //
    //  过渡态 (trans_state)：
    //    01 = 横线段过渡：← → 选竖线段
    //         A 过渡 + ← → F，A 过渡 + → → B
    //         D 过渡 + ← → E，D 过渡 + → → C
    //    10 = 竖线段过渡：← → 选相邻数码管横线段
    //         F/B + ↑ 进入过渡时，目标段为 A
    //         E/C + ↓ 进入过渡时，目标段为 D
    //         来自左侧竖段时：→ 回到本位横线段，← 跨到左位横线段
    //         来自右侧竖段时：← 回到本位横线段，→ 跨到右位横线段
    //
    // ============================================================

    always @(posedge clk100) begin
        if (rst || center_pulse) begin
            // ---- 复位：回到最左数码管 A 段，清除过渡态 ----
            digit_col    <= 2'd0;
            head_seg     <= SEG_A;
            trans_target_seg <= SEG_A;
            trans_state  <= 2'b00;

        end else if (trans_state == 2'b01) begin
            // ==================================================
            //  横线段过渡态：等待左右键选择目标竖线段
            //  按 ← → 完成切换，否则保持过渡态
            // ==================================================
            trans_state <= 2'b00;               // 先清过渡态
            if (left_pulse) begin
                case (head_seg)
                    SEG_A: head_seg <= SEG_F;   // A → 左上竖段 F
                    SEG_D: head_seg <= SEG_E;   // D → 左下竖段 E
                endcase
            end else if (right_pulse) begin
                case (head_seg)
                    SEG_A: head_seg <= SEG_B;   // A → 右上竖段 B
                    SEG_D: head_seg <= SEG_C;   // D → 右下竖段 C
                endcase
            end else begin
                trans_state <= 2'b01;           // 未按左右键，保持过渡态
            end

        end else if (trans_state == 2'b10) begin
            // ==================================================
            //  竖线段过渡态：等待左右键选择目标数码管横线段
            //  向数码管内部按键时回到本位横线段，向外部按键时跨位
            // ==================================================
            trans_state <= 2'b00;               // 先清过渡态
            if (left_pulse) begin
                if (((head_seg == SEG_F) || (head_seg == SEG_E)) &&
                    (digit_col != 2'd0))
                    digit_col <= digit_col - 1'b1;
                head_seg <= trans_target_seg;    // 跳到目标数码管横线段
            end else if (right_pulse) begin
                if (((head_seg == SEG_B) || (head_seg == SEG_C)) &&
                    (digit_col != 2'd3))
                    digit_col <= digit_col + 1'b1;
                head_seg <= trans_target_seg;    // 跳到目标数码管横线段
            end else begin
                trans_state <= 2'b10;           // 未按左右键，保持过渡态
            end

        end else if (up_pulse) begin
            // ==================================================
            //  上键处理（空闲态）
            // ==================================================
            case (head_seg)
                SEG_A: head_seg <= head_seg;    // A 段 ↑ 无效
                SEG_D: trans_state <= 2'b01;    // D 段 ↑ → 横线段过渡态
                SEG_F: begin                    // F 段 ↑ → 竖线段过渡态，目标 A
                    trans_target_seg <= SEG_A;
                    trans_state <= 2'b10;
                end
                SEG_E: head_seg <= SEG_F;       // E 段 ↑ → F（同侧上移）
                SEG_B: begin                    // B 段 ↑ → 竖线段过渡态，目标 A
                    trans_target_seg <= SEG_A;
                    trans_state <= 2'b10;
                end
                SEG_C: head_seg <= SEG_B;       // C 段 ↑ → B（同侧上移）
            endcase

        end else if (down_pulse) begin
            // ==================================================
            //  下键处理（空闲态）
            // ==================================================
            case (head_seg)
                SEG_A: trans_state <= 2'b01;    // A 段 ↓ → 横线段过渡态
                SEG_D: head_seg <= head_seg;    // D 段 ↓ 无效
                SEG_F: head_seg <= SEG_E;       // F 段 ↓ → E（同侧下移）
                SEG_E: begin                    // E 段 ↓ → 竖线段过渡态，目标 D
                    trans_target_seg <= SEG_D;
                    trans_state <= 2'b10;
                end
                SEG_B: head_seg <= SEG_C;       // B 段 ↓ → C（同侧下移）
                SEG_C: begin                    // C 段 ↓ → 竖线段过渡态，目标 D
                    trans_target_seg <= SEG_D;
                    trans_state <= 2'b10;
                end
            endcase

        end else if (left_pulse) begin
            // ==================================================
            //  左键处理（空闲态，非过渡态）
            //  仅 A/D 横线段响应，跨数码管左移
            // ==================================================
            case (head_seg)
                SEG_A: begin
                    if (digit_col != 2'd0)      // 左边界检查
                        digit_col <= digit_col - 1'b1;
                end
                SEG_D: begin
                    if (digit_col != 2'd0)      // 左边界检查
                        digit_col <= digit_col - 1'b1;
                end
                default: head_seg <= head_seg;  // 竖线段不响应左键
            endcase

        end else if (right_pulse) begin
            // ==================================================
            //  右键处理（空闲态，非过渡态）
            //  仅 A/D 横线段响应，跨数码管右移
            // ==================================================
            case (head_seg)
                SEG_A: begin
                    if (digit_col != 2'd3)      // 右边界检查
                        digit_col <= digit_col + 1'b1;
                end
                SEG_D: begin
                    if (digit_col != 2'd3)      // 右边界检查
                        digit_col <= digit_col + 1'b1;
                end
                default: head_seg <= head_seg;  // 竖线段不响应右键
            endcase
        end
    end

    // ============================================================
    //  数码管位选与段选输出
    // ============================================================
    //
    //  位选 (an)：
    //    4 位数码管从左到右编号 0~3，低电平选中
    //    digit_col=0 → an=0111（选中最左 AN3）
    //    digit_col=3 → an=1110（选中最右 AN0）
    //
    //  段选 (seg)：
    //    7 段编码：seg[6:0] = {g, f, e, d, c, b, a}
    //    低电平有效，seg[i]=0 点亮对应段
    //    根据 head_seg 仅点亮一个段
    //
    // ============================================================

    always @(*) begin
        // ---- 位选：根据 digit_col 选中对应数码管 ----
        case (digit_col)
            2'd0:    an = 4'b0111;              // 最左数码管 (AN3)
            2'd1:    an = 4'b1011;              // 左二数码管 (AN2)
            2'd2:    an = 4'b1101;              // 右二数码管 (AN1)
            default: an = 4'b1110;              // 最右数码管 (AN0)
        endcase

        // ---- 段选：默认全灭，根据 head_seg 点亮一个段 ----
        seg = 7'b1111111;                       // 全灭（高电平）
        case (head_seg)
            SEG_A: seg[0] = 1'b0;              // 点亮 A 段（顶部横段）
            SEG_B: seg[1] = 1'b0;              // 点亮 B 段（右上竖段）
            SEG_C: seg[2] = 1'b0;              // 点亮 C 段（右下竖段）
            SEG_D: seg[3] = 1'b0;              // 点亮 D 段（底部横段）
            SEG_E: seg[4] = 1'b0;              // 点亮 E 段（左下竖段）
            SEG_F: seg[5] = 1'b0;              // 点亮 F 段（左上竖段）
            default: seg = 7'b1111111;          // 无效状态：全灭
        endcase
    end

endmodule


// ================================================================
//  模块名称：seg_snake_debounce_pulse
//  功    能：按键消抖 + 脉冲生成
//  原    理：对按键信号进行同步采样，当电平稳定持续
//            STABLE_COUNT 个时钟周期后确认状态变化，
//            并在变化瞬间输出一个单周期高电平脉冲。
//  参数说明：
//    STABLE_COUNT - 稳定计数阈值，默认 2000000（约 20ms @100MHz）
//  端口说明：
//    clk    - 系统时钟
//    rst    - 异步复位（高有效）
//    noisy  - 未消抖的按键输入
//    pulse  - 消抖后的单周期脉冲输出
// ================================================================

module seg_snake_debounce_pulse #(
    parameter integer STABLE_COUNT = 2000000
)(
    input  wire clk,
    input  wire rst,
    input  wire noisy,
    output reg  pulse
);

    // ---- 两级同步器：消除亚稳态 ----
    reg sync_0;                             // 第一级同步
    reg sync_1;                             // 第二级同步

    // ---- 消抖状态 ----
    reg stable_level;                       // 当前确认的稳定电平
    reg [20:0] cnt;                         // 稳定计数器

    always @(posedge clk) begin
        if (rst) begin
            sync_0       <= 1'b0;
            sync_1       <= 1'b0;
            stable_level <= 1'b0;
            pulse        <= 1'b0;
            cnt          <= 21'd0;
        end else begin
            // ---- 两级同步 ----
            sync_0 <= noisy;
            sync_1 <= sync_0;

            // ---- 默认脉冲清零 ----
            pulse <= 1'b0;

            if (sync_1 == stable_level) begin
                // ---- 电平未变化，计数器清零 ----
                cnt <= 21'd0;
            end else if (cnt == STABLE_COUNT - 1) begin
                // ---- 电平稳定持续足够长，确认变化 ----
                pulse        <= sync_1 & ~stable_level;  // 仅上升沿产生脉冲
                stable_level <= sync_1;
                cnt          <= 21'd0;
            end else begin
                // ---- 电平变化中，计数器递增 ----
                cnt <= cnt + 1'b1;
            end
        end
    end

endmodule
