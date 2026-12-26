This Repository contains GNU: `Bison`, `Flex` and `C` Code, which defines a NC Interpreter: <br>
`generate_track_list.exe`, that reads a NC code file and outputs a `track_list.csv` file. <br>
# The header of **`track_list.csv`**:
- `Track_id`                            Track index
-  `T_start_x`,`T_start_y`,`T_start_z`, Track start 3D Point
-  `T_end_x`, `T_end_y`, `T_end_z`,     Track end 3D Point
-  `B`, `C`,                            Pitch and Yaw of the printing table
- `laser_power`                         Set via PUIS_LASER
- `laser_status`                        Set via LASER_ON LASER_OFF
- `machine_speed`                       Set via VIT_TIR or F
- `G_code`                              Set via G

# Track Definition:
The M400 NC programs often use `LASER_ON` and `LASER_OFF` commands.<br>
We then define a track to be the span of 3D points, while the laser is active.<br>
For that case select `tracks_def_by = 1;`, see below.<br>
*NOTE*: We could set the type of tracks_def_by to enum, and have valuations: `LASER`, `ATTRS`, `COORD_LINES`, or define the enum valuations as Constants, with values 0, 1, 2 <br>

`Tracks_def_by`*_coord_lines*
should be equal to using 
`Tracks_def_by`*_attrs*
with `attrs_bitmap=7;`
`Tracks_def_by`*_attrs* checks if an attribute which got selected through the attrs_bitmap,
received a new value.
<br>
The NC Interpreter is designed around the dialect of the AddUp M400 machine. <br>
The following Sinumerik manual seems to describe that dialect: <br>
https://cache.industry.siemens.com/dl/files/354/109779354/att_1019648/v1/MC_ncprogramming_progr_man_0220_de-DE.pdf <br>

# Guide to using the project
1. Put `interpreter.cconf` into the same folder as `generate_track_list.exe` and `3d_track_visualizer.exe`.
2. **Set the desired values** for the vars in **`interpreter.cconf`**:
   - **`debug_prints`** — Enables token identification prints and jump-info prints, when set to 1.
   - **`print_strs`** — Puts strings of the NC Code, which are denoted by these quotation marks: "A valid String!", when set to 1, on stdout.
   - **`hmhis_to_stdout`** — Enables hashmap (memory of variables) snapshot printing to stdout, for every NC code line, when set to 1.
   - **`hmhis_to_file`** — Enables hashmap (memory of variables) snapshot printing to hmhis.json file, for every NC code line, when set to 1
   - **`tracks_def_by`** — coord_lines, if set to 0, which uses track_mid_len.
tracks_def_by=LASER, if set to 1. tracks_def_by=ATTRS, if set to 2, which is identical to track_def_by=COORD_LINES,if attrs_bitmap=7. 
   - **`track_mid_len`** — Defines how many coord-lines to ignore, between track start- A, and end-point B, when using `tracks_def_by_laser=0`.
   - **`nc_file`** — Sets the path of the NC code file. 'mpf_file' is the deprecated name for 'nc_file'.
   - **`track_list_csv`** — Sets the path of the `track_list.csv` output file.
   - **`hmhis_json`** — When hmhis_to_file=1, then it sets the path of the strfloat Hashmap Snapshot History (Trace) writing target.
   - **`track_accel_margin`** — Section-length from the end and start of a track, where the CNC machine (de-/)accelerates. WIP!

   - **`tracks_def_by = 2`** 0->coord_lines,1->laser,2->attrs 

   - **`attrs_bitmap = 255`** Bitmap for tracks_def_by_attrs mode, with following mapping: <br>
<t>        1->XYZ <br>
<t>        2->B <br>
<t>        4->C <br>
<t>        8->Machine_Speed <br>
<t>        16->Laser_Power <br>
<t>        32->Laser_Status <br>
<t>        64->G_Code <br>
<t>        128-> [Unmapped] <br>
# Set desired values in `plot.cconf` for:
   - **`tracks_to_plot`** — Sets the path of the `track_list.csv`, which then will be read by the `3d_track_visualizer.exe`.
   - **`horizontal_radius`** — The floating point value of the horizontal radius spanning the elliptical cylinder, track abstraction.
   - **`vertical_radius`** — The floating point value of the horizontal radius spanning the elliptical cylinder, track abstraction.
   - **`debug_prints`** - Set to 0 (False) normally, set to 1, if your trying to fix the code.

