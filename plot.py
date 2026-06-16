#!/usr/bin/env python3
"""Графики зависимости времени от числа блоков/потоков."""
import matplotlib.pyplot as plt
import os

# данные эксперимента: time[N][threads][blocks] = ms
data = {
    1000: {
        1:    {1: 17131.33, 10: 2532.99, 100: 399.91,  1000: 362.73,  10000: 169.29},
        10:   {1: 3567.79,  10: 447.11,  100: 79.07,   1000: 36.63,   10000: 20.93},
        100:  {1: 578.80,   10: 116.66,  100: 44.06,   1000: 16.83,   10000: 25.10},
        1000: {1: 144.83,   10: 54.90,   100: 26.28,   1000: 39.95,   10000: 66.17},
    },
    5000: {
        1:    {1: 415503.25, 10: 60597.81, 100: 7499.79, 1000: 6220.59, 10000: 8880.06},
        10:   {1: 75006.28,  10: 9158.03,  100: 987.27,  1000: 1119.77, 10000: 397.47},
        100:  {1: 8902.24,   10: 968.09,   100: 287.86,  1000: 94.30,   10000: 56.96},
        1000: {1: 996.55,    10: 310.64,   100: 96.39,   1000: 59.23,   10000: 184.09},
    },
    10000: {
        1:    {1: 1660459.88, 10: 242309.36, 100: 29464.37, 1000: 19637.07, 10000: 31367.11},
        10:   {1: 298261.44,  10: 33496.76,  100: 3775.99,  1000: 1896.25,  10000: 1811.09},
        100:  {1: 34438.69,   10: 3588.33,   100: 423.97,   1000: 400.87,   10000: 198.84},
        1000: {1: 3732.28,    10: 435.37,    100: 355.90,   1000: 176.52,   10000: 188.23},
    },
}

blocks_list = [1, 10, 100, 1000, 10000]
threads_list = [1, 10, 100, 1000]

os.makedirs('report/img', exist_ok=True)

for N in [1000, 5000, 10000]:
    fig, ax = plt.subplots(figsize=(8, 5))
    markers = ['o', 's', '^', 'D']
    colors  = ['#1f77b4', '#ff7f0e', '#2ca02c', '#d62728']

    for i, t in enumerate(threads_list):
        ys = [data[N][t][b] for b in blocks_list]
        ax.plot(blocks_list, ys, marker=markers[i], color=colors[i],
                linewidth=2, markersize=8,
                label=f'{t} потоков в блоке')

    ax.set_xscale('log')
    ax.set_yscale('log')
    ax.set_xlabel('Число блоков', fontsize=12)
    ax.set_ylabel('Время выполнения, мс', fontsize=12)
    ax.set_title(f'Зависимость времени от числа блоков и потоков, $N = {N}$',
                 fontsize=13)
    ax.grid(True, which='both', linestyle='--', alpha=0.5)
    ax.legend(loc='best', fontsize=10)
    ax.set_xticks(blocks_list)
    ax.set_xticklabels([str(b) for b in blocks_list])

    plt.tight_layout()
    out = f'report/img/plot{N}.png'
    plt.savefig(out, dpi=150)
    plt.close()
    print(f'Saved {out}')
