#include <cuda_runtime.h>
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <time.h>

#define T_VAL    2
#define C_VAL    3
#define CIRCLE_R 100
#define T_SIDE   120
#define K1_GEN   7
#define K2_GEN   6

/* ── CPU: рисование ──────────────────────────────────────────────────────── */

static void drawLine(int *P, int n,
                     int x0, int y0, int x1, int y1, int val)
{
    int dx = abs(x1-x0), dy = abs(y1-y0);
    int sx = (x0 < x1) ? 1 : -1;
    int sy = (y0 < y1) ? 1 : -1;
    int err = dx - dy;
    for (;;) {
        if ((unsigned)x0 < (unsigned)n && (unsigned)y0 < (unsigned)n)
            P[y0*n + x0] = val;
        if (x0 == x1 && y0 == y1) break;
        int e2 = 2*err;
        if (e2 > -dy) { err -= dy; x0 += sx; }
        if (e2 <  dx) { err += dx; y0 += sy; }
    }
}

static void drawTriangle(int *P, int n, int cx, int cy)
{
    double h = T_SIDE * sqrt(3.0) / 2.0;
    int ax = cx,             ay = cy - (int)round(2*h/3);
    int bx = cx - T_SIDE/2,  by = cy + (int)round(h/3);
    int ex = cx + T_SIDE/2,  ey = by;
    drawLine(P, n, ax, ay, bx, by, T_VAL);
    drawLine(P, n, bx, by, ex, ey, T_VAL);
    drawLine(P, n, ex, ey, ax, ay, T_VAL);
}

static void drawCircle(int *P, int n, int cx, int cy)
{
    int r = CIRCLE_R, x = 0, y = r, d = 3 - 2*r;
#define PUT(px,py) \
    if ((unsigned)(px)<(unsigned)n && (unsigned)(py)<(unsigned)n) \
        P[(py)*n+(px)] = C_VAL
    while (y >= x) {
        PUT(cx+x,cy-y); PUT(cx-x,cy-y);
        PUT(cx+x,cy+y); PUT(cx-x,cy+y);
        PUT(cx+y,cy-x); PUT(cx-y,cy-x);
        PUT(cx+y,cy+x); PUT(cx-y,cy+x);
        if (d < 0) d += 4*x + 6;
        else      { d += 4*(x-y) + 10; y--; }
        x++;
    }
#undef PUT
}

/* ── CUDA ядра (1D индексация) ───────────────────────────────────────────── */

__global__ void kernelCountCorners(const int *P, int n, int total, int *result)
{
    int stride = blockDim.x * gridDim.x;
    for (int tid = blockIdx.x * blockDim.x + threadIdx.x; tid < total; tid += stride) {
        int x = tid % n, y = tid / n;
        if (x < 1 || x >= n-1 || y < 1 || y >= n-1) continue;
        if (P[y*n + x] != T_VAL) continue;

        const int DX[8] = {-1,-1,-1, 0, 1, 1, 1, 0};
        const int DY[8] = {-1, 0, 1, 1, 1, 0,-1,-1};
        int vx[2], vy[2], k = 0;
        for (int i = 0; i < 8; i++) {
            if (P[(y+DY[i])*n + (x+DX[i])] == T_VAL) {
                if (k < 2) { vx[k] = DX[i]; vy[k] = DY[i]; }
                k++;
            }
        }
        if (k == 2 && vx[0]*vx[1] + vy[0]*vy[1] >= 0)
            atomicAdd(result, 1);
    }
}

__global__ void kernelInitLabels(const int *P, int *label, int total)
{
    int stride = blockDim.x * gridDim.x;
    for (int tid = blockIdx.x * blockDim.x + threadIdx.x; tid < total; tid += stride)
        label[tid] = (P[tid] == C_VAL) ? tid : INT_MAX;
}