3. **Start the `generate_track_list.exe`** in a terminal.
   Afterwards, `track_list.csv` should appear at the path, specified through the `track_list_csv` var.

4. **Start `3d_track_visualizer.exe`** — This should open a window, with a 3D model of the tracks,
   which are drawn as cylinders, with an elliptical base.  
   **Exploring the 3D space:** **WASD** keys for XZ-Plane traversal,
   **Space** and **C** for Y-Axis as-/descend, hold down **left mouse button**, to pan around. **+** and **-** to control the ambient light intensity.

# Version-Features of **`generate_track_list.exe`**:
- **`0.1`** Saving X,Y,Z and (R) variables to Hashmap. Boolean expressions & arithmetic expressions, can used in assignments of variables.
- **`0.2`** IF COND THEN BODY ENDIF Block. GOTOB jump command.
- **`0.3`** A,B,C work-plain rotation & GOTOF, GOTO and REPEAT.
- **`0.3.8.2`** Include CALL's, which execute specified NC files.
- **`0.3.9.3`** `SEP`arator free grammar. i.e. flex is ignoring them.
  <t>Linebreaks are still used, since our track_def_by`COORD_LINES`/`ATTRS` logic, is linewise.
- **`0.4.1.0`** `REPEAT START_LABEL END_LABEL P=<iter_num>`, and fixed REPEAT bug
- **`0.6`** Complex user-variable types and functions.

# Version-Features of **`3d_track_visualizer.exe`**:
- **`0.1`** Basic WASD and LMB Paning, which moves the world, instead of the camera. Which is troublesome, when viewing detail, distant from the origin.  
- **`0.3.7`** First-Person camera control, enriched with as-/descend, using **SPACE** and **c**, respectivly.
- **`0.3.7.5`** Less choppy movement. Move faster while holding **SHIFT**. 
- **`0.3.7.7`** Added Lighting, with **i**, **j** controlling the ambient light intensity.
- **`0.3.9.4`** Selectivly color tracks depending on their attribute valuations.
- **`0.3.9.5`** Modify `current_TID` with **LEFT_** and **RIGHT_ARROW**. Model only drawn up to `current_TID`. Hold **SHIFT** and, or **CTRL** for increased `rate_of_change`.
- **`0.4.0.0`** Shader, VBO use for increased FPS. Positional and rotational live debug text, in the 3D vis. Target is T_start of Track with `current_TID` 
- **`0.4.0.5`** Compiling Color_Config into an AST, for greatly reduced start-up time.
- **`0.4.1.2`** Receiving uint32 values for current_TID through a stdin pipe.
- **`0.4.1.3`** Sidepanel with debug text and buttons
- **`0.4.1.4`** Orbit Mode. Use sidepanel button to switch between `ORBIT` and `FREECAM` mode. Zoom with `W`/`S`, travel along the oribt circle with `A` / `D`. `SPACE`/`C` for pitch control. Drag `LMB` for Paning/Rotating. The orbit center is the target vertex, i.e. the current_TID track_start. 

# Building **`generate_track_list.exe`** yourself:
Requirements:
- **`bison v3.6+`** (https://gnuwin32.sourceforge.net/packages/bison.htm) or (https://www.gnu.org/software/bison/)
- **`flex`** (https://gnuwin32.sourceforge.net/packages/flex.htm)
- **`gcc`** (https://sourceforge.net/projects/gcc-win64/) or (https://gcc.gnu.org/)
- **`make`** (https://gnuwin32.sourceforge.net/packages/make.htm) (optional, see Makefile commands point 5)


Navigate to **`./src/flex`** and execute **`make`** in a terminal.
Alternativly you can just **execute the commands**, which are specified in the **`./src/flex/Makefile`**.
On Linux, you can run **`./src/build_scripts/linux.sh`** or **`all.sh`**, for also WIN (64/32-bit) binaries.

# Download:
Under the Releases tab you can download the latest binaries / executables, and the corresponding source code, in a ZIP File, if interested. <br>
Download the binaries from Releases, or click here: [![GitHub release (latest by date)](https://img.shields.io/github/v/release/TiloVonDerEsche/nc_geometry)](https://github.com/TiloVonDerEsche/nc_geometry/releases/latest)

# Used by:
https://github.com/CIMTT-Kiel/schmelz-ki <br>
https://github.com/TiloVonDerEsche/Voxel-Meta-Spheres

# Credits:
Variable Hashmap from standalone khashl.h: https://github.com/attractivechaos/khashl
