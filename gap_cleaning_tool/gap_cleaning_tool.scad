/*

  gap_cleaning_tool.scad

  (c) 2026 olikraus@gmail.com

  This work is licensed under the Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International License. 
  To view a copy of this license, visit http://creativecommons.org/licenses/by-nc-sa/4.0/.

*/


$fn=16;

thickness = 3;
cube_thickness = 3;
tooldia = 30;
handle_width = tooldia/2+2;
handle_height = 4;
handle_length = 80;
handle_r = 3;
handle_grip_dia = 20;

x_min = 0;
x_max = handle_width;
y_min = 0;
y_max = handle_length;
z_min = 0;
z_max = handle_height;

module gap_cleaning_tool() {
    difference() {
        union() {
            cylinder(d = tooldia, h= thickness);
            translate([-tooldia/2,-handle_length-tooldia/2-handle_r])
            cube([tooldia/2,100,thickness]);
        }
        
        translate([5,-2,-0.01])
        cylinder(d = tooldia-2, h= thickness+0.02);
        
        
    }


if ( thickness < 7 ) {
    translate([-tooldia/4-1,-tooldia/2,thickness])
    rotate([45,0,0])
    cube([tooldia/4,cube_thickness,cube_thickness], center=true);
}

    translate([-tooldia/2,-handle_length-tooldia/2-handle_r, handle_r])
    difference() {
    union() {
        hull() {
            for (x = [x_min, x_max]) {
                for (y = [y_min, y_max]) {
                    for (z = [z_min, z_max]) {
                        translate([x, y, z])
                            sphere(r = handle_r);
                    }
                }
            }
        } // hull

        translate([handle_width/2,handle_width,handle_height+handle_r-0.2])
        linear_extrude(height = 1)
                text(
                    str(thickness),
                    size = 16,
                    halign = "center",
                    valign = "center"
                );
        
    }

    union() {
        translate([ handle_width+handle_grip_dia*0.4, handle_length-handle_grip_dia/2, -handle_r-1])
        cylinder(d=handle_grip_dia, h=thickness+4*handle_r);

        translate([ handle_width+handle_grip_dia*0.4, handle_length-handle_grip_dia*1.5, -handle_r-1])
        cylinder(d=handle_grip_dia, h=thickness+4*handle_r);

        translate([ handle_width+handle_grip_dia*0.4, handle_length-handle_grip_dia*2.5, -handle_r-1])
        cylinder(d=handle_grip_dia, h=thickness+4*handle_r);

        
        
        }
    } // difference

}



gap_cleaning_tool();
translate([handle_width*2,0,0])
gap_cleaning_tool();
//translate([handle_width*3,0,0])
//gap_cleaning_tool();

