# ZPIC em1d - OpenMP version
#
# Usage:
#   make                      build ./zpic
#   OMP_NUM_THREADS=16 make run
#   make clean

# GCC options
CC = gcc
CFLAGS = -Ofast -g -std=c99 -pedantic -Wall -fopenmp -march=native
LDFLAGS = -lm -fopenmp

# Alternative: Clang
#CC = clang
#CFLAGS = -Ofast -g -std=c99 -pedantic -Wall -fopenmp -march=native
#LDFLAGS = -lm -fopenmp

# Debug options
#CFLAGS = -g -Og -std=c99 -pedantic -fsanitize=undefined -fsanitize=address -fopenmp

SOURCE = current.c emf.c particles.c random.c timer.c main.c simulation.c zdf.c
TARGET = zpic
OBJ    = $(SOURCE:.c=.o)

all: $(TARGET)

$(TARGET): $(OBJ)
	$(CC) $(CFLAGS) $(OBJ) $(LDFLAGS) -o $@

.c.o:
	$(CC) -c $(CFLAGS) $< -o $@

# Number of OpenMP threads used by `make run` (override from the shell)
export OMP_NUM_THREADS ?= 16

run: all
	./$(TARGET)

clean:
	rm -f $(TARGET) $(OBJ)

.PHONY: all run clean
