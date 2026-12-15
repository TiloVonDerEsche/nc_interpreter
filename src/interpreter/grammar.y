%{
  #include <stdio.h>
  #include <math.h>

  #include "helper.h"

  extern Config config;
  extern ubyte debug_bm;
  extern strfloat_t* h;

  extern FILE* hmhis;
  extern FILE* tl;
  extern FILE* ncc_points;

  extern FILE* yyin;

  extern void yyrestart(FILE*);

  int yylex (void);
  int yyerror(const char* s);

  int is_coord(char);
  vec3D net_point();

  strfloat_t* init_hashmap();
  float get_var_val(const char*);
  void set_var_rot(const char, float);
  void set_var_incr(const char*, float);
  void set_var(const char*, float);

  void write_track_line();
  void write_ncc_line(vec3D);
  void modify_tl();

  void request_jump(char*);
  void jump(size_t,long);
  void handle_repeat(char*, char*, size_t);
  void handle_tracks_def_by_coord_lines();
  void handle_tracks_def_attrs();

  /* --- Flex Buffer API Declarations --- */
  typedef struct yy_buffer_state *YY_BUFFER_STATE;

  #ifndef YY_BUF_SIZE
  #define YY_BUF_SIZE 16384
  #endif

  YY_BUFFER_STATE yy_create_buffer(FILE *file, int size);
  void yypush_buffer_state(YY_BUFFER_STATE new_buffer);
  void yypop_buffer_state(void);
  void yy_switch_to_buffer(YY_BUFFER_STATE new_buffer);
  void yy_delete_buffer(YY_BUFFER_STATE buffer);
  /*--------------------------------------*/

  size_t target_line = 0;
  long target_byte_offset = 0;

  int jump_requested = 0;
  int skip = 0;
  int incr_mode = 0;
  int rot_mode = 0;

  int coord_line_counter = 0;
  int is_coord_line = 0;
  int save_track = 0;

  size_t tid = 0; size_t pid = 0; //track-/point-id
  vec3D t_start = {0,0,0};
  vec3D t_end = {0,0,0};

  Stack call_stack;
  Stack jmp_stack;

  char* active_fname = "NONE";
%}

%define api.value.type union /* Generate YYSTYPE from these types: */
%define parse.error detailed //bison v3.6+

%token NEWLINE END OTHER

%token MSG

%token CALL

%token IF THEN ENDIF
%token GOTO REPEAT
%token ROT AROT TRANS
%token SUPA

%token OR AND
%token EQ NEQ
%token LTEQ GTEQ

%token B_OR B_XOR B_AND B_NOT
%token DIV MOD


%token <char> G_CMD
%token <char> XYZ_CMD
%token <char> ABC_CMD
%token <char> CMD

%token <char*> VAR
%token <char*> LABEL
%token <char*> SPECIAL_CMD
%token <char*> ID

%token <char*> STRING
%token <int> INT /*Why doesn't this produce a Win Error?*/
%token <float> FLOAT /*Why doesn't this produce a Win Error?*/
/*FLOAT INT should be used namespaces on Windows??*/

%nterm <float> val
%nterm <float> fn
%nterm <float> params
%nterm <float> arith_expr
%nterm <int> bool_expr

/*From Page 435 of sinumerik handbook*/
%left '=' EQ NEQ '<' '>' LTEQ GTEQ //x<(5 AND y)>10, instead of  (x<5) AND (y>10)
%left OR //Bool Algebra, OR ^= ADD, AND ^= MULT
%left XOR
%left AND
%left B_OR
%left B_XOR
%left B_AND
%left '+' '-'
%left '*' '/' DIV MOD
%left '(' ')'
%right NOT B_NOT UNEG //unary negate
//%nonassoc '<' '>' //forbid: 1<2<3

%nonassoc LOW
%nonassoc ID VAR
%nonassoc FN
%nonassoc ASSIGNMENT
%nonassoc HIGH

%initial-action {
    //h = init_hashmap(); //h is global in helper.c for now
    //stack_init(&call_stack, sizeof(CallFrame), 10);  // Max 10 include levels
    //stack_init(&jmp_stack, sizeof(JmpFrame), 100);   // Max 100 jump labels
}

%%

