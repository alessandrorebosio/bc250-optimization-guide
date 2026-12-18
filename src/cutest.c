// BC-250 CU test: measures FP32 throughput (how many CUs really work) and
// checks that the GPU results are bit-identical to a CPU reference.
//
// Build:  gcc -O2 -o cutest cutest.c -lOpenCL -lm -pthread     (or: make build)
// Usage:  cutest [minutes]        (default 5)
// Exit:   0 = all results correct, 1 = OpenCL/setup error, 2 = wrong results
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <math.h>
#include <time.h>
#include <pthread.h>

typedef int32_t cl_int; typedef uint32_t cl_uint; typedef uint64_t cl_ulong;
typedef void *cl_platform_id, *cl_device_id, *cl_context, *cl_command_queue,
             *cl_mem, *cl_program, *cl_kernel, *cl_event;
#define CL_DEVICE_TYPE_GPU (1<<2)
#define CL_MEM_WRITE_ONLY (1<<1)
cl_int clGetPlatformIDs(cl_uint, cl_platform_id*, cl_uint*);
cl_int clGetDeviceIDs(cl_platform_id, cl_ulong, cl_uint, cl_device_id*, cl_uint*);
cl_context clCreateContext(void*, cl_uint, const cl_device_id*, void*, void*, cl_int*);
cl_command_queue clCreateCommandQueue(cl_context, cl_device_id, cl_ulong, cl_int*);
cl_mem clCreateBuffer(cl_context, cl_ulong, size_t, void*, cl_int*);
cl_program clCreateProgramWithSource(cl_context, cl_uint, const char**, const size_t*, cl_int*);
cl_int clBuildProgram(cl_program, cl_uint, const cl_device_id*, const char*, void*, void*);
cl_int clGetProgramBuildInfo(cl_program, cl_device_id, cl_uint, size_t, void*, size_t*);
cl_kernel clCreateKernel(cl_program, const char*, cl_int*);
cl_int clSetKernelArg(cl_kernel, cl_uint, size_t, const void*);
cl_int clEnqueueNDRangeKernel(cl_command_queue, cl_kernel, cl_uint, const size_t*, const size_t*,
                              const size_t*, cl_uint, const cl_event*, cl_event*);
cl_int clEnqueueReadBuffer(cl_command_queue, cl_mem, cl_uint, size_t, size_t, void*, cl_uint,
                           const cl_event*, cl_event*);
cl_int clFinish(cl_command_queue);

static const char *SRC =
"__kernel void bench(__global float* o, int it){\n"
"  float b=1.0000001f,c=-1e-7f; float x0=get_global_id(0)*1e-9f,x1=x0+1,x2=x0+2,x3=x0+3,\n"
"  x4=x0+4,x5=x0+5,x6=x0+6,x7=x0+7;\n"
"  for(int i=0;i<it;i++){x0=fma(x0,b,c);x1=fma(x1,b,c);x2=fma(x2,b,c);x3=fma(x3,b,c);\n"
"   x4=fma(x4,b,c);x5=fma(x5,b,c);x6=fma(x6,b,c);x7=fma(x7,b,c);}\n"
"  o[get_global_id(0)]=x0+x1+x2+x3+x4+x5+x6+x7;}\n"
"__kernel void check(__global uint* o, uint it){\n"
"  uint g=get_global_id(0); uint x=g*2654435761u+1u, y=g^0x9e3779b9u; float f=(float)g*1e-6f;\n"
"  for(uint i=0;i<it;i++){ x^=x<<13; x^=x>>17; x^=x<<5; y=y*1664525u+1013904223u+x;\n"
"    f=fma(f,1.0000003f,(float)(x&1023u)*1e-7f); if(f>1e6f) f*=1e-6f; }\n"
"  o[g]=x ^ (y*3u) ^ as_uint(f);}\n";

#define NCHK (1u<<20)
#define ITCHK 3000u
static uint32_t *ref;

static void *ref_thread(void *arg) {
    int t = (int)(intptr_t)arg;
    for (uint32_t g = t; g < NCHK; g += 12) {
        uint32_t x = g*2654435761u+1u, y = g^0x9e3779b9u; float f = (float)g*1e-6f;
        for (uint32_t i = 0; i < ITCHK; i++) {
            x^=x<<13; x^=x>>17; x^=x<<5; y=y*1664525u+1013904223u+x;
            f = fmaf(f, 1.0000003f, (float)(x&1023u)*1e-7f); if (f > 1e6f) f *= 1e-6f;
        }
        uint32_t fb; memcpy(&fb, &f, 4); ref[g] = x ^ (y*3u) ^ fb;
    }
    return NULL;
}

static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+t.tv_nsec*1e-9;}
static int gpu_mhz(void){
    FILE *f = popen("cat /sys/class/drm/card*/device/hwmon/hwmon*/freq1_input 2>/dev/null | head -1", "r");
    long v = 0; if (f) { if (fscanf(f, "%ld", &v) != 1) v = 0; pclose(f); } return (int)(v/1000000);
}
#define CK(e) do{ if((err=(e))!=0){fprintf(stderr,"OpenCL error %d at line %d\n",err,__LINE__);return 1;} }while(0)

