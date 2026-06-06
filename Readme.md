# Basy3 Snake Game

基于 Basys3 FPGA 开发板的贪吃蛇游戏设计项目，使用 Verilog HDL 实现。

## 项目内容

本仓库目前包含三个版本：

- 原始 HDMI/课程工程源码：`rtl/`、`prj/`
- Basys3 VGA 移植版：`rtl_basys3/`、`basys3/`
- 四位七段数码管调试版：`seg_snake_standalone/`

## Basys3 VGA 版本

Basys3 VGA 版本使用板载 100 MHz 时钟和 VGA 接口，640x480 分辨率，在外接 VGA 显示设备上运行完整贪吃蛇游戏。

### 游戏特性

- 40x30 网格，最大蛇长 64 节
- 三档难度：Easy (6 Hz) / Normal (10 Hz) / Hard (15 Hz)，通过 sw[1:0] 切换
- 七段数码管实时显示分数，LED 指示难度和游戏状态
- LFSR 随机食物生成，自动避蛇身

### 像素卡通 UI

- **赛博蓝背景**：深蓝纯色背景，沉浸感强
- **彩虹渐变蛇身**：按段索引每 2 节换一色，深粉 → 珊瑚 → 金黄 → 薄荷 → 天蓝 → 薰衣草，6 色循环
- **蛇头眼睛**：根据移动方向动态绘制白色眼球 + 黑色瞳孔
- **圆角方块**：蛇身、食物均使用 Manhattan 距离做 sub-cell 圆角处理
- **珊瑚橙食物**：常亮显示，圆角方块
- **开始画面**：粉色心形 + "PLAY" 像素字体 + 圆角按钮
- **Game Over**：边框玫红脉冲动画
- **淡紫边框**：正常游戏时柔和的紫色围墙

### 主要文件

| 文件 | 说明 |
|------|------|
| `rtl_basys3/basys3_snake_top.v` | 顶层模块：时钟、按键消抖、VGA、游戏、数码管 |
| `rtl_basys3/basys3_snake_game.v` | 游戏核心 + 渲染逻辑 |
| `rtl_basys3/basys3_vga_timing.v` | 640x480@60Hz VGA 时序 |
| `rtl_basys3/basys3_debounce_pulse.v` | 20ms 按键消抖 + 脉冲 |
| `rtl_basys3/basys3_sevenseg.v` | 4 位七段数码管扫描显示 |
| `basys3/basys3_snake.xdc` | Basys3 管脚约束 |
| `basys3/create_basys3_project.tcl` | Vivado 工程创建脚本 |

### 按键说明

| 按键/开关 | 功能 |
|-----------|------|
| btnC | 开始游戏 |
| btnU / btnD / btnL / btnR | 上 / 下 / 左 / 右 |
| sw[1:0] | 难度选择（00=Easy, 01=Easy, 10=Normal, 11=Hard） |
| sw[15] | 复位 |

### 构建方法

在 Vivado Tcl Console 中执行：

```tcl
cd basys3
source create_basys3_project.tcl
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
```

生成的 bitstream：`basys3/vivado_basys3_snake/basys3_snake.runs/impl_1/basys3_snake_top.bit`

## 七段数码管调试版

七段数码管版本不依赖 VGA，只使用 Basys3 的四位七段数码管和五个方向按键。每按一次按钮，蛇头移动一步，适合没有显示器时先验证按键、消抖、数码管位选和段选逻辑。

主要文件：

- `seg_snake_standalone/rtl/basys3_seg_snake_top.v`
- `seg_snake_standalone/constraints/basys3_seg_snake.xdc`
- `seg_snake_standalone/scripts/create_project.tcl`
- `seg_snake_standalone/README.md`

在 `seg_snake_standalone/` 目录下可通过以下 Tcl 脚本创建 Vivado 工程：

```tcl
source scripts/create_project.tcl
```

## 贡献者

- xiaokongpei
