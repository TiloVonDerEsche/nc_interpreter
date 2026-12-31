# Default to Linux GCC
CC = gcc
EXE = .bin
SUFFIX = _x86_64
CFLAGS =
# Change this for different targets (e.g., make TARGET=XP)
ifeq ($(TARGET), XP)
    CC = i686-w64-mingw32-gcc
    EXE = .exe
    LDFLAGS = -static
    SUFFIX = _x86_32
else ifeq ($(TARGET), WIN64)
    CC = x86_64-w64-mingw32-gcc
    EXE = .exe
    LDFLAGS = -static
    SUFFIX = _x86_64
else ifeq ($(TARGET), ARM64)
    CC = aarch64-linux-gnu-gcc
    EXE = .bin
    CFLAGS = -fPIE
    LDFLAGS = -pie
    SUFFIX = _arm_64
endif

OBJS = main.o lex.yy.o lf.yy.o label_finder.o grammar.tab.o helper.o stack.o frames.o
OUT = ./../../generate_track_list$(SUFFIX)$(EXE)

$(OUT): $(OBJS)
	$(CC) $(CFLAGS) $(OBJS) -o $(OUT) -lm $(LDFLAGS)

# Generic rule for all .o
%.o: %.c
	$(CC) $(CFLAGS) -c $< -o $@

stack.o: ./stack/stack.c ./stack/stack.h
	$(CC) $(CFLAGS) -c ./stack/stack.c -o stack.o

frames.o: ./stack/frames.c ./stack/frames.h
	$(CC) $(CFLAGS) -c ./stack/frames.c -o frames.o

lex.yy.c: flex.l grammar.tab.h
	flex flex.l

grammar.tab.c grammar.tab.h: grammar.y
	bison -dv grammar.y

# Special path for label_finder objects
lf.yy.o: ./label_finder/lf.yy.c
	$(CC) $(CFLAGS) -c $< -o $@

./label_finder/lf.yy.c: ./label_finder/lf.l
	flex -o $@ $<

label_finder.o: ./label_finder/label_finder.c
	$(CC) $(CFLAGS) -c ./label_finder/label_finder.c -o label_finder.o

clean:
	rm -f *.o *.yy.c *.tab.c *.tab.h *.output ./label_finder/*.yy.c ./stack/*.o
