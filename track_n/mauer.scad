/*

    mauer.scad
    
    optimized for 0.2mm layer height
    
    
    Bemalen:
        Basis: Citadel Administratum Grey oder Rakarth Flesh oder helleres
        pallid wych flesh
        
        Dann mit grau die steine bemalen oder bürsten
                Dawnstone, Necron Compound
                mit Nuln Oil betupfen
        
        Ggf mos andeuten mit 
                Athonian Camoshade



        Entweder
            Grundieren: pallid wych flesh   
            Trockenbürsten: Necron Compound
            --> Modern & Freundlich
            
        Oder:
            Grundieren: Rakarth Flesh
            Bürsten mit: Dawnstone
            --> Alt & Düster

        Athonian Camoshade (dunkel grün) funktioniert nicht

*/

// --- Parameters for N scale (1:160, print-optimized) ---
brick_length = 1.8*2.7;     // + 0.2mm mortar gap = 2.0mm grid pitch
brick_depth  = 0.9*2.7;     // + 0.2mm mortar gap = 1.1mm grid pitch
brick_height = 0.7*2.7-0.2;     // + 0.2mm mortar gap = 0.9mm grid pitch
mortar_gap   = 0.15*2.7;

// Separate mortar joint parameters (initialized to match mortar_gap)
mortar_gap_x     = mortar_gap; // Horizontal joint width (between bricks along X/Y & arch wedge gap)
mortar_gap_z     = mortar_gap+0.2; // Vertical joint height (between brick courses & radial arch height)
mortar_depth_mm  = mortar_gap+0.1; // Joint depth (recess of inner core / ring & cutout clearance)

// Overall gateway / column dimensions
default_w_bricks      = 6;
default_l_bricks      = 3;
default_height_bricks = 10;

// Arch defaults
default_arch_height_bricks = 5;   // Height of semicircular arch in brick courses
default_arch_base_z_bricks = 4;   // Lower section height in brick courses
default_arch_fn            = 128; // Circle resolution ($fn) for inner arch & cutout

// --- Helper functions ---
function dim_from_bricks(count) = count * (brick_length + mortar_gap_x) + brick_depth;

function height_from_courses(courses, top_mortar_gap = false) =
    let(c = max(floor(courses), 1))
    c * brick_height + max(c - 1, 0) * mortar_gap_z + (top_mortar_gap ? mortar_gap_z : 0);

function arch_outer_radius(height_bricks) =
    height_bricks * brick_height + max(height_bricks - 1, 0) * mortar_gap_z;

function arch_inner_radius(height_bricks) =
    max(arch_outer_radius(height_bricks) - brick_depth, 0.2);

function arch_stone_count(height_bricks) =
    2 * max(floor(height_bricks), 1) + 1;

// --- Modules: Bricks & Columns ---

module brick(l, w, h) {
    cube([l, w, h]);
}

// Brick course for arbitrary exact outer dimensions (x_mm, y_mm)
module brick_layer_mm(mirror_flag, x_mm, y_mm) {
    pitch  = brick_length + mortar_gap_x;
    n_x    = max(floor((x_mm - brick_depth + mortar_gap_x) / pitch), 1);
    n_y    = max(floor((y_mm - brick_depth + mortar_gap_x) / pitch), 1);
    step_x = (x_mm - brick_depth) / n_x;
    step_y = (y_mm - brick_depth) / n_y;
    len_x  = max(step_x - mortar_gap_x, 0.2);
    len_y  = max(step_y - mortar_gap_x, 0.2);

    mirror([mirror_flag, 0, 0]) {
        // Front (-y_mm/2) and back (+y_mm/2) edges along X
        for (side = [0, 2]) {
            rotate([0, 0, side * 90])
            translate([-x_mm / 2, -y_mm / 2, 0])
                for (i = [0 : n_x - 1])
                    translate([i * step_x, 0, 0])
                        brick(len_x, brick_depth, brick_height);
        }

        // Right (+x_mm/2) and left (-x_mm/2) edges along Y
        for (side = [1, 3]) {
            rotate([0, 0, side * 90])
            translate([-y_mm / 2, -x_mm / 2, 0])
                for (i = [0 : n_y - 1])
                    translate([i * step_y, 0, 0])
                        brick(len_y, brick_depth, brick_height);
        }
    }
}

