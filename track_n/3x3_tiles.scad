// ==========================================
// 3x3 Interlocking Puzzle Frame Tiles
// 9 Named Tile Modules + Left & Down Cutout Modules
// ==========================================

// Tile frame dimensions (mm)
tile_width  = 180;
tile_length = 210;
tile_height = 4;
frame_width = 24;   // Frame border thickness

// 3D printer spacing between tiles in the 3x3 layout (mm)
print_gap = 20;

// Puzzle connector dimensions (identical midpoint position on each edge)
neck_width    = 22;   // Width of the connector neck
head_diameter = 24;   // Diameter of the rounded puzzle head
tab_depth     = 14;   // Protrusion depth beyond the tile edge
clearance     = 0.35; // Extra socket gap for 3D printing fit

// Circle smoothness
$fn = 64;

// ------------------------------------------
// Rounded 2D connector profile (+Y direction, centered at X = 0)
// ------------------------------------------
module puzzle_tab_2d(extra_margin = 0) {
    r_head = head_diameter / 2 + extra_margin;
    w_neck = neck_width + 2 * extra_margin;
    d_tab  = tab_depth + extra_margin;
    head_y = max(d_tab - r_head, r_head * 0.65);

    union() {
        translate([-w_neck / 2, -0.01, 0])
            square([w_neck, head_y + 0.02], center = false);

        translate([0, head_y, 0])
            circle(r = r_head);
    }
}

// ------------------------------------------
// Left (-X) and Down (-Y) 2D Cutout Modules
// ------------------------------------------
module cutout_left() {
    mid_y = tile_length / 2;
    translate([0, mid_y, 0])
        rotate([0, 0, -90])
            puzzle_tab_2d(clearance);
}

module cutout_down() {
    mid_x = tile_width / 2;
    translate([mid_x, 0, 0])
        puzzle_tab_2d(clearance);
}

// ------------------------------------------
// Base 2D frame with lower-left corner at [0, 0]
// edges = [top (+Y), bottom (-Y), right (+X), left (-X)]
//   +1 = tab, -1 = socket, 0 = flat outer edge
// ------------------------------------------
module base_tile_2d(edges = [0, 0, 0, 0]) {
    top_edge    = edges[0];
    bottom_edge = edges[1];
    right_edge  = edges[2];
    left_edge   = edges[3];

    mid_x = tile_width / 2;
    mid_y = tile_length / 2;

    module tabs_2d() {
        if (top_edge == 1)
            translate([mid_x, tile_length, 0])
                puzzle_tab_2d(0);

        if (bottom_edge == 1)
            translate([mid_x, 0, 0])
                rotate([0, 0, 180])
                    puzzle_tab_2d(0);

        if (right_edge == 1)
            translate([tile_width, mid_y, 0])
                rotate([0, 0, -90])
                    puzzle_tab_2d(0);

        if (left_edge == 1)
            translate([0, mid_y, 0])
                rotate([0, 0, 90])
                    puzzle_tab_2d(0);
    }

    module sockets_2d() {
        if (top_edge == -1)
            translate([mid_x, tile_length, 0])
                rotate([0, 0, 180])
                    puzzle_tab_2d(clearance);

        if (bottom_edge == -1)
            cutout_down();

        if (right_edge == -1)
            translate([tile_width, mid_y, 0])
                rotate([0, 0, 90])
                    puzzle_tab_2d(clearance);

        if (left_edge == -1)
            cutout_left();
    }

    difference() {
        union() {
            difference() {
                square([tile_width, tile_length], center = false);
                translate([frame_width, frame_width, 0])
                    square([tile_width - 2 * frame_width, tile_length - 2 * frame_width], center = false);
            }
            tabs_2d();
        }
        sockets_2d();
    }
}

// ------------------------------------------
// 9 Individual Tile Modules (lower-left at [0, 0, 0])
// Tabs point up (+Y) and right (+X); sockets sit on bottom (-Y) and left (-X)
// ------------------------------------------

module tile_top_left() {
    linear_extrude(height = tile_height)
        base_tile_2d([0, -1, 1, 0]);
}

module tile_top_mid() {
    linear_extrude(height = tile_height)
        base_tile_2d([0, -1, 1, -1]);
}

module tile_top_right() {
    linear_extrude(height = tile_height)
        base_tile_2d([0, -1, 0, -1]);
}

module tile_mid_left() {
    linear_extrude(height = tile_height)
        base_tile_2d([1, -1, 1, 0]);
}

module tile_mid_mid() {
    linear_extrude(height = tile_height)
        base_tile_2d([1, -1, 1, -1]);
}

module tile_mid_right() {
    linear_extrude(height = tile_height)
        base_tile_2d([1, -1, 0, -1]);
}

module tile_bottom_left() {
    linear_extrude(height = tile_height)
        base_tile_2d([1, 0, 1, 0]);
}

module tile_bottom_mid() {
    linear_extrude(height = tile_height)
        base_tile_2d([1, 0, 1, -1]);
}

module tile_bottom_right() {
    linear_extrude(height = tile_height)
        base_tile_2d([1, 0, 0, -1]);
}

// ------------------------------------------
// 3x3 Grid Assembly with Printer Gap
// ------------------------------------------
module puzzle_3x3() {
    pitch_x = tile_width + print_gap;
    pitch_y = tile_length + print_gap;

    // Bottom row (y = 0)
    translate([0 * pitch_x, 0 * pitch_y, 0]) tile_bottom_left();
    translate([1 * pitch_x, 0 * pitch_y, 0]) tile_bottom_mid();
    translate([2 * pitch_x, 0 * pitch_y, 0]) tile_bottom_right();

    // Middle row (y = 1 * pitch_y)
    translate([0 * pitch_x, 1 * pitch_y, 0]) tile_mid_left();
    translate([1 * pitch_x, 1 * pitch_y, 0]) tile_mid_mid();
    translate([2 * pitch_x, 1 * pitch_y, 0]) tile_mid_right();

    // Top row (y = 2 * pitch_y)
    translate([0 * pitch_x, 2 * pitch_y, 0]) tile_top_left();
    translate([1 * pitch_x, 2 * pitch_y, 0]) tile_top_mid();
    translate([2 * pitch_x, 2 * pitch_y, 0]) tile_top_right();
}

//puzzle_3x3();

//cutout_left();
//cutout_down();