__global__ void kernelPropagate(const int *P, int *label,
                                int n, int total, int *changed)
{
    int stride = blockDim.x * gridDim.x;
    for (int tid = blockIdx.x * blockDim.x + threadIdx.x; tid < total; tid += stride) {
        if (P[tid] != C_VAL) continue;
        int x = tid % n, y = tid / n;

        for (int dy = -1; dy <= 1; dy++)
            for (int dx = -1; dx <= 1; dx++) {
                int nx = x+dx, ny = y+dy;
                if (nx >= 0 && nx < n && ny >= 0 && ny < n
                        && P[ny*n+nx] == C_VAL) {
                    int nb = label[ny*n+nx];
                    if (nb < label[tid]) {
                        atomicMin(&label[tid], nb);
                        atomicOr(changed, 1);
                    }
                }
            }
    }
}

__global__ void kernelCountRoots(const int *P, const int *label,
                                 int total, int *result)
{
    int stride = blockDim.x * gridDim.x;
    for (int tid = blockIdx.x * blockDim.x + threadIdx.x; tid < total; tid += stride)
        if (P[tid] == C_VAL && label[tid] == tid)
            atomicAdd(result, 1);
}

/* ── main ────────────────────────────────────────────────────────────────── */
int main(int argc, char *argv[])
{
    /* аргументы: N  threadsPerBlock  numBlocks  [K1  K2] */
    int N            = (argc > 1) ? atoi(argv[1]) : 1024;
    int threadsBlock = (argc > 2) ? atoi(argv[2]) : 256;
    int numBlocks    = (argc > 3) ? atoi(argv[3]) : 0;   /* 0 = авто */
    int K1_GEN_RT    = (argc > 4) ? atoi(argv[4]) : K1_GEN;
    int K2_GEN_RT    = (argc > 5) ? atoi(argv[5]) : K2_GEN;

    int total = N * N;
    /* авто: ровно покрыть весь массив */
    if (numBlocks <= 0)
        numBlocks = (total + threadsBlock - 1) / threadsBlock;

    srand((unsigned)time(NULL));

    size_t bytes = (size_t)total * sizeof(int);
    int *h_P = (int *)malloc(bytes);
    if (!h_P) { fprintf(stderr, "malloc failed\n"); return 1; }

    for (int i = 0; i < total; i++)
        h_P[i] = 4 + rand() % 97;

    int margin = CIRCLE_R + T_SIDE + 10;
    int range  = N - 2*margin;
    if (range <= 0 && (K1_GEN_RT > 0 || K2_GEN_RT > 0)) {
        fprintf(stderr, "N=%d слишком мало для фигур\n", N);
        free(h_P); return 1;
    }

    /* окружности без перекрытий (сначала окружности — у них больший радиус) */
    int *cx_arr = NULL, *cy_arr = NULL;
    int placed = 0;
    if (K2_GEN_RT > 0) {
        cx_arr = (int *)malloc(K2_GEN_RT * sizeof(int));
        cy_arr = (int *)malloc(K2_GEN_RT * sizeof(int));
        int minDC = 2*CIRCLE_R + 10;
        int attempts = 0;
        while (placed < K2_GEN_RT && attempts < 10000000) {
            attempts++;
            int cx = margin + rand()%range, cy = margin + rand()%range;
            int ok = 1;
            for (int j = 0; j < placed; j++) {
                int dx = cx-cx_arr[j], dy = cy-cy_arr[j];
                if (dx*dx+dy*dy < minDC*minDC) { ok=0; break; }
            }
            if (ok) { cx_arr[placed]=cx; cy_arr[placed]=cy;
                      drawCircle(h_P,N,cx,cy); placed++; }
        }
        if (placed < K2_GEN_RT)
            fprintf(stderr, "warning: placed only %d/%d circles\n",
                    placed, K2_GEN_RT);
    }

    /* треугольники без пересечения с окружностями и друг с другом */
    if (K1_GEN_RT > 0) {
        int triR = (int)(T_SIDE / 1.7320508 + 1);
        int minTT = 2*triR + 10;
        int minTC = triR + CIRCLE_R + 10;
        int *tx_arr = (int *)malloc(K1_GEN_RT * sizeof(int));
        int *ty_arr = (int *)malloc(K1_GEN_RT * sizeof(int));
        int tplaced = 0;
        int attempts = 0;
        while (tplaced < K1_GEN_RT && attempts < 10000000) {
            attempts++;
            int cx = margin + rand()%range, cy = margin + rand()%range;
            int ok = 1;
            for (int j = 0; j < placed; j++) {
                int dx = cx-cx_arr[j], dy = cy-cy_arr[j];
                if (dx*dx+dy*dy < minTC*minTC) { ok=0; break; }
            }
            if (ok) for (int j = 0; j < tplaced; j++) {
                int dx = cx-tx_arr[j], dy = cy-ty_arr[j];
                if (dx*dx+dy*dy < minTT*minTT) { ok=0; break; }
            }
            if (ok) { tx_arr[tplaced]=cx; ty_arr[tplaced]=cy;
                      drawTriangle(h_P,N,cx,cy); tplaced++; }
        }
        if (tplaced < K1_GEN_RT)
            fprintf(stderr, "warning: placed only %d/%d triangles\n",
                    tplaced, K1_GEN_RT);
        free(tx_arr); free(ty_arr);
    }
    if (cx_arr) { free(cx_arr); free(cy_arr); }

    /* --- GPU --- */
    int *d_P, *d_label, *d_corners, *d_K2, *d_changed;
    cudaMalloc(&d_P,       bytes);
    cudaMalloc(&d_label,   bytes);
    cudaMalloc(&d_corners, sizeof(int));
    cudaMalloc(&d_K2,      sizeof(int));
    cudaMalloc(&d_changed, sizeof(int));

    cudaMemcpy(d_P, h_P, bytes, cudaMemcpyHostToDevice);
    cudaMemset(d_corners, 0, sizeof(int));
    cudaMemset(d_K2,      0, sizeof(int));

    /* CUDA Events для замера времени */
    cudaEvent_t t0, t1;
    cudaEventCreate(&t0);
    cudaEventCreate(&t1);

    cudaEventRecord(t0);

    /* K1 */
    kernelCountCorners<<<numBlocks, threadsBlock>>>(d_P, N, total, d_corners);

    /* K2: label propagation */
    kernelInitLabels<<<numBlocks, threadsBlock>>>(d_P, d_label, total);
    cudaDeviceSynchronize();

    int changed;
    do {
        cudaMemset(d_changed, 0, sizeof(int));
        kernelPropagate<<<numBlocks, threadsBlock>>>(d_P, d_label, N, total,
                                                     d_changed);
        cudaDeviceSynchronize();
        cudaMemcpy(&changed, d_changed, sizeof(int), cudaMemcpyDeviceToHost);
    } while (changed);

    kernelCountRoots<<<numBlocks, threadsBlock>>>(d_P, d_label, total, d_K2);
    cudaDeviceSynchronize();

    cudaEventRecord(t1);
    cudaEventSynchronize(t1);

    float ms = 0;
    cudaEventElapsedTime(&ms, t0, t1);

    int corners, K2;
    cudaMemcpy(&corners, d_corners, sizeof(int), cudaMemcpyDeviceToHost);
    cudaMemcpy(&K2,      d_K2,      sizeof(int), cudaMemcpyDeviceToHost);

    printf("N=%d  blocks=%d  threads=%d  K1gen=%d  K2gen=%d  "
           "K1=%d  K2=%d  time=%.3f ms\n",
           N, numBlocks, threadsBlock, K1_GEN_RT, K2_GEN_RT,
           corners/3, K2, ms);

    cudaEventDestroy(t0); cudaEventDestroy(t1);
    cudaFree(d_P); cudaFree(d_label);
    cudaFree(d_corners); cudaFree(d_K2); cudaFree(d_changed);
    free(h_P);
    return 0;
}