// Column built from exact millimeter footprint (x_mm, y_mm) and height in brick courses
module column_mm(courses, x_mm, y_mm, top_mortar_gap = false, recess_top_core = false) {
    c       = max(floor(courses), 1);
    total_h = height_from_courses(c, top_mortar_gap);
    core_x  = max(x_mm - 2 * mortar_depth_mm, 0.1);
    core_y  = max(y_mm - 2 * mortar_depth_mm, 0.1);
    core_h  = recess_top_core ? max(total_h - mortar_gap_z, 0.1) : total_h;

    union() {
        // 1. Recessed inner core (creates mortar_depth_mm on all 4 sides)
        translate([-core_x / 2, -core_y / 2, 0])
            cube([core_x, core_y, core_h]);

        // 2. Outer brick courses on all 4 sides
        for (z = [0 : c - 1]) {
            translate([0, 0, z * (brick_height + mortar_gap_z)])
                brick_layer_mm(z % 2, x_mm, y_mm);
        }
    }
}

// Convenience wrapper using brick counts (w_bricks, l_bricks)
module column(height_in_bricks, w_bricks = default_w_bricks, l_bricks = default_l_bricks, top_mortar_gap = false, recess_top_core = false) {
    column_mm(
        height_in_bricks,
        dim_from_bricks(max(floor(w_bricks), 1)),
        dim_from_bricks(max(floor(l_bricks), 1)),
        top_mortar_gap,
        recess_top_core
    );
}

// --- Modules: Round Arch & Upper Cutout ---

module arch_stone(r_inner, r_outer, angle_deg, depth) {
    half_a = angle_deg / 2;
    steps  = 12;

    pts_outer = [
        for (i = [0 : steps])
            let(a = -half_a + i * angle_deg / steps)
            [r_outer * sin(a), r_outer * cos(a)]
    ];

    pts_inner = [
        for (i = [steps : -1 : 0])
            let(a = -half_a + i * angle_deg / steps)
            [r_inner * sin(a), r_inner * cos(a)]
    ];

    rotate([90, 0, 0])
    linear_extrude(height = depth, center = true)
        polygon(concat(pts_outer, pts_inner));
}

module upper_arch_cutout(height_bricks, tunnel_depth, clearance_gap = mortar_depth_mm, arch_fn = default_arch_fn) {
    h_bricks = max(floor(height_bricks), 1);
    r_cut    = arch_outer_radius(h_bricks) + clearance_gap;
    cut_d    = tunnel_depth + 2 * clearance_gap;
    fn_val   = max(floor(arch_fn), 8);

    rotate([90, 0, 0])
    linear_extrude(height = cut_d, center = true)
        intersection() {
            circle(r = r_cut, $fn = fn_val);
            translate([-r_cut, 0])
                square([2 * r_cut, r_cut]);
        }
}

module round_arch(
    height_bricks = default_arch_height_bricks,
    tunnel_depth  = dim_from_bricks(default_l_bricks),
    arch_fn       = default_arch_fn
) {
    h_bricks   = max(floor(height_bricks), 1);
    num_stones = arch_stone_count(h_bricks);
    fn_val     = max(floor(arch_fn), 8);

    r_outer = arch_outer_radius(h_bricks);
    r_inner = arch_inner_radius(h_bricks);

    r_mid     = (r_inner + r_outer) / 2;
    gap_angle = (mortar_gap_x / r_mid) * (180 / PI);

    total_stone_angle = 180 - (num_stones - 1) * gap_angle;
    stone_angle       = total_stone_angle / num_stones;
    pitch_angle       = stone_angle + gap_angle;

    half_count = floor(num_stones / 2);

    union() {
        // 1. Wedge-shaped arch stones (flush at front and back with tunnel_depth)
        for (i = [-half_count : half_count]) {
            rotate([0, i * pitch_angle, 0])
                arch_stone(r_inner, r_outer, stone_angle, tunnel_depth);
        }

        // 2. Solid inner ring: protrudes outward by 2 * mortar_depth_mm,
        //    inner radius matches r_inner for a clean continuous semicircle inside
        mortar_depth = max(tunnel_depth - 2 * mortar_depth_mm, 0.1);
        mortar_r_in  = r_inner;
        mortar_r_out = r_outer + 2 * mortar_depth_mm;

        rotate([90, 0, 0])
        linear_extrude(height = mortar_depth, center = true)
            difference() {
                intersection() {
                    circle(r = mortar_r_out, $fn = fn_val);
                    translate([-mortar_r_out, 0])
                        square([2 * mortar_r_out, mortar_r_out]);
                }
                circle(r = mortar_r_in, $fn = fn_val);
            }
    }
}

