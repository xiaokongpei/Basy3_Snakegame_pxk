create_project basys3_seg_snake ./vivado_basys3_seg_snake -part xc7a35tcpg236-1 -force

add_files ./rtl/basys3_seg_snake_top.v
add_files -fileset constrs_1 ./constraints/basys3_seg_snake.xdc

set_property top basys3_seg_snake_top [current_fileset]
update_compile_order -fileset sources_1