file:
  lines {
    printf("%lu tracks written to %s!\n",tid,config.track_list_csv);
    if (get_var_val("line") <= 1) {
      printf("Warning: File %s is empty!\n",config.mpf_file);
    }
  }
;

lines:
  %empty
  | lines line NEWLINE
;

line:
  %empty
  | opt_skip exprs
    {
     rot_mode = 0; //reset linewise

     if(config.hmhis_to_file) {print_hashmap(h, hmhis);}
     if(config.hmhis_to_stdout) {print_hashmap(h, stdout);}
     if(is_coord_line) {is_coord_line=0;
       write_ncc_line(net_point());
       coord_line_counter--;
       handle_tracks_def_by_coord_lines();
     }
     if(save_track) {save_track=0;
       write_ncc_line(net_point()); //nca points
       handle_tracks_def_attrs();
     }

     if (jump_requested) {
          jump_requested = 0;
          skip = 0;
          jump(target_line,target_byte_offset);
          if(debug_bm & 16){printf("Jumped to line=%lu, byte=%ld\n\n",
            target_line, target_byte_offset);}
     }
    }
  | error
;

opt_skip:
    %empty
    | '/'
;

exprs:
  expr
  | exprs expr
;

expr:
   IF bool_expr {
      if (!skip && !$2) {
          skip++; //ignore code lines, if condition is false
          if(debug_bm & 8) {printf("IF cond false:\nSkip=%d\n",skip);}
          //NOTE seperate debug bitmapping for if-clauses
      }
  }
  | ENDIF {
      if (skip > 0) {
        skip--; //NOTE Are nested false IF blocks possible? i.e. skip > 1
        if(debug_bm & 8) {printf("ENDIF reached:\nSkip=%d\n",skip);}
      }
    }
  | ID %prec LOW //NOTE Giving this LOW prec or removing it causes infinite REPEAT jmps
  | SUPA /*{//acts like G153, also supresses:
              DRF, "überlagerte Bewegungen"
             ,extern NPV, PRESET-Translation}*/
  | G_CMD arith_expr {if(!skip){
      //handle G codes
      switch((int)$2) {
        //Nullpunktverschiebung (NPV) =^ origin_offset
        case 54: origin_offset=(vec3D){0,0,139.4};break; //
        case 55: origin_offset=(vec3D){0,0,124.4};break; //
        case 56: origin_offset=(vec3D){0,10,0};break;
        case 57: origin_offset=(vec3D){0,0,10};break;
        case 58: origin_offset=(vec3D){10,15,0};break;
        case 59: origin_offset=(vec3D){0,10,20};break;
        //(Un-)Set incr_mode ->
        //assingments of coords happens absolute or relative
        case 90: incr_mode=0;break; //absolute
        case 91: incr_mode=1;break; //relative
        case 53: break;  //TODO
        case 153: break;
        case 500: break; //TODO Readup on: $P_ACTBFRAME, $P_UIFR
        default: break;
      }
      set_var("G", $2);
    }
  }
  | XYZ_CMD arith_expr {
    if(!skip) {
      if(rot_mode) {
        set_var_rot($1, $2);
      } else {
        set_var((char[]){$1, '\0'},$2);

        is_coord_line=1;
      }
    }
  }
  | ABC_CMD arith_expr {
    if(!skip) {
      set_var((char[]){$1, '\0'},$2);
      is_coord_line=1;
    }
  }
  | CMD arith_expr     {}
  | ROT                {rot_mode = 1;}
  | AROT               //{arot_mode = 1;}
  | TRANS              //{trans_mode=1;}
  | assignment
  | CALL STRING   {if(!skip){
                          exec($2);
                        }
                       }
  | LABEL              {
                        if(!skip && !is_empty(&jmp_stack)){

                          JmpFrame top;
                          //Get stack top, without removing it from the stack
                          peek(&jmp_stack, &top);
                          if(debug_bm & 16){
                            printf("$1_LABEL=%s, jmp_stack_top.label=%s\n",
                            $1,top.label);}

                          //if the currently read LABEL="END_LABEL"
                          if(debug_bm & 16){
                            printf("strcmp($1,'END_LABEL')=%d\n",
                            strcmp($1,"END_LABEL"));}
                          if((strcmp($1,"END_LABEL") == 0)) {
                            //d->distance btw
                            //current runtime line and
                            //noted line of "<start_label>_END_LABEL" construct
                            int d = get_var_val("line")-get_var_val(top.label);
                            if(debug_bm & 16){printf("d=%d\n...\n",d);}

                            //lf -> label_finder
                            //tolerate off by one error, btw runtime- and lf-line
                            if(abs(d)<=1) {
                               //if the lines of "<start_label>_END_LABEL" construct,
                               //and the runtime line match, then we found the END_LABEL,
                               //to the currently active REPEAT block
                               if(debug_bm & 16){
                                 printf("'END_LABEL' found! top.label=%s\n",top.label);}

                               jump_requested = 1;
                               skip = 1;

                               target_line = top.line;
                               target_byte_offset = top.byte_offset;

                               if(debug_bm & 16){printf("Jump Requested!\
                                 \r\ntarget_line=%lu\ntarget_byte_offset=%ld\n",
                                 target_line, target_byte_offset);}

                               pop(&jmp_stack, &top);
                            }
                          }
                          else if (strcmp($1,top.label) == 0) {
                            jump_requested = 1;
                            skip = 1;

                            target_line = top.line;
                            target_byte_offset = top.byte_offset;

                            if(debug_bm & 16){printf("Jump Requested!\
                              \r\ntarget_line=%lu\ntarget_byte_offset=%ld\n",
                              target_line, target_byte_offset);}

                            pop(&jmp_stack, &top);
                          }
                          //else:
                          //goto not_found;

                          //end_label_found:


                          //not_found:
                        }
                       }
  | GOTO ID   {if(!skip){
                          request_jump($2);}
                        }
  | REPEAT ID %prec LOW
                        {if(!skip){
                            char start_end_l[32+11];
                            snprintf(start_end_l, sizeof(start_end_l), "%s_END_LABEL", $2);
                            handle_repeat(strdup($2),start_end_l,(size_t)get_var_val("line"));}
                        }
  | REPEAT ID ID %prec HIGH
                        {if(!skip){//TODO Better solution than strdup without free
                            handle_repeat(strdup($2),strdup($3),(size_t)get_var_val("line"));}
                        }
  | SPECIAL_CMD          {
                          if(strcmp($1,"LASER_ON") == 0) {
                            set_var("laser_status",1);
                            if (config.tracks_def_by == 1){t_start=net_point();}

                          }
                          else if(strcmp($1,"LASER_OFF") == 0) {
                            if (config.tracks_def_by == 1){t_end=net_point();
                              write_track_line();}

                            set_var("laser_status",0);
                          }
                         }
  | MSG STRING
  | fn
