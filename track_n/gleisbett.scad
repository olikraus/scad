/*

  gleisbett.scad
    
  (c) olikraus@gmail.com

  This work is licensed under the Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International License. 
  To view a copy of this license, visit http://creativecommons.org/licenses/by-nc-sa/4.0/.
    
  optimized for 0.2mm layer height for the slicer
  
  total size 540 x 630

  History
    10 Dec 26           Updated the screw holes in the frame d=3.4, larger head

*/

// Circle smoothness
$fn = 16;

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
default_arch_count    = is_undef(default_arch_count) ? 1 : default_arch_count; // Number of archways (n)
default_w_bricks      = is_undef(default_w_bricks) ? 1 : default_w_bricks; // Width of a single lower column/pier (in brick units; 1 = 1.5 brick width)
default_l_bricks      = is_undef(default_l_bricks) ? 3 : default_l_bricks;
default_height_bricks = is_undef(default_height_bricks) ? 10 : default_height_bricks;

// Arch defaults
default_arch_height_bricks = 5;   // Height of semicircular arch in brick courses
default_arch_base_z_bricks = 4;   // Lower section height in brick courses
default_arch_fn            = 16; // Circle resolution ($fn) for inner arch & cutout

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

// --- Lower Section: Columns (Piers) with Arches Between ---
module lower_pier_section(
    n              = default_arch_count,
    base_courses   = default_arch_base_z_bricks,
    w_bricks       = default_w_bricks,
    l_bricks       = default_l_bricks,
    arch_height    = default_arch_height_bricks,
    top_mortar_gap = true
) {
    n_arch    = max(floor(n), 1);
    pier_w    = dim_from_bricks(max(floor(w_bricks), 1));
    length_mm = dim_from_bricks(max(floor(l_bricks), 1));
    arch_w    = 2 * arch_inner_radius(arch_height);
    pitch     = pier_w + arch_w;
    total_w   = (n_arch + 1) * pier_w + n_arch * arch_w;

    union() {
        for (k = [0 : n_arch]) {
            pier_x = -total_w / 2 + pier_w / 2 + k * pitch;
            translate([pier_x, 0, 0])
                column_mm(base_courses, pier_w, length_mm, top_mortar_gap, false);
        }
    }
}

// --- Upper Section: Full-width Masonry + n Arches at Baseline z = 0 ---
module upper_arch_section(
    n               = default_arch_count,
    upper_courses   = max(default_height_bricks - default_arch_base_z_bricks, 1),
    w_bricks        = default_w_bricks,
    l_bricks        = default_l_bricks,
    arch_height     = default_arch_height_bricks,
    top_mortar_gap  = false,
    arch_fn         = default_arch_fn,
    recess_top_core = true
) {
    n_arch    = max(floor(n), 1);
    pier_w    = dim_from_bricks(max(floor(w_bricks), 1));
    length_mm = dim_from_bricks(max(floor(l_bricks), 1));
    arch_w    = 2 * arch_inner_radius(arch_height);
    pitch     = pier_w + arch_w;
    total_w   = (n_arch + 1) * pier_w + n_arch * arch_w;

    total_h   = height_from_courses(upper_courses, top_mortar_gap);
    core_x    = max(total_w - 2 * mortar_depth_mm, 0.1);
    core_y    = max(length_mm - 2 * mortar_depth_mm, 0.1);
    core_h    = recess_top_core ? max(total_h - mortar_gap_z, 0.1) : total_h;
    cut_eps   = 0.01;

    union() {
        difference() {
            column_mm(upper_courses, total_w, length_mm, top_mortar_gap, recess_top_core);

            // Shift semicircular cutouts down by 0.01 to avoid coplanar faces at baseline
            for (i = [0 : n_arch - 1]) {
                arch_x = -total_w / 2 + pier_w + arch_w / 2 + i * pitch;
                translate([arch_x, 0, -cut_eps])
                    upper_arch_cutout(arch_height, length_mm, mortar_depth_mm, arch_fn);
            }
        }

        for (i = [0 : n_arch - 1]) {
            arch_x = -total_w / 2 + pier_w + arch_w / 2 + i * pitch;
            translate([arch_x, 0, 0])
                round_arch(arch_height, length_mm, arch_fn);
        }

        if (recess_top_core) {
            translate([-core_x / 2, -core_y / 2, 0])
                render(convexity = 10)
                top_wave_noise_cap(
                    x_len = core_x,
                    y_len = core_y,
                    z_top = total_h,
                    grid_step = 1.2,
                    base_h = 0.15,
                    wave_amp = 0.05,
                    noise_amp = 0.1,
                    seed = 42,
                    overlap = mortar_gap_z
                );
        }
    }
}

