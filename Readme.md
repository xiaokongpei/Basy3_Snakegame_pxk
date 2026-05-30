# Basy3 Snake Game

基于 Basys3 FPGA 开发板的贪吃蛇游戏设计项目，使用 Verilog HDL 实现。

## 项目内容

本仓库目前包含三个版本：

- 原始 HDMI/课程工程源码：`rtl/`、`prj/`
- Basys3 VGA 移植版：`rtl_basys3/`、`basys3/`
- 四位七段数码管调试版：`seg_snake_standalone/`

## Basys3 VGA 版本

Basys3 VGA 版本使用板载 100 MHz 时钟和 VGA 接口，目标是在外接 VGA 显示设备上运行完整贪吃蛇画面。

主要文件：

- `rtl_basys3/basys3_snake_top.v`
- `rtl_basys3/basys3_snake_game.v`
- `rtl_basys3/basys3_vga_timing.v`
- `basys3/basys3_snake.xdc`
- `basys3/create_basys3_project.tcl`

在 `basys3/` 目录下可通过以下 Tcl 脚本创建 Vivado 工程：

```tcl
source create_basys3_project.tcl
```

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