;


assignment:
   XYZ_CMD '=' arith_expr
    {if(!skip){
      if (rot_mode) {
        set_var_rot($1,$3);
      }
      else {
       set_var_incr((char[]){$1, '\0'},$3);
    }}}
  | ABC_CMD '=' arith_expr    {if(!skip){set_var_incr((char[]){$1, '\0'},$3);}}
  | G_CMD '=' arith_expr      {if(!skip){set_var((char[]){$1, '\0'},$3);}}
  | CMD '=' arith_expr
    {if(!skip){
      if($1 == 'F') { //machine_speed
      set_var("VIT_TIR",$3);}}}
  | VAR '=' arith_expr        {if(!skip){set_var($1,$3);}}
  | ID '=' arith_expr {if(!skip){set_var($1,$3);}}
  | ID arith_expr %prec ASSIGNMENT {if(!skip){set_var($1,$2);}}
;


val:
  VAR            {
                  /*printf("Getting VAR=%s\n",$1);*/
                  $$ = get_var_val($1);
                 }
  | ID  {
                  /*printf("Getting ID=%s\n",$1);*/
                  $$ = get_var_val($1);
                 }
  | fn           {$$=$1;}
  | INT          {$$=$1;}
  | FLOAT        {$$=$1;}
;

fn:
  ID '(' params ')' {$$=$3;}
;

params:
  %empty       {$$=0;}
