create_project basys3_snake ./vivado_basys3_snake -part xc7a35tcpg236-1 -force

add_files ../rtl_basys3/basys3_debounce_pulse.v
add_files ../rtl_basys3/basys3_vga_timing.v
add_files ../rtl_basys3/basys3_snake_game.v
add_files ../rtl_basys3/basys3_sevenseg.v
add_files ../rtl_basys3/basys3_snake_top.v
add_files -fileset constrs_1 ./basys3_snake.xdc

set_property top basys3_snake_top [current_fileset]
update_compile_order -fileset sources_1