// Deckplatte mit Wellenmuster + Rauschen (von Grund auf neu aufgebaut für ein sauberes, geschlossenes Mesh)
module top_wave_noise_cap(
    x_len,
    y_len,
    z_top,
    nx = 0,
    ny = 0,
    grid_step = 1.2,
    base_h = 0.15,
    wave_amp = 0.05,
    noise_amp = 0.1,
    freq_x = 0.45,
    freq_y = 0.35,
    seed = 42,
    overlap = 0.5
) {
    gx = nx > 0 ? max(floor(nx), 1) : max(round(x_len / grid_step), 4);
    gy = ny > 0 ? max(floor(ny), 1) : max(round(y_len / grid_step), 4);
    cols = gx + 1;
    rows = gy + 1;
    grid_n = cols * rows;

    z_bot = z_top - overlap;
    z_base = z_bot + base_h;

    phases = rands(0, 360, 4, seed + 1);
    rnd_z  = rands(-noise_amp, noise_amp, grid_n, seed + 2);

    // 1. Top points (noisy/wavy surface)
    top_pts = [
        for (iy = [0 : rows - 1])
            for (ix = [0 : cols - 1])
                let(
                    x = ix * (x_len / gx),
                    y = iy * (y_len / gy),
                    w1 = sin(x * freq_x * 360 + phases[0]) * cos(y * freq_y * 360 + phases[1]),
                    w2 = cos((x + y) * ((freq_x + freq_y) * 0.5) * 180 + phases[2]),
                    dz = wave_amp * (0.7 * w1 + 0.3 * w2) + rnd_z[iy * cols + ix],
                    z = max(z_base + dz, z_bot + 0.02)
                )
                [x, y, z]
    ];

    // 2. Bottom points (flat base at z_bot)
    bot_pts = [
        for (iy = [0 : rows - 1])
            for (ix = [0 : cols - 1])
                let(
                    x = ix * (x_len / gx),
                    y = iy * (y_len / gy)
                )
                [x, y, z_bot]
    ];

    points = concat(top_pts, bot_pts);

    // 3. Top faces (+Z normal)
    top_faces = [
        for (iy = [0 : gy - 1])
            for (ix = [0 : gx - 1])
                let(
                    a = iy * cols + ix,
                    b = iy * cols + (ix + 1),
                    c = (iy + 1) * cols + (ix + 1),
                    d = (iy + 1) * cols + ix
                )
                each [
                    [a, b, c],
                    [a, c, d]
                ]
    ];

    // 4. Bottom faces (-Z normal)
    bot_faces = [
        for (iy = [0 : gy - 1])
            for (ix = [0 : gx - 1])
                let(
                    a = grid_n + iy * cols + ix,
                    b = grid_n + iy * cols + (ix + 1),
                    c = grid_n + (iy + 1) * cols + (ix + 1),
                    d = grid_n + (iy + 1) * cols + ix
                )
                each [
                    [a, c, b],
                    [a, d, c]
                ]
    ];

    // 5. Front wall (iy = 0, normal -Y)
    front_faces = [
        for (ix = [0 : gx - 1])
            let(
                k0 = ix,
                k1 = ix + 1,
                k0_b = grid_n + ix,
                k1_b = grid_n + ix + 1
            )
            each [
                [k1, k0, k1_b],
                [k0, k0_b, k1_b]
            ]
    ];

    // 6. Back wall (iy = gy, normal +Y)
    back_faces = [
        for (ix = [0 : gx - 1])
            let(
                row_t = gy * cols,
                k0 = row_t + ix,
                k1 = row_t + ix + 1,
                k0_b = grid_n + row_t + ix,
                k1_b = grid_n + row_t + ix + 1
            )
            each [
                [k0, k1, k0_b],
                [k1, k1_b, k0_b]
            ]
    ];

    // 7. Left wall (ix = 0, normal -X)
    left_faces = [
        for (iy = [0 : gy - 1])
            let(
                k0 = iy * cols,
                k1 = (iy + 1) * cols,
                k0_b = grid_n + iy * cols,
                k1_b = grid_n + (iy + 1) * cols
            )
            each [
                [k1, k1_b, k0],
                [k0, k1_b, k0_b]
            ]
    ];

    // 8. Right wall (ix = gx, normal +X)
    right_faces = [
        for (iy = [0 : gy - 1])
            let(
                k0 = iy * cols + gx,
                k1 = (iy + 1) * cols + gx,
                k0_b = grid_n + iy * cols + gx,
                k1_b = grid_n + (iy + 1) * cols + gx
            )
            each [
                [k0, k0_b, k1],
                [k1, k0_b, k1_b]
            ]
    ];

    faces = concat(
        top_faces,
        bot_faces,
        front_faces,
        back_faces,
        left_faces,
        right_faces
    );

    polyhedron(points = points, faces = faces, convexity = 10);
}

// --- Combined Gateway (Lower Columns + Upper Arch Section with n Archways) ---
module gateway_column(
    n                   = default_arch_count,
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
        lower_pier_section(
            n              = n,
            base_courses   = base_c,
            w_bricks       = w_bricks,
            l_bricks       = l_bricks,
            arch_height    = arch_height,
            top_mortar_gap = true
        );

        translate([0, 0, baseline_z])
            upper_arch_section(
                n               = n,
                upper_courses   = upper_c,
                w_bricks        = w_bricks,
                l_bricks        = l_bricks,
                arch_height     = arch_height,
                top_mortar_gap  = false,
                arch_fn         = arch_fn,
                recess_top_core = true
            );
    }
}



//==================================================================
// --- Globale Standardwerte für den Querschnitt & Auflösung ---
default_w_top      = 20.0;  // Breite Oberkante Gleisbett (mm)
default_w_bottom   = 20.0;  // Breite Unterkante Gleisbett (mm)
default_bed_height = 150.0; // Dicke (eigentlich  die Höhe) des Gleisbett-Körpers (mm)
default_steps      = 4;     // Segmente entlang des Gleises
default_extra      = 0.0;   // Überlappung (° bei Bögen, mm bei Geraden)
basement_height = 33; // basement / Keller, muss hoeher sein als die dicke der tiles


module doorway(width = 30, height = 30, length = 100) {
    hull() {
        cylinder(d=width, h=height);
        translate([0,0,height])
        sphere(d=width);
        translate([0,length,0]) {
        cylinder(d=width, h=height);
        translate([0,0,height])
        sphere(d=width);
        }
    }
}


module door(width = 30, height = 30, depth = 20) {
    union() {
        translate([0,0,height/2])
        cube([width,depth,height], center=true);
        translate([0,0,height])
        rotate([90,0,0])
        cylinder(d=width,h=depth, center=true);
    }
}

// --- Kubische Bézier-Höhenfunktion ---
function bezier1D(p0, p1, p2, p3, t) =
    pow(1 - t, 3) * p0 +
    3 * pow(1 - t, 2) * t * p1 +
    3 * (1 - t) * pow(t, 2) * p2 +
    pow(t, 3) * p3;

function z_profile(t, L, z0, z1, m0, m1) =
    bezier1D(
        z0,
        z0 + (m0 * L) / 3.0,
        z1 - (m1 * L) / 3.0,
        z1,
        t
    );

function arc_pt(r, ang, z) = [r * cos(ang), r * sin(ang), z];


// --- Basis-Modul: Gerades Gleisbett (direkte Polyhedron-Implementierung) ---


