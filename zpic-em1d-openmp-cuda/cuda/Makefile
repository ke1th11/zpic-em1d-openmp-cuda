# ZPIC em1d - CUDA version
#
# Usage:
#   make                          build ./zpic for an NVIDIA A100 (sm_80)
#   make CUDA_ARCH=sm_70          build for another GPU architecture
#   make run                      submit run.sh to SLURM (see run.sh)
#   make clean
#
# Note: as in the original submission, every file (.c and .cu) is compiled
# and linked with nvcc.

NVCC      ?= nvcc
CUDA_ARCH ?= sm_80

CFLAGS    = -O2 -g -std=c++11
NVCCFLAGS = -Wno-deprecated-gpu-targets -arch=$(CUDA_ARCH) -O2 -g -std=c++11
LDFLAGS   = -lm

C_SOURCES  := $(wildcard *.c)
CU_SOURCES := $(wildcard *.cu)
HEADERS    := $(wildcard *.h)
C_OBJS     := $(C_SOURCES:.c=.o)
CU_OBJS    := $(CU_SOURCES:.cu=.o)

BIN = zpic

$(BIN): $(C_OBJS) $(CU_OBJS)
	$(NVCC) -o $@ $(CU_OBJS) $(C_OBJS) $(LDFLAGS)

%.o: %.c $(HEADERS)
	$(NVCC) -c $< -o $@ $(CFLAGS)

%.o: %.cu $(HEADERS)
	$(NVCC) -c $< -o $@ $(NVCCFLAGS)

run: $(BIN)
	sbatch run.sh

clean:
	rm -f $(BIN) *.o

.PHONY: run clean
