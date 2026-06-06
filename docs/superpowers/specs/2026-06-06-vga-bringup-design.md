# VGA Bring-Up Design

## Goal

Build a minimal Basys3 VGA bring-up path that verifies the board, VGA cable, display, RGB pins, and HS/VS timing before debugging the full snake game.

## Scope

This first stage does not change the existing snake game logic. It adds a standalone VGA test top module and a Vivado Tcl script that can be synthesized and programmed independently.

## Existing Context

The repository already has a Basys3 VGA route:

- `rtl_basys3/basys3_snake_top.v` is the full snake top.
- `rtl_basys3/basys3_vga_timing.v` generates 640x480 VGA timing from a 25 MHz pixel enable.
- `basys3/basys3_snake.xdc` maps `clk100`, VGA RGB, `Hsync`, and `Vsync` to Basys3 pins.
- `basys3/create_basys3_project.tcl` builds the full snake Vivado project.

## Proposed Design

Create `rtl_basys3/basys3_vga_bringup_top.v` with the same VGA-related top-level port names used by the existing XDC:

- `clk100`
- `vgaRed[3:0]`
- `vgaGreen[3:0]`
- `vgaBlue[3:0]`
- `Hsync`
- `Vsync`

The module will reuse `basys3_vga_timing.v`. It will divide the 100 MHz board clock by four to create the existing `pixel_tick` enable used by the timing module.

The test image will be deterministic:

- Black outside visible video.
- Blue border around the 640x480 active area.
- Four vertical color bars in the active area: red, green, blue, white.
- A small checker/grid cue in the lower portion to show pixel coordinate stability.

## Build Flow

Create `basys3/create_vga_bringup_project.tcl`.

The script will:

- Create `basys3_vga_bringup` under `basys3/vivado_basys3_vga_bringup`.
- Add `../rtl_basys3/basys3_vga_timing.v`.
- Add `../rtl_basys3/basys3_vga_bringup_top.v`.
- Reuse `./basys3_snake.xdc`.
- Set top to `basys3_vga_bringup_top`.

## Success Criteria

After programming the board, the monitor should detect a stable 640x480-style VGA signal and show a stable test image with clear border and color bars.

If this works, the next stage is to switch back to `basys3_snake_top` and debug game rendering or controls with confidence that the VGA physical display path works.

## Out Of Scope

- No snake movement changes.
- No food generation changes.
- No seven-segment debug changes.
- No changes to existing `basys3_snake_top.v` in this stage.
