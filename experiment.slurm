#!/bin/bash -l
#SBATCH --job-name=cuda_exp32
#SBATCH --partition=tornado-k40
#SBATCH --nodes=1
#SBATCH --time=01:00:00
#SBATCH --mem=16G
#SBATCH --chdir=/home/ipmmstudy3/tm4u15/cuda
#SBATCH --output=/home/ipmmstudy3/tm4u15/cuda/stdio/%x-%j.out
#SBATCH --error=/home/ipmmstudy3/tm4u15/cuda/stdio/%x-%j.err

module purge
module load nvidia/cuda/11.8

RESULTS=/home/ipmmstudy3/tm4u15/cuda/results.txt
> "$RESULTS"

for N in 1000 5000 10000; do
    for THREADS in 1 10 100 1000; do
        for BLOCKS in 1 10 100 1000 10000; do
            echo -n "Running N=$N threads=$THREADS blocks=$BLOCKS ... "
            ./task3_2 $N $THREADS $BLOCKS >> "$RESULTS" 2>&1
        done
    done
done

echo "Done. Results in $RESULTS"
cat "$RESULTS"
