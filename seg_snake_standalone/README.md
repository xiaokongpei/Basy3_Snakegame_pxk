# Seven-Segment Snake Debug Version

This standalone Basys3 project uses only the four seven-segment digits and the five onboard buttons. It does not depend on the VGA snake files or shared RTL in the parent project.

## Controls

- `BTNU`: move up
- `BTND`: move down
- `BTNL`: move left
- `BTNR`: move right
- `BTNC`: reset to the leftmost digit, segment `A`

There is no automatic movement. Each debounced button press moves the snake head once.

## Position Model

Only the outer `0`-shape segments are used:

```text
    A
  F   B
  E   C
    D
```

Segment `G`, the middle horizontal segment, is never used.

## Inter-Digit Movement

The code treats the four digits as left-to-right columns:

- column 0: `AN3`, leftmost
- column 1: `AN2`
- column 2: `AN1`
- column 3: `AN0`, rightmost

Crossing between digits only happens through the side segments:

- `Right` on `B` moves to `F` of the digit on the right.
- `Right` on `C` moves to `E` of the digit on the right.
- `Left` on `F` moves to `B` of the digit on the left.
- `Left` on `E` moves to `C` of the digit on the left.

At the outer boundary, the same command is ignored.

## Vivado

From this directory:

```tcl
source scripts/create_project.tcl
```