module gleisbett_gerade(
    laenge,
    starthoehe,
    startsteigung,
    endhoehe,
    endsteigung,
    extra      = default_extra,
    w_top      = default_w_top,
    w_bottom   = default_w_bottom,
    bed_height = default_bed_height,
    steps      = default_steps
) {
    x_start = -extra;
    x_end   = laenge + extra;
    dx_span = x_end - x_start;

    yb = w_bottom / 2;
    yt = w_top / 2;

    points = [
        for (i = [0 : steps])
            let(
                v  = i / steps,
                x  = x_start + v * dx_span,
                u  = (laenge != 0) ? (x / laenge) : v,
                zt = z_profile(u, laenge, starthoehe, endhoehe, startsteigung, endsteigung),
                zb = zt - bed_height
            )
            each [
                [x, -yb, zb], // 0: unten, -Y
                [x,  yb, zb], // 1: unten, +Y
                [x,  yt, zt], // 2: oben,  +Y
                [x, -yt, zt]  // 3: oben,  -Y
            ]
    ];

    side_faces = [
        for (i = [0 : steps - 1])
            let(
                a  = i * 4,
                b  = (i + 1) * 4,
                q0 = [a + 0, b + 0, b + 1, a + 1], // Unterseite
                q1 = [a + 1, b + 1, b + 2, a + 2], // +Y Seite
                q2 = [a + 2, b + 2, b + 3, a + 3], // Oberseite
                q3 = [a + 3, b + 3, b + 0, a + 0]  // -Y Seite
            )
            each [
                [q0[0], q0[1], q0[2]], [q0[0], q0[2], q0[3]],
                [q1[0], q1[1], q1[2]], [q1[0], q1[2], q1[3]],
                [q2[0], q2[1], q2[2]], [q2[0], q2[2], q2[3]],
                [q3[0], q3[1], q3[2]], [q3[0], q3[2], q3[3]]
            ]
    ];

    last = steps * 4;
    sc   = [1, 2, 3, 0];
    ec   = [last + 3, last + 2, last + 1, last + 0];

    faces = concat(
        side_faces,
        [
            [sc[0], sc[1], sc[2]], [sc[0], sc[2], sc[3]],
            [ec[0], ec[1], ec[2]], [ec[0], ec[2], ec[3]]
        ]
    );

    polyhedron(points = points, faces = faces, convexity = 10);
}



// --- Modul n_gerade(): boolesche Steigungs-Flags & Überlänge extra ---
module n_gerade(
    laenge,
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    avg_slope = (laenge != 0) ? ((endhoehe - starthoehe) / laenge) : 0.0;

    rotate([0,0,90])
    gleisbett_gerade(
        laenge        = laenge,
        starthoehe    = starthoehe,
        startsteigung = startsteigung ? avg_slope : 0.0,
        endhoehe      = endhoehe,
        endsteigung   = endsteigung   ? avg_slope : 0.0,
        extra         = extra,
        w_top         = w_top,
        w_bottom      = w_bottom,
        bed_height    = bed_height,
        steps         = steps
    );
}

// --- Spur-N-Geraden (Minitrix) ---

module n_14903(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    n_gerade(
        laenge = 17.2, starthoehe = starthoehe, startsteigung = startsteigung,
        endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
        w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
    );
}

module n_14904(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    n_gerade(
        laenge = 104.2, starthoehe = starthoehe, startsteigung = startsteigung,
        endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
        w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
    );
}

module n_14905(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    n_gerade(
        laenge = 76.3, starthoehe = starthoehe, startsteigung = startsteigung,
        endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
        w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
    );
}

module n_14906(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    n_gerade(
        laenge = 54.2, starthoehe = starthoehe, startsteigung = startsteigung,
        endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
        w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
    );
}


module n_14907(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    n_gerade(
        laenge = 50.0, starthoehe = starthoehe, startsteigung = startsteigung,
        endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
        w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
    );
}

module n_14908(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    n_gerade(
        laenge = 27.9, starthoehe = starthoehe, startsteigung = startsteigung,
        endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
        w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
    );
}

// --- Modul n_bogen(): Startwinkel = 0, boolesche Steigungs-Flags & extra-Overlap ---

module n_bogen(
    radius,
    winkel,
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    sgn       = (winkel >= 0) ? 1 : -1;
    ang_start = -sgn * extra;
    ang_end   = winkel + sgn * extra;
    total_ang = ang_end - ang_start;

    arc_len   = radius * abs(winkel) * PI / 180.0;
    avg_slope = (arc_len > 0) ? ((endhoehe - starthoehe) / arc_len) : 0.0;
    m0        = startsteigung ? avg_slope : 0.0;
    m1        = endsteigung   ? avg_slope : 0.0;

    rib = w_bottom / 2;
    rit = w_top / 2;
    rob = w_bottom / 2;
    rot = w_top / 2;

    points = [
        for (i = [0 : steps])
            let(
                v   = i / steps,
                ang = ang_start + v * total_ang,
                u   = (winkel != 0) ? (ang / winkel) : v,
                zt  = z_profile(u, arc_len, starthoehe, endhoehe, m0, m1),
                zb  = zt - bed_height
            )
            each [
                arc_pt(radius - rit, ang, zt),
                arc_pt(radius + rot, ang, zt),
                arc_pt(radius + rob, ang, zb),
                arc_pt(radius - rib, ang, zb)
            ]
    ];

    cw = total_ang < 0;

    side_faces = [
        for (i = [0 : steps - 1])
            let(
                a  = i * 4,
                b  = (i + 1) * 4,
                q0 = cw ? [a + 0, a + 1, b + 1, b + 0] : [a + 0, b + 0, b + 1, a + 1],
                q1 = cw ? [a + 1, a + 2, b + 2, b + 1] : [a + 1, b + 1, b + 2, a + 2],
                q2 = cw ? [a + 2, a + 3, b + 3, b + 2] : [a + 2, b + 2, b + 3, a + 3],
                q3 = cw ? [a + 3, a + 0, b + 0, b + 3] : [a + 3, b + 3, b + 0, a + 0]
            )
            each [
                [q0[0], q0[1], q0[2]], [q0[0], q0[2], q0[3]],
                [q1[0], q1[1], q1[2]], [q1[0], q1[2], q1[3]],
                [q2[0], q2[1], q2[2]], [q2[0], q2[2], q2[3]],
                [q3[0], q3[1], q3[2]], [q3[0], q3[2], q3[3]]
            ]
    ];

    last = steps * 4;
    sc   = cw ? [0, 3, 2, 1] : [0, 1, 2, 3];
    ec   = cw ? [last + 1, last + 2, last + 3, last + 0] : [last + 1, last + 0, last + 3, last + 2];

    faces = concat(
        side_faces,
        [
            [sc[0], sc[1], sc[2]], [sc[0], sc[2], sc[3]],
            [ec[0], ec[1], ec[2]], [ec[0], ec[2], ec[3]]
        ]
    );
    
    polyhedron(points = points, faces = faces, convexity = 10);
}

// --- Spur-N-Bögen (Minitrix) ---


module n_14916_r1_6(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    translate([-194.6,0,0])
    n_bogen(
        radius = 194.6, winkel = 6.0, starthoehe = starthoehe,
        startsteigung = startsteigung, endhoehe = endhoehe, endsteigung = endsteigung,
        extra = extra, w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
    );
}


// Minitrix 14914: R1 = 194.6 mm, 24° (neu ergänzt)
module n_14914_r1_24(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    translate([-194.6,0,0])
    n_bogen(
        radius = 194.6, winkel = 24.0, starthoehe = starthoehe,
        startsteigung = startsteigung, endhoehe = endhoehe, endsteigung = endsteigung,
        extra = extra, w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
    );
}

