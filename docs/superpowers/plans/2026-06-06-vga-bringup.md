# VGA Bring-Up Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a standalone Basys3 VGA test-image project so the physical VGA display path can be verified before the snake game is debugged.

**Architecture:** Reuse the existing `basys3_vga_timing` module and existing Basys3 XDC. Add a new top module that only generates a deterministic VGA test pattern, plus a Tcl script that creates a separate Vivado project for this bring-up target.

**Tech Stack:** Verilog HDL, Xilinx Vivado Tcl, Digilent Basys3 `xc7a35tcpg236-1`, VGA 640x480 timing.

---

## File Structure

- Create `rtl_basys3/basys3_vga_bringup_top.v`: standalone VGA test-pattern top module.
- Create `basys3/create_vga_bringup_project.tcl`: Vivado project creation script for bring-up.
- Reuse `rtl_basys3/basys3_vga_timing.v`: existing timing generator.
- Reuse `basys3/basys3_snake.xdc`: existing pin constraints with compatible top-level VGA port names.

### Task 1: Add Standalone VGA Bring-Up Top

**Files:**
- Create: `rtl_basys3/basys3_vga_bringup_top.v`

- [ ] **Step 1: Create the module**

Add this complete Verilog file:

```verilog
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
```

- [ ] **Step 2: Check source references**

Run:

```powershell
rg -n "module basys3_vga_bringup_top|basys3_vga_timing|pixel_tick|border|checker" rtl_basys3/basys3_vga_bringup_top.v
```

Expected: the command prints the module declaration, timing instance, and test-pattern logic.

### Task 2: Add Vivado Project Script

**Files:**
- Create: `basys3/create_vga_bringup_project.tcl`

- [ ] **Step 1: Create the Tcl script**

Add this complete Tcl file:

```tcl
create_project basys3_vga_bringup ./vivado_basys3_vga_bringup -part xc7a35tcpg236-1 -force

add_files ../rtl_basys3/basys3_vga_timing.v
add_files ../rtl_basys3/basys3_vga_bringup_top.v
add_files -fileset constrs_1 ./basys3_snake.xdc

set_property top basys3_vga_bringup_top [current_fileset]
update_compile_order -fileset sources_1
```

- [ ] **Step 2: Verify the script references existing files**

Run:

```powershell
Test-Path basys3/create_vga_bringup_project.tcl
Test-Path rtl_basys3/basys3_vga_timing.v
Test-Path rtl_basys3/basys3_vga_bringup_top.v
Test-Path basys3/basys3_snake.xdc
```

Expected: all four commands print `True`.

### Task 3: Build And Board Test

**Files:**
- No source edits.

- [ ] **Step 1: Create the Vivado project**

In Vivado Tcl Console, run:

```tcl
cd D:/Elec_project/FPGA_Code/HomeWork/Basy3_Snakegame_pxk/basys3
source create_vga_bringup_project.tcl
```

Expected: Vivado creates `vivado_basys3_vga_bringup` and sets top module to `basys3_vga_bringup_top`.

- [ ] **Step 2: Generate bitstream**

In Vivado, run synthesis, implementation, and bitstream generation from the GUI or Tcl:

```tcl
launch_runs impl_1 -to_step write_bitstream
wait_on_run impl_1
```

Expected: bitstream generation completes without timing or DRC errors that block bitstream creation.

- [ ] **Step 3: Program board**

Use Vivado Hardware Manager to program the Basys3 board with:

```text
basys3/vivado_basys3_vga_bringup/basys3_vga_bringup.runs/impl_1/basys3_vga_bringup_top.bit
```

Expected: monitor shows a stable image with blue border, red/green/blue/white bars, and lower checker pattern.

### Task 4: Commit

**Files:**
- Add: `rtl_basys3/basys3_vga_bringup_top.v`
- Add: `basys3/create_vga_bringup_project.tcl`
- Add: `docs/superpowers/specs/2026-06-06-vga-bringup-design.md`
- Add: `docs/superpowers/plans/2026-06-06-vga-bringup.md`

- [ ] **Step 1: Review git status**

Run:

```powershell
git status --short
```

Expected: the new source, Tcl, spec, and plan files are listed. Generated Vivado directories should remain untracked and should not be added.

- [ ] **Step 2: Commit only source and docs**

Run:

```powershell
git add rtl_basys3/basys3_vga_bringup_top.v basys3/create_vga_bringup_project.tcl docs/superpowers/specs/2026-06-06-vga-bringup-design.md docs/superpowers/plans/2026-06-06-vga-bringup.md
git commit -m "feat: add basys3 vga bringup target"
```

Expected: a commit is created containing only the bring-up target and docs.
