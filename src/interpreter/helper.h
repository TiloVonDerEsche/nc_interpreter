#include <ctype.h>
#include <math.h>
#include <stdio.h>
#include "khashl.h"
#include "stack/frames.h"

//===========Macros===========//
KHASHL_MAP_INIT(KH_LOCAL,
  strfloat_t, strfloat,
  const char*, float,
  kh_hash_str, kh_eq_str)


//Track Attribute Bitmap:
#define XYZ 1
#define B 2
#define C 4
#define G_CODE 8
#define LASER_STATUS 16
#define LASER_POWER 32
#define MACHINE_SPEED 64

//Debug Bitmap:
//TODO
/*debug_bitmap:
 1 Token printing
 2 Print strings
 4 Comment printing
 8 if clauses
 16  jump -> GOTO, REPEAT, Labels
 32   stack debug
 64   activate label_finder msgs
 128  hashmap after executing file & modifications
*/



//tracks_def_by
#define TDB_COORD_LINES 0
#define TDB_LASER 1
#define TDB_ATTRS 2

//for marked_attrs, sets how many marked_attrs with the same starting letter, can be saved
#define LETTER_BUCKET_SIZE 10 //feeder_speed_2 feeder_speed_3, would go in the 'f' bucket

#define TRUE 1 //normally every int != 0
#define FALSE 0

#define SUCCESS 0
#define FAILURE -1

#define NOMINAL 0
#define NOT_FOUND -1

#define PI 3.14159265358979323846
#define TO_RAD(deg) ((deg) * PI / 180.0)

//===========Structs Typedefs===========//
typedef struct {
  float x;
  float y;
  float z;
} vec3D;

typedef struct {
  int hmhis_to_stdout;
  int hmhis_to_file;
  int save_ncc_points;
  int tracks_def_by;
  int track_mid_len;
  unsigned char attrs_bitmap; //8-Bitmap
  unsigned char debug_bitmap;

  char* marked_attrs[26][LETTER_BUCKET_SIZE];

  //filepaths as strings
  char mpf_file[256];
  char track_list_csv[256];
  char ncc_points_csv[256];
  char marked_attrs_delta_csv[256];
  char hmhis_json[256];
} Config;

//NOTE Why isn't the Track typedef defined here?
//==========Typedefs==========//
typedef unsigned char ubyte;

//===========Extern Vars===========//

extern Config config;
extern ubyte debug_bm;

extern vec3D origin_offset;
extern strfloat_t* h;

extern FILE* hmhis;
extern FILE* tl;
extern FILE* ncc_points;
extern FILE* marked_attrs_delta_file;
extern FILE* yyin;

extern char* marked_attrs[26][LETTER_BUCKET_SIZE];

extern void label_finder(FILE* fp);
extern int yyparse();

//===========Functions===========//
//file functions


FILE* init_file(char* f_path, char* f_header);
void close_hmhis();
//void write_track_line(); //in grammar.y
void modify_tl();
//stack functions
void init_stacks();
//hashmap functions
strfloat_t* init_hashmap();
void print_hashmap(strfloat_t* h, FILE* destination);
//void set_var_incr(char* varname, float fnum);
void set_var(const char* varname, float fnum);
float get_var_val(const char* varname);

//------Math Functions------//
vec3D vec3D_add(vec3D p1, vec3D p2);
vec3D rot_x(vec3D p, float t);
vec3D rot_y(vec3D p, float t);
vec3D rot_z(vec3D p, float t);
vec3D rot_xyz(vec3D p, vec3D abc);
vec3D rot_point(vec3D p); //rots XYZ by ABC, uses get_var_val from hashmap
vec3D abc_point(vec3D p);
vec3D to_world_coords(vec3D local_p);
vec3D net_point();
//------------String Functions--------------//
int is_coord(char c);
char* trim(char* str);
void parse_line(char* line, char** key, char** value);
//------------File Functions-------------------//
int read_config(const char* fpath, Config* config);
int exec(char* fpath);