// Minitrix 14912: R1 = 194.6 mm, 30°
module n_14912_r1_30(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    translate([-194.6,0,0])
    n_bogen(
        radius = 194.6, winkel = 30.0, starthoehe = starthoehe,
        startsteigung = startsteigung, endhoehe = endhoehe, endsteigung = endsteigung,
        extra = extra, w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
    );
}

// Minitrix 14924: R2 = 228.2 mm, 24° (neu ergänzt)
module n_14924_r2_24(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    translate([-228.2,0,0])
    n_bogen(
        radius = 228.2, winkel = 24.0, starthoehe = starthoehe,
        startsteigung = startsteigung, endhoehe = endhoehe, endsteigung = endsteigung,
        extra = extra, w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
    );
}

// Minitrix 14922: R2 = 228.2 mm, 30°
module n_14922_r2_30(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    translate([-228.2,0,0])
    n_bogen(
        radius = 228.2, winkel = 30.0, starthoehe = starthoehe,
        startsteigung = startsteigung, endhoehe = endhoehe, endsteigung = endsteigung,
        extra = extra, w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
    );
}

// Minitrix 14926: R2 = 228.2 mm, 6°
module n_14926_r2_6(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    translate([-228.2,0,0])
    n_bogen(
        radius = 228.2, winkel = 6.0, starthoehe = starthoehe,
        startsteigung = startsteigung, endhoehe = endhoehe, endsteigung = endsteigung,
        extra = extra, w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
    );
}

// =========================================================================
// --- Weichen als union() bestehender Module ---
// =========================================================================

// Minitrix 14961: Links-Weiche R1 24° (Gerade 104.2 mm + Bogen R1 24°)
module n_14961(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    R1 = 194.6;
    union() {
        n_14904(
            starthoehe = starthoehe, startsteigung = startsteigung,
            endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
            w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
        );
            n_14914_r1_24(
                starthoehe = starthoehe, startsteigung = startsteigung,
                endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
                w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
            );
    }
}

// Minitrix 14963: Rechts-Weiche R1 24° (gespiegelt über X-Achse)
module n_14963(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    union() {
        mirror([1, 0, 0])
            n_14961(
                starthoehe = starthoehe, startsteigung = startsteigung,
                endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
                w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
            );
    }
}

// Minitrix 14966: Bogenweiche links R1/R2 42°
module n_14966(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    R1 = 194.6;
    R2 = 228.2;
    union() {
        // Innenbogen R1 über 42°
        translate([-R1, 0, 0])
            n_bogen(
                radius = R1, winkel = 42.0,
                starthoehe = starthoehe, startsteigung = startsteigung,
                endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
                w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
            );
        // Außenbogen R2 über 42°
        translate([-R2, 0, 0])
            n_bogen(
                radius = R2, winkel = 42.0,
                starthoehe = starthoehe, startsteigung = startsteigung,
                endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
                w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
            );
    }
}

// Minitrix 14967: Bogenweiche rechts R1/R2 42° (gespiegelt über X-Achse)
module n_14967(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    union() {
        mirror([1, 0, 0])
            n_14966(
                starthoehe = starthoehe, startsteigung = startsteigung,
                endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
                w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
            );
    }
}

// Minitrix 14961 + 14926: Links-Weiche R1 24° mit angehängtem R2 6°-Bogen am Abzweig
module n_14961_14916(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    R1      = 194.6;
    abz_ang = 24.0;
    x_end   = R1 * (cos(abz_ang) - 1);
    y_end   = R1 * sin(abz_ang);

    union() {
        n_14961(
            starthoehe = starthoehe, startsteigung = startsteigung,
            endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
            w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
        );
        translate([x_end, y_end, 0])
            rotate([0, 0, abz_ang])
                n_14916_r1_6(
                    starthoehe = starthoehe, startsteigung = startsteigung,
                    endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
                    w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
                );
    }
}

// Minitrix 14963 + 14926: Rechts-Weiche R1 24° mit angehängtem R2 6°-Bogen (gespiegelt)
module n_14963_14916(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    mirror([1, 0, 0])
        n_14961_14916(
            starthoehe = starthoehe, startsteigung = startsteigung,
            endhoehe = endhoehe, endsteigung = endsteigung, extra = extra,
            w_top = w_top, w_bottom = w_bottom, bed_height = bed_height, steps = steps
        );
}


module n_r1_60(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    R1 = 194.6;
    dh = endhoehe - starthoehe;
    h1 = starthoehe + dh / 2.0;

    union() {
        // Segment 1 (0°..30°)
        n_14912_r1_30(
            starthoehe    = starthoehe,
            startsteigung = startsteigung,
            endhoehe      = h1,
            endsteigung   = true,
            extra         = extra,
            w_top         = w_top,
            w_bottom      = w_bottom,
            bed_height    = bed_height,
            steps         = steps
        );

        // Segment 2 (30°..60°)
        translate([R1 * (cos(30) - 1), R1 * sin(30), 0])
            rotate([0, 0, 30])
                n_14912_r1_30(
                    starthoehe    = h1,
                    startsteigung = true,
                    endhoehe      = endhoehe,
                    endsteigung   = endsteigung,
                    extra         = extra,
                    w_top         = w_top,
                    w_bottom      = w_bottom,
                    bed_height    = bed_height,
                    steps         = steps
                );
    }
}



// Dreiersatz R1 (3x 30° = 90°) auf Basis von n_14912_r1_30()
module n_r1_90(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    R1 = 194.6;
    dh = endhoehe - starthoehe;
    h1 = starthoehe + dh / 3.0;
    h2 = starthoehe + 2.0 * dh / 3.0;

    union() {
        // Segment 1 (0°..30°)
        n_14912_r1_30(
            starthoehe    = starthoehe,
            startsteigung = startsteigung,
            endhoehe      = h1,
            endsteigung   = true,
            extra         = extra,
            w_top         = w_top,
            w_bottom      = w_bottom,
            bed_height    = bed_height,
            steps         = steps
        );

        // Segment 2 (30°..60°)
        translate([R1 * (cos(30) - 1), R1 * sin(30), 0])
            rotate([0, 0, 30])
                n_14912_r1_30(
                    starthoehe    = h1,
                    startsteigung = true,
                    endhoehe      = h2,
                    endsteigung   = true,
                    extra         = extra,
                    w_top         = w_top,
                    w_bottom      = w_bottom,
                    bed_height    = bed_height,
                    steps         = steps
                );

        // Segment 3 (60°..90°)
        translate([R1 * (cos(60) - 1), R1 * sin(60), 0])
            rotate([0, 0, 60])
                n_14912_r1_30(
                    starthoehe    = h2,
                    startsteigung = true,
                    endhoehe      = endhoehe,
                    endsteigung   = endsteigung,
                    extra         = extra,
                    w_top         = w_top,
                    w_bottom      = w_bottom,
                    bed_height    = bed_height,
                    steps         = steps
                );
    }
}


