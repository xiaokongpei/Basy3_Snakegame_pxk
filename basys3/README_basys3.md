# Basys3 Snake Port

This directory contains a Basys3-oriented VGA port of the snake game.

## Target

- Board: Digilent Basys3, Artix-7 `xc7a35tcpg236-1`
- Clock: 100 MHz on `W5`
- Display: onboard VGA, 640x480 at about 60 Hz
- VGA timing: 25 MHz pixel enable generated from the 100 MHz board clock

## Controls

- `BTNC`: start or restart
- `BTNU`: move up
- `BTND`: move down
- `BTNL`: move left
- `BTNR`: move right
- `SW[1:0]`: speed, `00` and `01` are easy, `10` normal, `11` hard
- `SW15`: reset

## Outputs

- VGA connector: game display
- Seven-segment display: score
- `LED[7:0]`: score in binary
- `LED[9:8]`: selected speed
- `LED15`: idle or game-over state

## Vivado

From this directory:

```tcl
source create_basys3_project.tcl
```

The script creates a local Vivado project under `vivado_basys3_snake` and sets
`basys3_snake_top` as the top module.
