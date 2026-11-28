#include "helper.h"

 //---helper.c is the owner of the shared global vars--//
Config config = {0};
ubyte debug_bm = 0;
strfloat_t* h = NULL;

vec3D origin_offset = {0,0,0};

FILE* hmhis = NULL;
FILE* tl = NULL;
FILE* ncc_points = NULL;
FILE* marked_attrs_delta_file = NULL;



char* marked_attrs[26][LETTER_BUCKET_SIZE] = {0};
//===========Functions===========//
//-----file functions-----//
FILE* init_file(char* f_path, char* f_header) {
  printf("Opening: %s in write mode...\n",f_path);
  FILE* fp = fopen(f_path, "w");
  if (fp == NULL) {
      fprintf(stderr, "Error: Could not open %s (in write mode)!\n",f_path);
      exit(-1);
  }

  fprintf(fp,"%s\n",f_header);

  return fp;
}

void close_hmhis() {
  //delete last redundant comma
  fseek(hmhis, -3, SEEK_CUR);
  fprintf(hmhis,"]");
  fclose(hmhis);
}

void modify_tl() {
    FILE *fr = fopen("./data/track_list.csv", "rb");
    FILE *fw = fopen("./data/temp_tl.csv", "w"); // Write to a temporary file

    if (!fw || !fr) return;

    char line[2048];
    size_t tid = 0;
    vec3D t_start = {0}, t_end = {0};
    float puis_laser = 0, vit_tir = 0;

    const char* read_fmt = "%lu , %f , %f , %f , %f , %f , %f , %f , %f";
    //const char* read_fmt = "%lu, %f, %f, %f, %f, %f, %f, %f, %f, %*f, %*f, %*f, %*f, %*f\n";
    //rewind(fr),
    //Header
    fgets(line, sizeof(line), fr);
    fprintf(fw,"%s",line);

    while (fgets(line, sizeof(line), fr)) {
        int found = sscanf(line, read_fmt, &tid,
          &t_start.x, &t_start.y, &t_start.z, &t_end.x, &t_end.y, &t_end.z, &puis_laser, &vit_tir);
          if (found != 9) {
              printf("Line Dropped! Match count: %d\n", found);
              printf("Content: %s\n", line);
              continue;
          }
        //NOTE Currently track_list gets copied, since no modifications are happening
        printf("Writing: %lu, %f, %f, %f, %f, %f, %f, %f, %f\n",
                tid, t_start.x, t_start.y, t_start.z, t_end.x, t_end.y, t_end.z, puis_laser, vit_tir);
        fprintf(fw, "%lu, %f, %f, %f, %f, %f, %f, %f, %f\n",
                tid, t_start.x, t_start.y, t_start.z, t_end.x, t_end.y, t_end.z, puis_laser, vit_tir);
    }

    fclose(fw);
    fclose(fr);
}

//-----hashmap functions-----//
strfloat_t* init_hashmap() {
  khint_t k;
  int absent;
  strfloat_t* h = strfloat_init();

  k = strfloat_put(h, "line", &absent);
  kh_key(h, k) = strdup("line");
  kh_val(h, k) = 0;

  k = strfloat_put(h, "laser_status", &absent);
  kh_key(h, k) = strdup("laser_status");
  kh_val(h, k) = 0;

  return h;
}

//print in JSON object syntax
void print_hashmap(strfloat_t* h, FILE* destination) {
  //Print all variables from hashmap
  khint_t k;
  fprintf(destination,"{");

  kh_foreach(h, k) {
      if (k < kh_end(h)) {  // Check if found (k != end iterator)
          fprintf(destination,"\"%s\":\"%f\",\n", kh_key(h, k), kh_val(h, k));
      }
  }
  //only works if destination is seekable, a pipe f.e. is not
  fseek(destination, -1, SEEK_CUR); //move to pos of last redundant comma
  fprintf(destination,"},\n\n"); //replace last comma
}

//set_var_incr in grammar.y



//------Math Functions------//

vec3D vec3D_add(vec3D p1, vec3D p2) {
  return (vec3D) {
    p1.x + p2.x,
    p1.y + p2.y,
    p1.z + p2.z};
}



vec3D rot_x(vec3D p, float t) {
   float rad = TO_RAD(t);
   float st = sin(rad);
   float ct = cos(rad);
   return (vec3D) {
   p.x,
   p.y * ct - p.z * st,
   p.y * st + p.z * ct
   };
}


vec3D rot_y(vec3D p, float t) {
   float rad = TO_RAD(t);
   float st = sin(rad);
   float ct = cos(rad);
   return (vec3D) {
   p.x * ct + p.z * st,
   p.y,
   -p.x * st + p.z * ct
   };
}


vec3D rot_z(vec3D p, float t) {
   float rad = TO_RAD(t);
   float st = sin(rad);
   float ct = cos(rad);
   return (vec3D) {
   p.x * ct - p.y * st,
   p.x * st + p.y * ct,
   p.z
   };
}

vec3D rot_xyz(vec3D p, vec3D rot) {
   return rot_x(rot_y(rot_z(p,rot.z),rot.y),rot.x); //zyx order
   //return rot_z(rot_y(rot_x(p,rot.x),rot.y),rot.z); //xyz order
}

vec3D rot_point(vec3D p) {
    vec3D rot = {
          get_var_val("ROT_X"),
          get_var_val("ROT_Y"),
          get_var_val("ROT_Z")};
    return rot_xyz(p,rot);
}