module n_r1_120(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    R1 = 194.6;
    dh = endhoehe - starthoehe;
    h1 = starthoehe + dh / 4.0;
    h2 = starthoehe + 2.0 * dh / 4.0;
    h3 = starthoehe + 3.0 * dh / 4.0;

    union() {
        // Segment 1 (0°..30°)
        n_14912_r1_30(
            starthoehe    = starthoehe,
            startsteigung = startsteigung,
            endhoehe      = h1,
            endsteigung   = true,
            extra         = extra,
            w_top         = w_top,
            w_bottom      = w_bottom,
            bed_height    = bed_height,
            steps         = steps
        );

        // Segment 2 (30°..60°)
        translate([R1 * (cos(30) - 1), R1 * sin(30), 0])
            rotate([0, 0, 30])
                n_14912_r1_30(
                    starthoehe    = h1,
                    startsteigung = true,
                    endhoehe      = h2,
                    endsteigung   = true,
                    extra         = extra,
                    w_top         = w_top,
                    w_bottom      = w_bottom,
                    bed_height    = bed_height,
                    steps         = steps
                );

        // Segment 3 (60°..90°)
        translate([R1 * (cos(60) - 1), R1 * sin(60), 0])
            rotate([0, 0, 60])
                n_14912_r1_30(
                    starthoehe    = h2,
                    startsteigung = true,
                    endhoehe      = h3,
                    endsteigung   = true,
                    extra         = extra,
                    w_top         = w_top,
                    w_bottom      = w_bottom,
                    bed_height    = bed_height,
                    steps         = steps
                );

        // Segment 4 (90°..120°)
        translate([R1 * (cos(90) - 1), R1 * sin(90), 0])
            rotate([0, 0, 90])
                n_14912_r1_30(
                    starthoehe    = h3,
                    startsteigung = true,
                    endhoehe      = endhoehe,
                    endsteigung   = endsteigung,
                    extra         = extra,
                    w_top         = w_top,
                    w_bottom      = w_bottom,
                    bed_height    = bed_height,
                    steps         = steps
                );
    }
}

// Dreiersatz R2 (3x 30° = 90°) auf Basis von n_14922_r2_30()
module n_r2_90(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    R2 = 228.2;
    dh = endhoehe - starthoehe;
    h1 = starthoehe + dh / 3.0;
    h2 = starthoehe + 2.0 * dh / 3.0;

    union() {
        // Segment 1 (0°..30°)
        n_14922_r2_30(
            starthoehe    = starthoehe,
            startsteigung = startsteigung,
            endhoehe      = h1,
            endsteigung   = true,
            extra         = extra,
            w_top         = w_top,
            w_bottom      = w_bottom,
            bed_height    = bed_height,
            steps         = steps
        );

        // Segment 2 (30°..60°)
        translate([R2 * (cos(30) - 1), R2 * sin(30), 0])
            rotate([0, 0, 30])
                n_14922_r2_30(
                    starthoehe    = h1,
                    startsteigung = true,
                    endhoehe      = h2,
                    endsteigung   = true,
                    extra         = extra,
                    w_top         = w_top,
                    w_bottom      = w_bottom,
                    bed_height    = bed_height,
                    steps         = steps
                );

        // Segment 3 (60°..90°)
        translate([R2 * (cos(60) - 1), R2 * sin(60), 0])
            rotate([0, 0, 60])
                n_14922_r2_30(
                    starthoehe    = h2,
                    startsteigung = true,
                    endhoehe      = endhoehe,
                    endsteigung   = endsteigung,
                    extra         = extra,
                    w_top         = w_top,
                    w_bottom      = w_bottom,
                    bed_height    = bed_height,
                    steps         = steps
                );
    }
}


// Minitrix 14967 + 14926 + 14966:
// Ursprung (0, 0) = Ende des engeren Radius R1 von n_14966
// Ende von n_14926_r2_6 -> Start von n_14966
// Start von n_14967 -> Start von n_14926_r2_6 (mit 180 + rot_14926 = 174°)
module n_14967_14926_14966(
    hoehe      = 0.0,
    extra      = default_extra,
    w_top      = default_w_top,
    w_bottom   = default_w_bottom,
    bed_height = default_bed_height,
    steps      = default_steps
) {
    R1 = 194.6;
    R2 = 228.2;

    ang_14966_r1 = 42.0;
    ang_14926    = 6.0;

    // Ende des R1-Bogens von n_14966 (relativ zum Start von n_14966)
    p_14966_r1_end_x = R1 * (cos(ang_14966_r1) - 1);
    p_14966_r1_end_y = R1 * sin(ang_14966_r1);

    // Translation für n_14966, sodass dessen R1-Ende bei (0, 0) liegt
    t_14966_x = -p_14966_r1_end_x;
    t_14966_y = -p_14966_r1_end_y;

    // Start von n_14966 im Zielkoordinatensystem
    p_14966_start_x = t_14966_x;
    p_14966_start_y = t_14966_y;

    // Ende von n_14926_r2_6 (relativ zum eigenen Start bei (0, 0))
    p_14926_end_x = R2 * (cos(ang_14926) - 1);
    p_14926_end_y = R2 * sin(ang_14926);

    // Drehung von n_14926_r2_6 (-6°), damit sein Ende tangential an n_14966 anschließt
    rot_14926 = -ang_14926;
    p_14926_end_rot_x = p_14926_end_x * cos(rot_14926) - p_14926_end_y * sin(rot_14926);
    p_14926_end_rot_y = p_14926_end_x * sin(rot_14926) + p_14926_end_y * cos(rot_14926);

    // Translation für n_14926_r2_6, sodass sein Ende am Start von n_14966 liegt
    t_14926_x = p_14966_start_x - p_14926_end_rot_x;
    t_14926_y = p_14966_start_y - p_14926_end_rot_y;

    // Gegenrichtung inklusive Drehung von n_14926_r2_6 (180 - 6 = 174°)
    rot_14967 = 180.0 + rot_14926;

    rotate([0,0,-42.5]) // kleine korrektur mit 0.5 grad, so dass der kreis zusammenpasst
    union() {
        // 1. n_14966: R1-Ende liegt bei (0, 0)
        translate([t_14966_x, t_14966_y, 0])
            n_14966(
                starthoehe = hoehe, startsteigung = true,
                endhoehe   = hoehe, endsteigung   = true,
                extra = extra, w_top = w_top, w_bottom = w_bottom,
                bed_height = bed_height, steps = steps
            );

        // 2. n_14926_r2_6: Ende liegt am Start von n_14966
        translate([t_14926_x, t_14926_y, 0])
            rotate([0, 0, rot_14926])
                n_14926_r2_6(
                    starthoehe = hoehe, startsteigung = true,
                    endhoehe   = hoehe, endsteigung   = true,
                    extra = extra, w_top = w_top, w_bottom = w_bottom,
                    bed_height = bed_height, steps = steps
                );

        // 3. n_14967: Start liegt am Start von n_14926_r2_6, gedreht um (180 - 6)°
        translate([t_14926_x, t_14926_y, 0])
            rotate([0, 0, rot_14967])
                n_14967(
                    starthoehe = hoehe, startsteigung = true,
                    endhoehe   = hoehe, endsteigung   = true,
                    extra = extra, w_top = w_top, w_bottom = w_bottom,
                    bed_height = bed_height, steps = steps
                );
    }
}



