#!/bin/bash -l
#SBATCH --job-name=cuda_fig
#SBATCH --partition=tornado-k40
#SBATCH --nodes=1
#SBATCH --time=00:30:00
#SBATCH --mem=16G
#SBATCH --chdir=/home/ipmmstudy3/tm4u15/cuda
#SBATCH --output=/home/ipmmstudy3/tm4u15/cuda/stdio/%x-%j.out
#SBATCH --error=/home/ipmmstudy3/tm4u15/cuda/stdio/%x-%j.err

module purge
module load nvidia/cuda/11.8

OUT=/home/ipmmstudy3/tm4u15/cuda/figcount.txt
> "$OUT"

# N=5000, оптимальная конфигурация blocks=10000 threads=100
for K in "0 0" "40 40" "100 100"; do
    ./task3_2 5000 100 10000 $K >> "$OUT" 2>&1
done

# N=10000, оптимальная конфигурация blocks=1000 threads=1000
for K in "0 0" "40 40" "100 100"; do
    ./task3_2 10000 1000 1000 $K >> "$OUT" 2>&1
done

echo "=== Done ==="
cat "$OUT"