| arith_expr %prec FN {/*interpret "ID(arith_expr)", as params for a FN and not as an "ID (val)" assignment*/
    $$=$1;/*return val of most left param*/}
  | params ',' arith_expr
;

bool_expr:
  bool_expr OR bool_expr       {$$=$1||$3;}
| bool_expr XOR bool_expr      {$$=(!$1)!=(!$3); /*! converts them to 1,0*/}
  | bool_expr AND bool_expr    {$$=$1&&$3;}
  | NOT bool_expr              {$$=!$2;}
  | '(' bool_expr ')'          {$$=$2;}

  | arith_expr '<' arith_expr  {$$=$1<$3;}
  | arith_expr '>' arith_expr  {$$=$1>$3;}
  | arith_expr EQ arith_expr   {$$=$1==$3;}
  | arith_expr NEQ arith_expr  {$$=$1!=$3;}
  | arith_expr LTEQ arith_expr {$$=$1<=$3;}
  | arith_expr GTEQ arith_expr {$$=$1>=$3;}
;

arith_expr:
  val                         {$$=$1;}
  | arith_expr '+' arith_expr {$$=$1+$3; /*printf("%f+%f=%f\n", $1,$3,$$);*/}
  | arith_expr '-' arith_expr {$$=$1-$3;}
  | arith_expr '*' arith_expr {$$=$1*$3;}
  | arith_expr '/' arith_expr {$$=$1/$3;}
  /*| arith_expr B_OR arith_expr {$$=(int)$1|(int)$3;}
  | arith_expr B_XOR arith_expr {$$=(int)$1^(int)$3;}
  | arith_expr B_AND arith_expr {$$=(int)$1&(int)$3;}
  | B_NOT arith_expr           {$$=~(int)$2; //NOTE depends on the sizeof(int)}*/
  | '-' arith_expr %prec UNEG {$$=-$2;}
  | '(' arith_expr ')'        {$$=$2;}
;

%%
void init_stacks() {
  stack_init(&call_stack, sizeof(CallFrame), 10);  // Max 10 include levels
  stack_init(&jmp_stack, sizeof(JmpFrame), 100);   // Max 100 jump labels
}

int exec(char* fpath) {
  FILE* fp = fopen(fpath, "rb");
if (fp == NULL) {  //set yyin, only when file is correctly opened
    fprintf(stderr, "Error: Could not open %s (in read mode)!\
    \n\rDoes that file exist? yyin=%p\n",fpath,yyin);

    if(yyin == NULL) {
      fprintf(stderr, "Error: yyin is NULL! Exiting...\n");
      exit(NOT_FOUND);
    }
    return NOT_FOUND;
  }
  //Save current active_fname and line
  push_call_frame(&call_stack, active_fname, (size_t)get_var_val("line"));

  //Switching to called file
  active_fname = strdup(fpath);
  yyin = fp;
  set_var("line",1); //Reset line var, for new file

  //--------Preprocessor for Labels
  label_finder(yyin);
  rewind(yyin);

  if(debug_bm & 16){
    printf("Labels of '%s':\n",fpath);
    print_hashmap(h,stdout);}

  yypush_buffer_state(yy_create_buffer(yyin, YY_BUF_SIZE));

  if(debug_bm & 128){
    printf("Hashmap after executing '%s':\n",fpath);
    print_hashmap(h,stdout);}

  return NOMINAL;
}

void request_jump(char* target) {
  jump_requested = 1;
  skip = 1;


  if(debug_bm & 16) {
    printf("Looking up target: %s -> offset: %ld\n",
           target, (long)get_var_val(target));}


  char line_label[32+6];
  snprintf(line_label, sizeof(line_label), "%s_line", target);
  target_line = (size_t)get_var_val(line_label);
  target_byte_offset = get_var_val(target);

  if(debug_bm & 16) {
    printf("Retrieved: %s=%lu, offset=%ld\n",
           line_label,target_line,target_byte_offset);}
  //print_hashmap(h, stdout);
}

void jump(size_t t_line,long t_byte_offset) {
  if (t_byte_offset >= 0) {
      set_var("line", t_line);
      skip = 0;
      jump_requested = 0;

      if(debug_bm & 16){
        printf("Jumping to line=%lu, offset=%ld\n\n",
        t_line,t_byte_offset);}

      fseek(yyin, t_byte_offset, SEEK_SET);
      yyrestart(yyin);
  }
}

