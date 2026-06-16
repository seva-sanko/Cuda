/* vis.c — генерация PPM-визуализации массива P без перекрытия фигур.
 *
 * Сборка:   gcc -O2 -o vis vis.c -lm
 * Запуск:   ./vis
 * Результат: example.ppm
 */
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
#define N        1600

static void drawLine(int *P, int n, int x0, int y0,
                     int x1, int y1, int val)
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
#define PUT(px,py)                                                  \
    if ((unsigned)(px)<(unsigned)n && (unsigned)(py)<(unsigned)n)   \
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

static void savePPM(const int *P, int n, const char *fname)
{
    FILE *f = fopen(fname, "wb");
    if (!f) { perror(fname); return; }
    fprintf(f, "P6\n%d %d\n255\n", n, n);
    for (int i = 0; i < n*n; i++) {
        unsigned char r, g, b;
        int v = P[i];
        if (v == T_VAL)      { r = 220; g = 30;  b = 30;  }
        else if (v == C_VAL) { r = 30;  g = 80;  b = 220; }
        else                 { r = 245; g = 245; b = 245; }
        fputc(r, f); fputc(g, f); fputc(b, f);
    }
    fclose(f);
    printf("Saved %s (%dx%d)\n", fname, n, n);
}

int main(void)
{
    srand((unsigned)time(NULL));

    int total = N * N;
    int *P = (int *)malloc((size_t)total * sizeof(int));
    if (!P) { fprintf(stderr, "malloc failed\n"); return 1; }

    for (int i = 0; i < total; i++) P[i] = 4 + rand() % 97;

    int margin = CIRCLE_R + T_SIDE + 10;
    int range  = N - 2*margin;
    if (range <= 0) { fprintf(stderr, "N too small\n"); free(P); return 1; }

    /* Размещаем окружности без перекрытий */
    int cx_arr[K2_GEN], cy_arr[K2_GEN], placed = 0;
    int minDC = 2*CIRCLE_R + 10;
    while (placed < K2_GEN) {
        int cx = margin + rand()%range;
        int cy = margin + rand()%range;
        int ok = 1;
        for (int j = 0; j < placed; j++) {
            int dx = cx-cx_arr[j], dy = cy-cy_arr[j];
            if (dx*dx + dy*dy < minDC*minDC) { ok = 0; break; }
        }
        if (ok) {
            cx_arr[placed] = cx; cy_arr[placed] = cy;
            drawCircle(P, N, cx, cy); placed++;
        }
    }

    /* "Радиус" треугольника = T_SIDE/sqrt(3) */
    int triR = (int)(T_SIDE / 1.7320508 + 1);
    int minTT = 2*triR + 10;             /* мин. между треугольниками */
    int minTC = triR + CIRCLE_R + 10;    /* мин. между треуг. и окружностью */

    int tx_arr[K1_GEN], ty_arr[K1_GEN], tplaced = 0;
    int attempts = 0;
    while (tplaced < K1_GEN && attempts < 200000) {
        attempts++;
        int cx = margin + rand()%range;
        int cy = margin + rand()%range;
        int ok = 1;
        for (int j = 0; j < placed; j++) {
            int dx = cx-cx_arr[j], dy = cy-cy_arr[j];
            if (dx*dx + dy*dy < minTC*minTC) { ok = 0; break; }
        }
        if (ok)
            for (int j = 0; j < tplaced; j++) {
                int dx = cx-tx_arr[j], dy = cy-ty_arr[j];
                if (dx*dx + dy*dy < minTT*minTT) { ok = 0; break; }
            }
        if (ok) {
            tx_arr[tplaced] = cx; ty_arr[tplaced] = cy;
            drawTriangle(P, N, cx, cy); tplaced++;
        }
    }
    if (tplaced < K1_GEN)
        fprintf(stderr, "warning: placed only %d/%d triangles\n",
                tplaced, K1_GEN);

    savePPM(P, N, "example.ppm");
    free(P);
    return 0;
}