vec3D abc_point(vec3D p) {
  vec3D abc = {
        get_var_val("A"),
        get_var_val("B"),
        get_var_val("C")};
  return rot_xyz(p, abc);
}

// [cos(t) -sin(t) 0 a ] [x]
// [sin(t) cos(t) 0  b ] [y]
// [ 0       0    1  0 ] [z]
// [ 0       0    0  1 ] [w]  (w=1)
//only works if machine swivel point is at global origin (0,0,0)
vec3D to_world_coords(vec3D local_p) {
  //rotate with ROT in local space
  local_p = rot_point(local_p);

  vec3D global_p = vec3D_add(local_p, origin_offset);
  //rotate with ABC in global space
  //global_p = abc_point(global_p);
  return global_p;
}

vec3D net_point() {
  vec3D p = {
        get_var_val("X"),
        get_var_val("Y"),
        get_var_val("Z")};
  return to_world_coords(p);
}


//------------String Functions--------------//
void set_var_rot(char c, float val) {
    char rot_coord[6];
    snprintf(rot_coord, sizeof(rot_coord), "ROT_%c", c);
    set_var(rot_coord, val);
}

int is_coord(char c) {
  return (c == 'X' || c == 'Y' || c == 'Z' || c == 'A' || c == 'B' || c == 'C');
}

char* trim(char* str) {
    char* end;
    // Remove leading whitespace and quotes
    while (isspace((unsigned char)*str) || *str == '"') str++;
    if (*str == 0) return str;
    // Remove trailing whitespace, quotes, and semicolon
    end = str + strlen(str) - 1;
    while (str < end && (isspace((unsigned char)*end) || *end == '"' || *end == ';')) end--;
    *(end + 1) = '\0';
    return str;
}

void parse_line(char* line, char** key, char** value) {
    //using '=' as delimiter
    char* eq_pos = strchr(line, '=');
    if (eq_pos == NULL) {
        *key = NULL;
        *value = NULL;
        return;
    }
    *eq_pos = '\0';  // Split the string at '='
    *key = trim(line);
    //inc the char pointer to give trim the str which starts after '='
    *value = trim(eq_pos + 1);
}

//------------File Functions-------------------//

int read_config(const char* fpath, Config* config) {
    printf("Opening %s...\n",fpath);
    FILE* file = fopen(fpath, "r");
    if (file == NULL) {
        fprintf(stderr, "Error: Could not open config file %s\n", fpath);
        return 1;
    }

    ubyte inside_comment = 0;
    char line[512];
    while (fgets(line, sizeof(line), file)) {
        char* trimmed = trim(line);

        //ignore comments and empty lines
        if (trimmed[0] == '/' && trimmed[1] == '*') {
      		inside_comment = 1;}
        if (trimmed[0] == '*' && trimmed[1] == '/') {
      		inside_comment = 0;
          continue;}
      	if (strlen(trimmed) == 0 || trimmed[0] == '/' || inside_comment) {
          continue;}

        char* key;
        char* value;

        parse_line(trimmed, &key, &value);
        if (!key || !value) {
            fprintf(stderr,
              "Error: Invalid line format: %s!"
              "\r\nLine should contain <key>'='<value>;",line);
            continue;
        }

        if (strcmp(key, "hmhis_to_stdout") == 0) {
            config->hmhis_to_stdout = atoi(value);
        }
        else if (strcmp(key, "hmhis_to_file") == 0) {
            config->hmhis_to_file = atoi(value);
        }
        else if (strcmp(key, "save_ncc_points") == 0) {
            config->save_ncc_points = atoi(value);
        }
        else if (strcmp(key, "tracks_def_by") == 0) {
            config->tracks_def_by = atoi(value);
        }
         else if (strcmp(key, "track_mid_len") == 0) {
            config->track_mid_len = atoi(value);
        }
        else if (strcmp(key, "attrs_bitmap") == 0) {
           config->attrs_bitmap = (unsigned char) atoi(value);
        }
	      else if (strcmp(key, "debug_bitmap") == 0) {
           config->debug_bitmap = (unsigned char) atoi(value);
        }
        else if (strcmp(key, "mpf_file") == 0) {
            strncpy(config->mpf_file, value, sizeof(config->mpf_file) - 1);
            config->mpf_file[sizeof(config->mpf_file) - 1] = '\0';
        }
        else if (strcmp(key, "track_list_csv") == 0) {
            strncpy(config->track_list_csv, value, sizeof(config->track_list_csv) - 1);
            config->track_list_csv[sizeof(config->track_list_csv) - 1] = '\0';
        }
        else if (strcmp(key, "ncc_points_csv") == 0) {
            strncpy(config->ncc_points_csv, value, sizeof(config->ncc_points_csv) - 1);
            config->ncc_points_csv[sizeof(config->ncc_points_csv) - 1] = '\0';
        }
        else if (strcmp(key, "marked_attrs_delta_csv") == 0) {
            strncpy(config->marked_attrs_delta_csv, value, sizeof(config->marked_attrs_delta_csv) - 1);
            config->marked_attrs_delta_csv[sizeof(config->marked_attrs_delta_csv) - 1] = '\0';
        }
        else if (strcmp(key, "hmhis_json") == 0) {
            strncpy(config->hmhis_json, value, sizeof(config->hmhis_json) - 1);
            config->hmhis_json[sizeof(config->hmhis_json) - 1] = '\0';
        }
        else {
          fprintf(stderr, "Warning: Unknown key: %s in config file: %s!\n", key,fpath);
        }
    }

    fclose(file);
    return 0;
}