void handle_repeat(char* start_label, char* end_label, size_t linep) {
  char labelp[32]; //search towards +inf dir
  char labeln[32]; //search towards -inf dir

  size_t linen = linep;
  size_t line=-1;
  size_t byte_offset=-1;
  //ball search
  while (0<linen) {
    snprintf(labelp, sizeof(labelp), "REPEAT_%lu", linep);
    snprintf(labeln, sizeof(labeln), "REPEAT_%lu", linen);

    long byte_offsetp = (long)get_var_val(labelp);
    long byte_offsetn = (long)get_var_val(labeln);

    if(debug_bm & 16){
      printf("labelp=%s, labeln=%s, linep=%lu, linen=%lu, line var_val=%lu\n",
        labelp,labeln,linep,linen,(size_t)get_var_val("line"));}

    if (byte_offsetp <= 0 && byte_offsetn <= 0) {
        fprintf(stderr,"Error: REPEAT return byte_offset=%ld\n",byte_offset);
    }
    else {
      if (byte_offsetp > 0) {
        byte_offset=byte_offsetp;
        line=linep;
     }
     else if (byte_offsetn > 0) {
       byte_offset=byte_offsetn;
       line=linen;
     }
     //TODO jump to next line of where REPEAT is located
     //or at the start of the line where REPEAT is located and
     //keep an iteration counter P: REPEAT START END P=3,
     //which is defaulted to 1, i.e. one iteration.

     break; //TODO Find End label: REPEAT Start End, and exit after REPEAT
    }	    //TODO So jump to REPEAT_line, when End label has been found
    linen--;linep++;
  }
  if(debug_bm & 16){printf("REPEAT found in line=%lu, byte_offset=%ld\n",line,byte_offset);}

  char iter_label[64];
  snprintf(iter_label, sizeof(iter_label), "REPEAT_%lu_iter_num", line);

  int iter_num = get_var_val(iter_label);
  if(debug_bm & 16) {printf("iter_num=%d, of %s\n",iter_num,iter_label);}

  if (iter_num > 0) { //Jump only if REPEAT LB1 LB2 P>=1
    set_var(iter_label,iter_num-1); //decrement iter_num of REPEAT

    push_jmp_frame(&jmp_stack,
      strdup(end_label), //return label NOTE when reading this label
      line,       //return line         NOTE reset line
      byte_offset //return byte_offset  NOTE jmp to byte_offset
    );

    request_jump(start_label);

    if (debug_bm & 16) {
      JmpFrame temp;
      if (peek(&jmp_stack, &temp)) {
            printf("Return: Label %s, Line: %zu, Offset: %ld)\n\n",
                  temp.label, temp.line, temp.byte_offset);
      }
    }
  }
}

void handle_tracks_def_by_coord_lines() {
  //handle (X,Y,Z) points rotated
  //in the experimental tracks_def_by_coord_lines mode
  if (!rot_mode && config.tracks_def_by == 0 && coord_line_counter<0)
  {
    t_end = net_point();
    write_track_line();
    t_start = net_point(); //TODO perhaps cleaner sol, than net_point weird global var inline function
    //prevent mult writes in line with mult coord cmds
    coord_line_counter = config.track_mid_len;
  }
}

void handle_tracks_def_attrs() {
  //handle (X,Y,Z) points rotated
  //in the experimental tracks_def_by_coord_lines mode
  if (!rot_mode && config.tracks_def_by == 2)
  {
    t_end = net_point();
    write_track_line();
    t_start = net_point(); //TODO perhaps cleaner sol, than net_point weird global var inline function
    //prevent mult writes in line with mult coord cmds
  }
}