// Dreiviertelkreis R1 (3x 90° = 270°) auf Basis von n_r1_90()
module n_r1_270(
    starthoehe    = 0.0,
    startsteigung = true,
    endhoehe      = 0.0,
    endsteigung   = true,
    extra         = default_extra,
    w_top         = default_w_top,
    w_bottom      = default_w_bottom,
    bed_height    = default_bed_height,
    steps         = default_steps
) {
    R1 = 194.6;
    dh = endhoehe - starthoehe;
    h1 = starthoehe + dh / 3.0;
    h2 = starthoehe + 2.0 * dh / 3.0;

    union() {
        // 1. Viertelkreis (0°..90°): Start im Koordinatenursprung (0, 0)
        n_r1_90(
            starthoehe    = starthoehe,
            startsteigung = startsteigung,
            endhoehe      = h1,
            endsteigung   = true,
            extra         = extra,
            w_top         = w_top,
            w_bottom      = w_bottom,
            bed_height    = bed_height,
            steps         = steps
        );

        // 2. Viertelkreis (90°..180°): Start am Ende des ersten n_r1_90()
        translate([-R1, R1, 0])
            rotate([0, 0, 90])
                n_r1_90(
                    starthoehe    = h1,
                    startsteigung = true,
                    endhoehe      = h2,
                    endsteigung   = true,
                    extra         = extra,
                    w_top         = w_top,
                    w_bottom      = w_bottom,
                    bed_height    = bed_height,
                    steps         = steps
                );

        // 3. Viertelkreis (180°..270°): Start am Ende des zweiten n_r1_90()
        translate([-2 * R1, 0, 0])
            rotate([0, 0, 180])
                n_r1_90(
                    starthoehe    = h2,
                    startsteigung = true,
                    endhoehe      = endhoehe,
                    endsteigung   = endsteigung,
                    extra         = extra,
                    w_top         = w_top,
                    w_bottom      = w_bottom,
                    bed_height    = bed_height,
                    steps         = steps
                );
    }
}



// =========================================================================
// --- Beispiele für alle n_xyz()-Module ---
// =========================================================================

/*

// Geraden
translate([0,    0, 0]) n_14903();
translate([50,   0, 0]) n_14904();
translate([100,  0, 0]) n_14907();
translate([150,  0, 0]) n_14908();

// Bögen
translate([200, 0, 0]) n_14912_r1_30();
translate([250, 0, 0]) n_14916_r1_6();
translate([300, 0, 0]) n_14922_r2_30();
translate([350, 0, 0]) n_14926_r2_6();

// Weichen
translate([ 800, 0, 0]) n_14961();
translate([ 900, 0, 0]) n_14963();
translate([1000, 0, 0]) n_14966();
translate([1100, 0, 0]) n_14967();

translate([1200, 0, 0]) n_14961_14916();
translate([1300, 0, 0]) n_14963_14916();


translate([1400, 0, 0]) n_r1_90();
translate([1500, 0, 0]) n_r2_90();
translate([1600, 0, 0]) n_r1_120();


*/

h = 50;


