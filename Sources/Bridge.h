#ifndef BRIDGE_H
#define BRIDGE_H

#include <stdint.h>
#include <stdbool.h>

typedef struct {
    // Static hardware info
    char cpuBrand[96];
    int totalCores;
    int pCores;
    int eCores;
    uint64_t totalRAMBytes;

    // CPU metrics (0..100)
    double cpuTotalPercent;
    double cpuUserPercent;
    double cpuSysPercent;

    // GPU metrics
    double gpuUtilPercent;
    double gpuRenderPercent;
    double gpuTilerPercent;
    uint64_t gpuInUseBytes;

    // RAM metrics
    uint64_t ramUsedBytes;
    uint64_t ramAppBytes;
    uint64_t ramWiredBytes;
    uint64_t ramCompressedBytes;
    double ramPercent;

    // Temperature metrics (Celsius, <= 0 if unavailable)
    double cpuTempAvg;
    double cpuTempMax;
    double gpuTempAvg;
    double ssdTemp;
    double batteryTemp;

    // Battery & Power telemetry
    bool hasBattery;
    bool isExternalPower;
    bool isCharging;
    bool isFullyCharged;
    int batteryPercent;         // 0..100 (UI percentage)
    int rawCurrentmAh;          // Coulomb counter current mAh; -1 if unavailable
    int rawMaxmAh;              // Full charge capacity mAh
    double systemPowerWatts;    // Real-time system load in Watts; -1 if unavailable
    double batteryPowerWatts;   // Battery discharge (>0) or charge (<0) Watts
} SystemSnapshot;

#define MAX_TOP_RAM_APPS 20

typedef struct {
    char name[96];
    char appPath[384];
    uint64_t footprintBytes;
    int processCount;
} AppRAMEntry;

void sensors_init(void);
void sensors_cleanup(void);
void sensors_poll(SystemSnapshot *out, bool pollGPU, bool pollTemp);
int sensors_top_ram_apps(AppRAMEntry *outList, int maxCount);

#endif