int has_track_attr_changed(const char* varname) {
  //NOTE doesn't check if attr has changed numerically
  //NOTE only that set_var has been called for that attr
  const char* key = varname;
  const char c = key[0];
  unsigned char bm = config.attrs_bitmap;
  if (bm & XYZ && (c=='X' || c=='Y' || c=='Z')) {save_track=TRUE;return TRUE;}
  if (bm & B && c=='B') {save_track=TRUE;return TRUE;}
  if (bm & C && c=='C') {save_track=TRUE;return TRUE;}
  if (bm & G_CODE && c=='G') {save_track=TRUE;return TRUE;}
  if (bm & LASER_STATUS && strcmp(key, "laser_status") == 0) {save_track=TRUE;return TRUE;}
  if (bm & LASER_POWER && strcmp(key, "PUIS_LASER") == 0) {save_track=TRUE;return TRUE;}
  if (bm & MACHINE_SPEED && strcmp(key, "VIT_TIR") == 0) {save_track=TRUE;return TRUE;}

  return FALSE;
}


int has_marked_attr_changed(const char* varname, float new_val) {
  //Check if varname is a marked attr
  //size_t bucket_index = ((size_t)tolower(varname[0]))-97;
  size_t bucket_index = tolower((unsigned char)varname[0]) - 'a'; //0..25->a..z letter buckets

  for (size_t i = 0; i<LETTER_BUCKET_SIZE; i++) {
      const char* attr = config.marked_attrs[bucket_index][i];
      if (attr == NULL) {return FALSE;} //NOTE letter bucket does not contain our varname -> varname is not marked_attr
      if (strcmp(attr, varname) == 0) { //-> varname is marked_attr
        float old_val = get_var_val(varname);
        if(old_val != new_val) {
          fprintf(marked_attrs_delta_file, "%lu, %lu, %lu, %s, %f, %f\n",
            tid, pid, (size_t)get_var_val("line")-1, attr, old_val, new_val
          ); //TODO find out why line is one too large! Gets inited with 0, and incremented in flex, when '\n' is read. Unsure...
          return TRUE;
        }
      }
  }
  return FALSE; //Letter Bucket full -> No NULL or varname found
}

void write_track_line() {
  fprintf(tl, "%6lu, %10.3f, %10.3f, %10.3f, %10.3f, %10.3f, %10.3f, %10.3f, %10.3f, %6u, %6u, %10.3f, %10.3f\n",
  tid++,
  t_start.x, t_start.y, t_start.z,
  t_end.x, t_end.y, t_end.z,
  get_var_val("B"), get_var_val("C"),
  (unsigned int)get_var_val("G"),
  (unsigned int)get_var_val("laser_status"),
  get_var_val("PUIS_LASER"),
  get_var_val("VIT_TIR")
  );
}

//nc-coord-line -> a line modifying XYZ or BC
void write_ncc_line(vec3D p) {
  if(!config.save_ncc_points) {return;}
  fprintf(ncc_points,"%6lu, %6lu, %10.3f, %10.3f, %10.3f, %10.3f, %10.3f, %6u, %6u, %10.3f, %10.3f\n",
  tid, pid++,
  p.x, p.y, p.z,
  get_var_val("B"), get_var_val("C"),
  (unsigned int)get_var_val("G"),
  (unsigned int)get_var_val("laser_status"),
  get_var_val("PUIS_LASER"),
  get_var_val("VIT_TIR")
  );
}

//-----hashmap fns
float get_var_val(const char* varname) {
  if (!varname) return 0;

  khint_t k;
  int absent;
  k = strfloat_get(h, varname);
  if ( kh_exist(h, k) ) {
    return kh_val(h, k);
  }

  return 0;
}

void set_var(const char* varname, float fnum) {
  has_track_attr_changed(varname);
  has_marked_attr_changed(varname, fnum);

  khint_t k;
  int absent;

  if(debug_bm & 128) {
    printf("Setting var: %s to %f\n",varname,fnum);}
  k = strfloat_put(h, varname, &absent);
  if (absent) {
    kh_key(h, k) = strdup(varname);}
  kh_val(h, k) = fnum;
  //printf("Set %s to %f\n", varname, fnum);
}

void set_var_incr(const char* varname, float fnum) {
    //incr_mode only applies to (X,Y,Z) & (A,B,C), which we call coords
    if (incr_mode) {
      set_var(varname, get_var_val(varname)+fnum);
    }
    else {
      set_var(varname,fnum);
    }
}

int yyerror(const char* err_msg) {
	printf("Error: %s, in: <%s>:<%lu>\n", err_msg, active_fname, (size_t)get_var_val("line"));
	return 0;
}