module plan() {
translate([10, 40, 0])

difference()  {
translate([0,0,basement_height])
union() {
translate([289.3,10,0])
//===== innenring =====

union() {
    translate([0, 0, h*3.5/12]) n_14967_14926_14966();
    translate([0, 0, h*3.5/12]) n_r1_270();    // innerster kreis
    // oberer rechter viertelkreis anschluss an die bogen weiche 

  
    translate([8.9, 22.2, 0]) difference() {
            n_r2_90(
            starthoehe    = h*3.5/12,
            startsteigung = true,
            endhoehe      = h*7.2/12,
            endsteigung   = true
          );
          // cutout the upper surface of the connected round track so that the inner ring can proceed. 
          translate([-default_w_top,-5,h*3.5/12])
          rotate([0,0,16.6])
          cube([20, 60, 10]);
    }
    
    
    // unterer linker vierteilkreis anschluss an die bogen weiche
    translate([1550.4-2000, 24.5, 0]) rotate([0,0,180]) n_r2_90(
            starthoehe    = h*0/12,
            startsteigung = false,
            endhoehe      = h*3.5/12,
            endsteigung   = true
    );
    // eigentlich bräuchten wir hier auch den cutout, aber das wird wegen der schräge kompliziert. vielleicht klappt es ja mit einer feile
    

  
    translate([-449.6, 24.5, 0]) n_14904();  // anschluss am linken ende, null-neveau    
    
    translate([-449.6, 24.5+104.2, 0]) // 120 grad bogen am obigen n_14904
        mirror([1,0,0]) n_r1_120(
            starthoehe    = h*0/12,
            startsteigung = false,
            endhoehe      = h*2.8/12,
            endsteigung   = true
   );
   
} // union innenring




translate([20,170,0])
// aussenring
union() {

    difference() {
    union() {
        
        
        //translate([-175-29,-8,43])
        //rotate([0,0,-22])
        //cube([38,68,3]);

        // das gateway hat wohl irgendein problem...
        /*
        translate([-100-20-35,180-120,-5])
        rotate([0,0,55-90])
        gateway_column(
            n                   = 1,       // default_arch_count
            total_height_bricks = 21, // default_height_bricks
            w_bricks            = 2, // default_w_bricks
            l_bricks            = 6, // default_l_bricks
            arch_height         = 9,  // default_arch_height_bricks
            arch_base_z_bricks  = 11,   // default_arch_base_z_bricks
            arch_fn             = default_arch_fn
        );
        */
        
        //===== linke seite mit abzweigung nach rechts in den innenring =====
        
        translate([-194.6, -104.2, h]) n_14963_14916();  // weiche nach rechts
        
        translate([-194.6, -104.2-104.2, h]) 
            n_14904(
            );  // gerade unter der weiche    
        translate([0,-104.2,0])         // fortfuehrung der weiche nach rechts 
        rotate([0,0,-30])
        translate([-194.6,0,0])
        mirror([1,0,0])
        n_r1_60(
                starthoehe    = h*12/12,
                startsteigung = false,
                endhoehe      = h*8/12,
                endsteigung   = true
        
            );                      // ended dann horizontal
            
        translate([0,90.4,0])
        rotate([0,0,-90])  // ursprung von 14907 ist dann links, führt n_r1_60() weiter
        n_14907(
                starthoehe    = h*8/12,
                startsteigung = true,
                endhoehe      = h*7.2/12,
                endsteigung   = true
        );   
        
        //===== oberer halbkreis =====
        translate([0,194.6,0])
        rotate([0,0,90]) {
            translate([0, 0, 0]) n_r1_90(
                        starthoehe    = h*9/12,
                        startsteigung = true,
                        endhoehe      = h*12/12,
                        endsteigung   = true
            );
            translate([0, -17.2, 0])n_14903(
                        starthoehe    = h*8.8/12,
                        startsteigung = true,
                        endhoehe      = h*9/12,
                        endsteigung   = true
            );
            translate([0, -17.2-104.2, 0]) n_14904(
                        starthoehe    = h*8/12,
                        startsteigung = true,
                        endhoehe      = h*8.8/12,
                        endsteigung   = true
            );
            translate([0, -17.2-104.2, 0]) mirror([0,1,0]) n_r1_90(
                        starthoehe    = h*8/12,
                        startsteigung = true,
                        endhoehe      = h*5/12,
                        endsteigung   = false
            );
        }
        
        //===== unterer halbkreis =====
        translate([0,-104.2-104.2,0])
        mirror([0,1,0])
        translate([0,194.6,0])
        rotate([0,0,90]) {
            translate([0, 0, 0]) n_r1_90(
                        starthoehe    = h*9/12,
                        startsteigung = true,
                        endhoehe      = h*12/12,
                        endsteigung   = false
            );
            translate([0, -17.2, 0])n_14903(
                        starthoehe    = h*8.8/12,
                        startsteigung = true,
                        endhoehe      = h*9/12,
                        endsteigung   = true
            );
            translate([0, -17.2-104.2, 0]) n_14904(
                        starthoehe    = h*8/12,
                        startsteigung = true,
                        endhoehe      = h*8.8/12,
                        endsteigung   = true
            );
            translate([0, -17.2-104.2, 0]) mirror([0,1,0]) n_r1_90(
                        starthoehe    = h*8/12,
                        startsteigung = true,
                        endhoehe      = h*5/12,
                        endsteigung   = false
            );
        }    
    }
    
        for( i =[0:4] ) {
            translate([-190-6,-186+i*41,0.01])
            rotate([0,0,90])
            door(depth=40, width = 30, height=27);
        }
    
        translate([-179, 10, -0.01])
        rotate([0,0,180])
        doorway(length=230);
        
        translate([-179, 10, -0.01])
        rotate([0,0,-27])
        doorway(width=32, height=25, length=30);
    
    }


    //===== rechte seite mit weiche =====
    translate([17.2+104.2+194.6, -104.2, h*5/12]) 
        n_14961_14916();  // weiche nach links
    translate([17.2+104.2+194.6, -104.2-104.2, h*5/12]) n_14904(
    );  // gerade unter der weiche
    
    translate([290,-7,0])       // fortführung der linksweiche
    rotate([0,0,30])
    n_14908(
                    starthoehe    = h*5/12,
                    startsteigung = false,
                    endhoehe      = h*4.8/12,
                    endsteigung   = true
    );
    
    translate([107.6,-80.2,0])      // fortführung der gerade nach der linksweiche
    rotate([0,0,30])
    translate([194.6,0,0])       
    n_14912_r1_30(
                    starthoehe    = h*4.8/12,
                    startsteigung = true,
                    endhoehe      = h*3.8/12,
                    endsteigung   = true
    );
    
    translate([204.2,88.6,0]) // verbindung zwischen innen und aussen ring
    rotate([0,0,62.2])      // passt nicht 100% eigentlich haetten es 60 grad sein sollen
    n_14904(extra=2,
        starthoehe    = h*3.8/12,
        startsteigung = true,
        endhoehe      = h*2.8/12,
        endsteigung   = true
    );       // auch die laenge passt nicht 100%

    
}

}  // overall union

// die gleise stehen unten ueber, mit dem cube unten, werden die gleise unten abgeschnittten.
// eigentlich gar nicht notwendig, weil das beim bilden der puzzleteile nochmal passiert.
translate([0,0,-100])
cube([1000,1000,200], center=true);

for( i =[0:1] ) {
  translate([0,i*(basement_height*2.3+10)+22,0])
  rotate([0,90,0])
  cylinder(r = basement_height-3, h=1000, center=true);
}

  for( i =[0:1] ) {
    translate([i*(basement_height*2.3+10)+37,0,0])
    rotate([90,0,0])
    cylinder(r = basement_height-3, h=1000, center=true);
  }

  // top right
  translate([0,-20,0])
  rotate([90,0,-45])
  translate([0,0,-430])
  cylinder(r = basement_height-3, h=200, center=true);

  translate([0,-20,0])
  rotate([90,0,-32])
  translate([0,0,-500])
  cylinder(r = basement_height-3, h=200, center=true);

  translate([-50,200,0])
  rotate([90,0,55])
  translate([0,0,-110])
  cylinder(r = basement_height-3, h=200, center=true);


  translate([-30,270,0])
  rotate([90,0,35])
  translate([0,0,-100])
  cylinder(r = basement_height-3, h=200, center=true);


  // bottom left
  rotate([90,0,-43])
  translate([0,0,120])
  cylinder(r = basement_height-3, h=200, center=true);

  // bottom left
  translate([0,-70,0])
  rotate([90,0,-22])
  translate([0,0,220])
  cylinder(r = basement_height-3, h=200, center=true);

  /*
  translate([0,-70,basement_height+6])
  rotate([90,0,-41])
  translate([0,0,220])
  cylinder(r = basement_height-3, h=200, center=true);
  */

}  // difference


/*
  translate([0,200,0])
  rotate([90,0,45])
  translate([0,0,-150])
  cylinder(r = basement_height-3, h=200, center=true);

  translate([0,270,0])
  rotate([90,0,25])
  translate([0,0,-160])
  cylinder(r = basement_height-3, h=200, center=true);
*/
} // module plan
  


