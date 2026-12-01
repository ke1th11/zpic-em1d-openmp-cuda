# ZPIC em1d: OpenMP and CUDA parallelization

Two parallelizations of **ZPIC em1d**, a 1D electromagnetic Particle-in-Cell (PIC) plasma code, developed for the *Programação Paralela* (Parallel Programming) course and run on the **Deucalion** supercomputer:

| Directory | Target | What was done |
|-----------|--------|---------------|
| [`openmp/`](openmp) | multi-core CPU | OpenMP parallelization and cache/loop-level optimization of the particle, current and field routines |
| [`cuda/`](cuda) | NVIDIA GPU (A100) | CUDA port of the particle advance (field interpolation, Boris pusher and current deposition) |

Author: **Bruno Sousa**

> **Status.** This is an archive of coursework, cleaned up and translated to English. The source code is kept as it was submitted: only comments and messages were translated, personal marker comments were removed, and the build files were tidied. Access to the supercomputer has ended, so nothing here could be re-measured. See [Provenance and caveats](#provenance-and-caveats).

## Credits and license

This work is derived from the **ZPIC educational code suite** (the `em1d` code) by Ricardo Fonseca and collaborators at the Instituto Superior Técnico (IST):

- Upstream: <https://github.com/zpic-plasma/zpic> · documentation: <https://zpic-plasma.github.io>

ZPIC is licensed under the **GNU Affero General Public License v3.0**, and so is this repository (see [`LICENSE`](LICENSE)). The original copyright notices in the source files have been kept.

## What the code does

ZPIC em1d simulates a plasma in one spatial dimension: charged particles move in an electromagnetic field and, in turn, generate the electric current that drives the field. Each time step does the following:

1. **Particle advance** – every particle gets the field interpolated at its position, its momentum is updated with a relativistic Boris pusher, it is moved, and its current is deposited on the grid with a charge-conserving scheme (`spec_advance`).
2. **Current update** – guard cells and optional digital smoothing of the current (`current_update`).
3. **Field advance** – Maxwell's equations are advanced with a finite-difference scheme (`emf_advance`).

The particle step dominates the cost and is where most of the parallel work is.

`main.c` also reports the total energy (fields + particles) at the start and the end of the run, and fails if it changes by more than 5 %.

## Building and running

Both versions choose the test problem with the `#include "input/<case>.c"` line near the top of `main.c`.

### OpenMP

```bash
cd openmp
make
OMP_NUM_THREADS=16 ./zpic
```

Requires `gcc` with OpenMP. The default case is `input/laser_particles.c` (the benchmark used for the results below), which takes a few minutes. For a quick test, switch `main.c` to `input/twostream.c`.

### CUDA

```bash
cd cuda
make                      # builds for sm_80 (A100); use CUDA_ARCH=sm_70 etc. for other GPUs
./zpic                    # on a node with an NVIDIA GPU
```

On a SLURM cluster, edit the account in `run.sh` and use `sbatch run.sh` (or `make run`). The default case is `input/twostream.c`.

## Results

The two experiments use **different test problems and different hardware**, so they must not be compared with each other.

### OpenMP: laser wakefield case

Input `laser_particles.c`: `nx = 20000` cells, 42 106 iterations, one electron species (`ppc = 10`, step density profile), moving window, compensated current smoothing of level 4. Mean of 5 runs:

| | Baseline | OpenMP-optimized | Speedup |
|---|---:|---:|---:|
| Particle advance | 139.4 s | 45.9 s | 3.03× |
| Field (EMF) advance | 38.8 s | 14.7 s | 2.63× |
| **Total** | **210.8 s** | **82.1 s** | **2.57×** |

![OpenMP results](results/figures/openmp_speedup.png)

Total energy change was 0.06 % in both versions. Raw output: [`results/openmp/results.txt`](results/openmp/results.txt), summary: [`summary.csv`](results/openmp/summary.csv). The `OMP_NUM_THREADS` in the Makefile defaults to 16, but the thread count, CPU model and baseline definition for these runs were not recorded.

### CUDA: two-stream instability

Input `twostream.c`: `nx = 120` cells, 2 species, 501 iterations, with the number of particles per cell (`ppc`) swept from 1 to 10 000 (up to 1.2 × 10⁹ particle pushes). Run on one NVIDIA A100 (partition `normal-a100-80`).

| ppc | Particle pushes | Total time | Throughput |
|---:|---:|---:|---:|
| 1 | 1.2 × 10⁵ | 0.70 s | 0.17 Mpart/s |
| 10 | 1.2 × 10⁶ | 0.70 s | 1.7 Mpart/s |
| 100 | 1.2 × 10⁷ | 0.82 s | 14.7 Mpart/s |
| 500 | 6.0 × 10⁷ | 1.23 s | 49.0 Mpart/s |
| 2 000 | 2.4 × 10⁸ | 3.57 s | 67.3 Mpart/s |
| 5 000 | 6.0 × 10⁸ | 8.85 s | 67.9 Mpart/s |
| 10 000 | 1.2 × 10⁹ | 18.76 s | 64.1 Mpart/s |

![CUDA scaling](results/figures/cuda_ppc_scaling.png)

At `ppc = 500`, the original CPU code took 3.42 s (17.6 Mpart/s) against 1.23–1.31 s for the CUDA version, i.e. a speedup of about **2.6–2.8×**. The hardware and thread count of that CPU reference run were not recorded.

Two observations (interpretation, not measured directly):

- For small problems the time is flat at ~0.6–0.8 s regardless of size. That fits a fixed cost per call (device allocation, transfers, and CUDA context initialization on the first call) rather than compute time.
- Throughput saturates at roughly 65–70 Mpart/s. This is consistent with a limit set by host↔device transfers and CPU-side work, not by GPU arithmetic (see [Possible improvements](#possible-improvements)).

Full table: [`results/cuda/ppc_scaling.csv`](results/cuda/ppc_scaling.csv); raw job outputs: [`results/cuda/raw/`](results/cuda/raw).

## What was changed relative to upstream ZPIC

**OpenMP** (`openmp/`): `particles.c`, `current.c`, `emf.c`, with small edits in `main.c`, `simulation.c/h` and `particles.h`.
- Particle loop parallelized with a reduction for the kinetic energy and atomic updates for current deposition.
- Parallel loops in momentum initialization, current smoothing and the field/guard-cell updates.
- Manual loop restructuring (inlining, `restrict`, `#pragma GCC unroll`) and `simd` hints in the current smoothing.

**CUDA** (`cuda/`): `particles.c` was replaced by `particles.cu`.
- One GPU thread per particle (`k_spec_advance`): field interpolation, Boris pusher, and current deposition with `atomicAdd`.
- Each call to `spec_advance` allocates device memory, copies particles and fields to the GPU, runs the kernel, copies the particles and the deposited current back, and frees the memory.
- Boundary conditions, sorting, kinetic energy and diagnostics stay on the CPU.
- `extern "C"` guards were added to the headers so C and CUDA/C++ files link together.

**Both:** energy reporting and the 5 % conservation check in `main.c`/`simulation.c`; `input/laser.c` and `input/laser_particles.c` (not part of upstream ZPIC); `ndump = 0` in `input/twostream.c`. In the CUDA version `sim_report_energy` was also corrected: upstream sums `emf_energy[0]` twice (see known issue 4).

## Known issues

These come from reviewing the code while preparing this repository. They were **not fixed** so that the code stays as submitted.

1. **CUDA: out-of-bounds access on the guard cell below cell 0 (likely bug, not confirmed on a GPU).** The field and current arrays have one guard cell before index 0 and two after it, and the host pointers (`E_part`, `B_part`, `J`) point at cell 0. The kernel accesses index −1: when interpolating fields for a particle in cell 0 with `x < 0.5`, and when depositing current for a particle that leaves through the left boundary. But only cells `0 … nx+1` are copied to the device, and the device buffers have no cell below 0. So those reads return unrelated memory and the current deposited there is lost (and the write itself is undefined behavior). It did not crash, but it is a plausible source of a systematic error.
   Supporting evidence: the field energy at step 0 is ≈1.8 × 10⁻⁷ in every CUDA run with `ppc ≥ 25` (see the `step0_field_energy` column in the CSV), versus ≈3 × 10⁻¹⁰ for the serial ZPIC code (re-run while preparing this repository). Dropping the `J[-1]` contribution in the serial code gives ≈3.5 × 10⁻⁷, the same order of magnitude as the CUDA runs (an exact match is not expected, and a factor ~2 is unexplained). Final energy change is *not* a good test: for this problem it varies between ~0.3 % and ~4 % across builds of the same code.
   Possible fix: allocate `nx+3` cells on the device, copy from the buffers including the guard cell (`E_buf`, `B_buf`, `J_buf`), pass the device pointer offset by one cell to the kernel, and add the whole returned current (index −1 included) into `current->J`.
2. **OpenMP: data race in momentum initialization.** `spec_set_u` calls `rand_norm()` from inside an `omp parallel for`, but `rand_norm()` keeps static state. With more than one thread the initial thermal velocities are not reproducible. This only affects initialization.
3. **OpenMP: `float3 J_new[nx]` on the stack** in the current smoothing: it is fine for `nx = 20000` (240 KB) but would overflow the stack for very large grids.
4. **OpenMP: energy diagnostic double-counts `emf_energy[0]`.** This is inherited from upstream and was already corrected in the CUDA version. It only affects the printed field/total energy.

## Possible improvements

**CUDA**
- Keep particles, `E`, `B` and `J` resident on the GPU between iterations (allocate once, free at the end). This removes four allocations and all transfers per species per step and is the largest expected gain.
- Compute the kinetic energy (and, ideally, the field advance and boundary conditions) on the GPU; only copy back at diagnostic steps.
- Reduce atomic contention: with 120 cells and up to millions of particles, many threads update the same few addresses. Options are sorting particles by cell, per-block shared-memory histograms followed by a global reduction, or warp-level aggregation.
- Use a structure-of-arrays layout for coalesced loads, pinned host memory with streams if transfers must stay, and skip the kernel launch when a species has no particles.

**OpenMP**
- Replace the atomics in current deposition with thread-private current buffers and a final reduction (or sort particles by cell and partition the grid).
- Initialize with a per-thread random generator, or keep the initialization serial.
- Tune thread placement (`OMP_PROC_BIND`, `OMP_PLACES`), first-touch initialization for NUMA nodes, and the loop schedule; consider a structure-of-arrays particle layout for SIMD.
- Run a proper strong-scaling study over the thread count (not available in this archive).

## Provenance and caveats

- The CUDA logs (`slurm-*.out`) were produced by SLURM on Deucalion and do not record their input parameters. The number of particles per cell was **inferred** from the reported time and time per particle; the reconstructed values are round numbers (1, 5, 10, 25, …), which makes the inference reliable, but it is not documented information. The run with `ppc = 10 000` appears twice (jobs 819883 and 819900), with essentially identical timings.
- All CUDA logs are assumed to come from the final version of the code in `cuda/`, run on the A100 partition configured in `run.sh`.
- In `results/openmp/results.txt` only the section titles were translated. The first section titled "cache misses, optimized" in the original file actually contains the baseline timings and was relabelled; the empty "comparison" section was dropped.
- The CUDA Makefile was restructured when cleaning up the repository (compiler flags are unchanged, `-arch` is now configurable) and could not be re-tested because the GPU environment is no longer available. The OpenMP version was rebuilt and run (`twostream` case) with `gcc` while preparing this repository.
- The original course report (in Portuguese) is not included.