// --- Lower Section: Simply Two Columns (Left + Right) with Gap Between ---
module lower_pier_section(
    base_courses   = default_arch_base_z_bricks,
    w_bricks       = default_w_bricks,
    l_bricks       = default_l_bricks,
    arch_height    = default_arch_height_bricks,
    top_mortar_gap = true
) {
    width_mm  = dim_from_bricks(max(floor(w_bricks), 1));
    length_mm = dim_from_bricks(max(floor(l_bricks), 1));

    opening_w = 2 * arch_inner_radius(arch_height);
    pier_w    = max((width_mm - opening_w) / 2, brick_depth + 2 * mortar_gap_x);
    pier_x    = (width_mm - pier_w) / 2;

    union() {
        translate([-pier_x, 0, 0])
            column_mm(base_courses, pier_w, length_mm, top_mortar_gap, false);

        translate([pier_x, 0, 0])
            column_mm(base_courses, pier_w, length_mm, top_mortar_gap, false);
    }
}

// --- Upper Section: Full-width Masonry + Arch at Baseline z = 0 ---
module upper_arch_section(
    upper_courses  = max(default_height_bricks - default_arch_base_z_bricks, 1),
    w_bricks       = default_w_bricks,
    l_bricks       = default_l_bricks,
    arch_height    = default_arch_height_bricks,
    top_mortar_gap = false,
    arch_fn        = default_arch_fn,
    recess_top_core = true
) {
    width_mm  = dim_from_bricks(max(floor(w_bricks), 1));
    length_mm = dim_from_bricks(max(floor(l_bricks), 1));
    cut_eps   = 0.01;

    union() {
        difference() {
            column_mm(upper_courses, width_mm, length_mm, top_mortar_gap, recess_top_core);

            // Shift semicircular cutout down by 0.01 to avoid coplanar faces at baseline
            translate([0, 0, -cut_eps])
                upper_arch_cutout(arch_height, length_mm, mortar_depth_mm, arch_fn);
        }

        round_arch(arch_height, length_mm, arch_fn);
    }
}

// --- Combined Gateway (Lower Two Columns + Upper Arch Section) ---
module gateway_column(
    total_height_bricks = default_height_bricks,
    w_bricks            = default_w_bricks,
    l_bricks            = default_l_bricks,
    arch_height         = default_arch_height_bricks,
    arch_base_z_bricks  = default_arch_base_z_bricks,
    arch_fn             = default_arch_fn
) {
    base_c     = max(floor(arch_base_z_bricks), 1);
    total_c    = max(floor(total_height_bricks), base_c + 1);
    upper_c    = total_c - base_c;
    baseline_z = height_from_courses(base_c, true);

    union() {
        lower_pier_section(base_c, w_bricks, l_bricks, arch_height, true);

        translate([0, 0, baseline_z])
            upper_arch_section(upper_c, w_bricks, l_bricks, arch_height, false, arch_fn, recess_top_core = true);
    }
}

// --- Call ---
gateway_column(
    total_height_bricks = default_height_bricks,
    w_bricks            = default_w_bricks,
    l_bricks            = default_l_bricks,
    arch_height         = default_arch_height_bricks,
    arch_base_z_bricks  = default_arch_base_z_bricks,
    arch_fn             = default_arch_fn
);