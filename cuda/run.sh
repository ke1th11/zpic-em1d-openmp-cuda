#!/bin/bash
# SLURM job script used on the Deucalion supercomputer (A100 GPU partition).
# Replace <YOUR_ACCOUNT> with your own project account before submitting.
#SBATCH --job-name=zpic_cuda
#SBATCH --nodes=1
#SBATCH --gpus=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=32
#SBATCH --time=00:10:00
#SBATCH --partition=normal-a100-80
#SBATCH --account=<YOUR_ACCOUNT>
#SBATCH -x gnx504

# Load modules
ml CUDA

# Run the program
srun ./zpic
