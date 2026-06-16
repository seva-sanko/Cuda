# CUDA

CUDA lab (task 3.2) — parallel rendering of geometric figures on GPU with performance benchmarking on a supercomputer cluster.

## Task

Draw a triangle and a circle on an N×N integer grid, counting the number of figures (non-zero pixels) using GPU parallelism. Compare CPU vs GPU performance across different grid sizes and thread/block configurations.

## Structure

```
task3_2.cu        — main CUDA source (CPU drawing + GPU counting kernel)
vis.c             — PPM image renderer for visualizing the grid
plot.py           — performance results plotter
experiment.slurm  — SLURM job: grid sweep (N=1000/5000/10000, threads/blocks combinations)
figcount.slurm    — SLURM job: figure counting with optimal configs
example.ppm       — sample 1600×1600 output image
report/           — LaTeX report source + result images
```

## How it works

The CPU draws a triangle and a circle onto an N×N grid using Bresenham's algorithm. A CUDA kernel then counts non-background pixels in parallel across a configurable grid of blocks and threads.

```c
__global__ void countFigures(const int *P, int n, int *result) { ... }
```

Usage:
```bash
nvcc task3_2.cu -o task3_2 -lm
./task3_2 <N> <threads_per_block> <num_blocks> [k1 k2]
```

The SLURM scripts run the benchmark on the `tornado-k40` partition (NVIDIA K40 GPU) using CUDA 11.8.

## Results

Optimal configurations found experimentally:
- N=5000 → blocks=10000, threads=100
- N=10000 → blocks=1000, threads=1000

## Requirements

- NVIDIA GPU + CUDA 11.8+
- `nvcc` compiler
- Python 3 + matplotlib (for `plot.py`)
- GCC (for `vis.c`)