int main(int argc, char **argv) {
    int minutes = argc > 1 ? atoi(argv[1]) : 5;
    cl_int err; cl_platform_id p; cl_device_id d;
    CK(clGetPlatformIDs(1, &p, NULL)); CK(clGetDeviceIDs(p, CL_DEVICE_TYPE_GPU, 1, &d, NULL));
    cl_context ctx = clCreateContext(NULL, 1, &d, NULL, NULL, &err); CK(err);
    cl_command_queue q = clCreateCommandQueue(ctx, d, 0, &err); CK(err);
    cl_program prog = clCreateProgramWithSource(ctx, 1, &SRC, NULL, &err); CK(err);
    if (clBuildProgram(prog, 1, &d, "", NULL, NULL)) {
        char log[8192]; clGetProgramBuildInfo(prog, d, 0x1183, sizeof log, log, NULL);
        fprintf(stderr, "build failed:\n%s\n", log); return 1;
    }
    cl_kernel kb = clCreateKernel(prog, "bench", &err); CK(err);
    cl_kernel kc = clCreateKernel(prog, "check", &err); CK(err);

    // ---- 1. Throughput ----
    size_t nb = 1u<<22; int it = 2048;
    cl_mem ob = clCreateBuffer(ctx, CL_MEM_WRITE_ONLY, nb*4, NULL, &err); CK(err);
    CK(clSetKernelArg(kb, 0, sizeof ob, &ob)); CK(clSetKernelArg(kb, 1, 4, &it));
    double t0 = now();               // warm-up: lets the clock reach its maximum
    while (now() - t0 < 3) { CK(clEnqueueNDRangeKernel(q, kb, 1, NULL, &nb, NULL, 0, NULL, NULL)); CK(clFinish(q)); }
    int runs = 30; t0 = now();
    for (int r = 0; r < runs; r++) CK(clEnqueueNDRangeKernel(q, kb, 1, NULL, &nb, NULL, 0, NULL, NULL));
    CK(clFinish(q)); double dt = now() - t0; int mhz = gpu_mhz();
    double tflops = (double)nb*it*8*2*runs / dt / 1e12;
    printf("Throughput FP32 : %.2f TFLOPS  (GPU at ~%d MHz)\n", tflops, mhz);
    if (mhz > 0) {
        double cu = tflops*1e12 / (128.0 * mhz * 1e6);
        printf("Effective CUs   : ~%.1f  (24 = stock, 40 = all unlocked)\n", cu);
    }

    // ---- 2. Correctness ----
    printf("Computing CPU reference...\n"); fflush(stdout);
    ref = malloc(NCHK*4); uint32_t *out = malloc(NCHK*4);
    pthread_t th[12]; for (int t = 0; t < 12; t++) pthread_create(&th[t], NULL, ref_thread, (void*)(intptr_t)t);
    for (int t = 0; t < 12; t++) pthread_join(th[t], NULL);
    cl_mem oc = clCreateBuffer(ctx, CL_MEM_WRITE_ONLY, NCHK*4, NULL, &err); CK(err);
    cl_uint itc = ITCHK; size_t nc = NCHK;
    CK(clSetKernelArg(kc, 0, sizeof oc, &oc)); CK(clSetKernelArg(kc, 1, 4, &itc));
    printf("Stability test for %d minutes (Ctrl+C to stop)...\n", minutes); fflush(stdout);
    long pass = 0, bad_pass = 0, bad_tot = 0; t0 = now(); double last = t0;
    while (now() - t0 < minutes*60.0) {
        CK(clEnqueueNDRangeKernel(q, kc, 1, NULL, &nc, NULL, 0, NULL, NULL));
        CK(clEnqueueReadBuffer(q, oc, 1, 0, NCHK*4, out, 0, NULL, NULL));
        long bad = 0; long first = -1;
        for (uint32_t i = 0; i < NCHK; i++) if (out[i] != ref[i]) { if (first < 0) first = i; bad++; }
        pass++;
        if (bad) { bad_pass++; bad_tot += bad;
            printf("  ERROR pass %ld: %ld wrong values (first workgroup %ld)\n", pass, bad, first/256); fflush(stdout); }
        if (now() - last > 30) { last = now();
            printf("  %3.0fs  pass %ld  errors %ld  GPU %d MHz\n", now()-t0, pass, bad_tot, gpu_mhz()); fflush(stdout); }
    }
    printf("\nRESULT: %ld passes, %ld with errors, %ld wrong values -> %s\n", pass, bad_pass, bad_tot,
           bad_tot ? "UNSTABLE (some unlocked CU is defective)" : "OK, all CUs compute correctly");
    return bad_tot ? 2 : 0;
}
