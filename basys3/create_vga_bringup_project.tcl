create_project basys3_vga_bringup ./vivado_basys3_vga_bringup -part xc7a35tcpg236-1 -force

add_files ../rtl_basys3/basys3_vga_timing.v
add_files ../rtl_basys3/basys3_vga_bringup_top.v
add_files -fileset constrs_1 ./basys3_snake.xdc

set_property top basys3_vga_bringup_top [current_fileset]
update_compile_order -fileset sources_1