//=====================================================================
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

module puzzle_cutout(height=20, offset=0) {
        hull() {
            translate([offset,-2,tile_height+height])
            sphere(r=2);
            translate([0,0,tile_height-0.01])
                linear_extrude(height = 1)
                puzzle_tab_2d(clearance);
        }
        translate([0,0,-0.1])
        linear_extrude(height = tile_height+0.2)
        puzzle_tab_2d(clearance);
}

module cutout_leftx(height=20, offset=0) {
    mid_y = tile_length / 2;
        translate([0, mid_y, 0])
            rotate([0, 0, -90])
              puzzle_cutout(height=height, offset=offset);
}

module cutout_downx(height=20, offset=0) {
    mid_x = tile_width / 2;
        translate([mid_x, 0, 0])
          puzzle_cutout(height=height, offset=offset);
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

  module cmirror(vec=[0,1,0]) {
    children();
    mirror(vec) 
    children();
}

module frame_screw_cutout() {
  translate([tile_width/2,tile_length/2,0])
  cmirror([1,0,0])
  cmirror([0,1,0])
  cmirror([-tile_length*1.2, tile_width,0])
  translate([0,-frame_width*1.15,0])
  translate([tile_width/2-frame_width/2,tile_length/2-frame_width/2,0])
  union() {
    translate([0,0,tile_height-2.4])
    cylinder(d1=3, d2=6, h=5.01);
    translate([0,0,-0.01])
    cylinder(d=3.4, h=tile_height+0.02);
    }
}

module tile_top_left() {
  difference() {
    linear_extrude(height = tile_height)
        base_tile_2d([0, -1, 1, 0]);
    frame_screw_cutout();
  }
}

module tile_top_mid() {
  difference() {
    linear_extrude(height = tile_height)
        base_tile_2d([0, -1, 1, -1]);
    frame_screw_cutout();
  }
}

module tile_top_right() {
  difference() {
    linear_extrude(height = tile_height)
        base_tile_2d([0, -1, 0, -1]);
    frame_screw_cutout();
  }
}

module tile_mid_left() {
  difference() {
    linear_extrude(height = tile_height)
        base_tile_2d([1, -1, 1, 0]);
    frame_screw_cutout();
  }
}

module tile_mid_mid() {
  difference() {
    linear_extrude(height = tile_height)
        base_tile_2d([1, -1, 1, -1]);
    frame_screw_cutout();
  }
}

module tile_mid_right() {
  difference() {
    linear_extrude(height = tile_height)
        base_tile_2d([1, -1, 0, -1]);
    frame_screw_cutout();
  }
}


module tile_bottom_left() {
  difference() {
    linear_extrude(height = tile_height)
        base_tile_2d([1, 0, 1, 0]);
    frame_screw_cutout();
  }
}

module tile_bottom_mid() {
  difference() {
    linear_extrude(height = tile_height)
        base_tile_2d([1, 0, 1, -1]);
    frame_screw_cutout();
  }
}

module tile_bottom_right() {
  difference() {
    linear_extrude(height = tile_height)
        base_tile_2d([1, 0, 0, -1]);
    frame_screw_cutout();
  }
}

// ------------------------------------------
// 3x3 Grid Assembly with Printer Gap
// ------------------------------------------
/*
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
*/
//puzzle_3x3();

//cutout_left();
//cutout_down();

module plan_tile()
{
    cube([tile_width, tile_length, 100]);
}


module plan_top_left() {    
    difference() {
        intersection() {
            translate([-tile_width,tile_length,-0.1])
            plan_tile();
            plan();
        }
    }
    translate([-tile_width,tile_length,0])
    tile_top_left();
    
}


module plan_top_mid() {    
    difference() {
        intersection() {
            translate([0,tile_length,-0.1])
            plan_tile();
            plan();
        }
        translate([0,tile_length,-0.01])
        //linear_extrude(height = tile_height+0.2)
        //cutout_left();
        cutout_leftx(height=18, offset=0);
    }
    translate([0,tile_length,0])
    tile_top_mid();
}

module plan_top_right() {
    difference() {
        intersection() {
            translate([tile_width,tile_length,-0.1])
            plan_tile();
            plan(); 
        }
        translate([tile_width,tile_length,-0.01])
        cutout_leftx(height=14, offset=3);

        translate([tile_width,tile_length,-0.01])
        cutout_downx(height=18, offset=8);
    }
    translate([tile_width,tile_length,0])
    tile_top_right();
}


module plan_mid_left() {    
    difference() {
        intersection() {
            translate([-tile_width,0,-0.1])
            plan_tile();
            plan();
        }
        translate([-tile_width,0,-0.01])
        cutout_downx(height=12, offset=-5);
   }
    translate([-tile_width,0,0])
    tile_mid_left();
}


module plan_mid_mid() {    
    difference() {
        intersection() {
            translate([0,0,-0.1])
            plan_tile();
            plan();
        }
    }
    translate([0,0,0])
    tile_mid_mid();
}

module plan_mid_right() {
    difference() {
        intersection() {
            translate([tile_width,0,-0.1])
            plan_tile();
            plan(); 
        }
        translate([tile_width,0,-0.01])
        cutout_downx();

    }
    translate([tile_width,0,0])
    tile_mid_right();
}


module plan_bottom_left() {    
    difference() {
        intersection() {
            translate([-tile_width,-tile_length,-0.1])
            plan_tile();
            plan();
        }
    }
    translate([-tile_width,-tile_length,0])
    tile_bottom_left();
}


module plan_bottom_mid() {    
    difference() {
        intersection() {
            translate([0,-tile_length,-0.1])
            plan_tile();
            plan();
        }
        translate([0,-tile_length,-0.01])
        cutout_leftx(height=14, offset=-6);
    }
    translate([0,-tile_length,0])
    tile_bottom_mid();
}

module plan_bottom_right() {
    difference() {
        intersection() {
            translate([tile_width,-tile_length,-0.1])
            plan_tile();
            plan(); 
        }
        translate([tile_width,-tile_length,-0.1])
        cutout_leftx(height=18, offset=0);

    }
    translate([tile_width,-tile_length,0])
    tile_bottom_right();
}




//plan();

/*
plan_top_left();
plan_top_mid();
plan_top_right();

plan_mid_left();
plan_mid_mid();
plan_mid_right();

plan_bottom_left();
plan_bottom_mid();
plan_bottom_right();
*/