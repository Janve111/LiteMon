#include "Bridge.h"
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/ps/IOPowerSources.h>
#include <IOKit/ps/IOPSKeys.h>
#include <mach/mach.h>
#include <mach/processor_info.h>
#include <mach/mach_host.h>
#include <sys/sysctl.h>
#include <sys/resource.h>
#include <libproc.h>
#include <stdlib.h>
#include <string.h>

typedef struct __IOHIDEventSystemClient *IOHIDEventSystemClientRef;
typedef struct __IOHIDServiceClient *IOHIDServiceClientRef;
typedef struct __IOHIDEvent *IOHIDEventRef;

extern IOHIDEventSystemClientRef IOHIDEventSystemClientCreate(CFAllocatorRef allocator);
extern int IOHIDEventSystemClientSetMatching(IOHIDEventSystemClientRef client, CFDictionaryRef match);
extern CFArrayRef IOHIDEventSystemClientCopyServices(IOHIDEventSystemClientRef client);
extern CFTypeRef IOHIDServiceClientCopyProperty(IOHIDServiceClientRef service, CFStringRef key);
extern IOHIDEventRef IOHIDServiceClientCopyEvent(IOHIDServiceClientRef service, int64_t type, int32_t options, int64_t timeout);
extern double IOHIDEventGetFloatValue(IOHIDEventRef event, int32_t field);

#define MAX_CATEGORY_SENSORS 64

static char g_cpuBrand[96] = "Apple Silicon";
static int g_totalCores = 0;
static int g_pCores = 0;
static int g_eCores = 0;
static uint64_t g_totalRAMBytes = 0;

// Previous CPU ticks for delta calculation
static uint64_t g_prevUser = 0;
static uint64_t g_prevSys = 0;
static uint64_t g_prevIdle = 0;
static bool g_hasPrevCPU = false;

// Cached GPU & Battery IOKit service entries
static io_registry_entry_t g_gpuEntry = IO_OBJECT_NULL;
static io_registry_entry_t g_batteryEntry = IO_OBJECT_NULL;

// Cached HID temperature clients
static IOHIDEventSystemClientRef g_hidClient = NULL;
static CFArrayRef g_hidServices = NULL;

static IOHIDServiceClientRef g_cpuSensors[MAX_CATEGORY_SENSORS];
static int g_cpuSensorCount = 0;

static IOHIDServiceClientRef g_gpuSensors[MAX_CATEGORY_SENSORS];
static int g_gpuSensorCount = 0;

static IOHIDServiceClientRef g_ssdSensors[MAX_CATEGORY_SENSORS];
static int g_ssdSensorCount = 0;

static IOHIDServiceClientRef g_batSensors[MAX_CATEGORY_SENSORS];
static int g_batSensorCount = 0;

static bool str_contains(const char *haystack, const char *needle) {
    return haystack && needle && strstr(haystack, needle) != NULL;
}

static void init_hid_sensors(void) {
    g_hidClient = IOHIDEventSystemClientCreate(kCFAllocatorDefault);
    if (!g_hidClient) return;

    int page = 0xff00;
    int usage = 5;
    CFNumberRef pageNum = CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &page);
    CFNumberRef usageNum = CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &usage);
    const void *keys[2] = { CFSTR("PrimaryUsagePage"), CFSTR("PrimaryUsage") };
    const void *vals[2] = { pageNum, usageNum };
    CFDictionaryRef match = CFDictionaryCreate(
        kCFAllocatorDefault, keys, vals, 2,
        &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks
    );
    IOHIDEventSystemClientSetMatching(g_hidClient, match);
    CFRelease(match);
    CFRelease(pageNum);
    CFRelease(usageNum);

    g_hidServices = IOHIDEventSystemClientCopyServices(g_hidClient);
    if (!g_hidServices) return;

    CFIndex count = CFArrayGetCount(g_hidServices);
    for (CFIndex i = 0; i < count; i++) {
        IOHIDServiceClientRef svc = (IOHIDServiceClientRef)CFArrayGetValueAtIndex(g_hidServices, i);
        CFTypeRef prop = IOHIDServiceClientCopyProperty(svc, CFSTR("Product"));
        if (!prop || CFGetTypeID(prop) != CFStringGetTypeID()) {
            if (prop) CFRelease(prop);
            continue;
        }
        char name[128] = {0};
        CFStringGetCString((CFStringRef)prop, name, sizeof(name), kCFStringEncodingUTF8);
        CFRelease(prop);

        // Exclude fixed calibration constants
        if (str_contains(name, "tcal")) continue;

        if (str_contains(name, "tdie") ||
            str_contains(name, "TP0s") || str_contains(name, "TP1s") || str_contains(name, "TP2s") ||
            str_contains(name, "pACC") || str_contains(name, "eACC")) {
            if (g_cpuSensorCount < MAX_CATEGORY_SENSORS) {
                g_cpuSensors[g_cpuSensorCount++] = svc;
            }
        } else if (str_contains(name, "TP1g") || str_contains(name, "TP2g") ||
                   str_contains(name, "TP3g") || str_contains(name, "TP4g") ||
                   str_contains(name, "GPU MTR")) {
            if (g_gpuSensorCount < MAX_CATEGORY_SENSORS) {
                g_gpuSensors[g_gpuSensorCount++] = svc;
            }
        } else if (str_contains(name, "NAND")) {
            if (g_ssdSensorCount < MAX_CATEGORY_SENSORS) {
                g_ssdSensors[g_ssdSensorCount++] = svc;
            }
        } else if (str_contains(name, "gas gauge battery")) {
            if (g_batSensorCount < MAX_CATEGORY_SENSORS) {
                g_batSensors[g_batSensorCount++] = svc;
            }
        }
    }
}

void sensors_init(void) {
    size_t sz = sizeof(g_cpuBrand) - 1;
    if (sysctlbyname("machdep.cpu.brand_string", g_cpuBrand, &sz, NULL, 0) != 0) {
        strncpy(g_cpuBrand, "Apple Silicon", sizeof(g_cpuBrand) - 1);
    }

    sz = sizeof(g_totalCores);
    sysctlbyname("hw.ncpu", &g_totalCores, &sz, NULL, 0);

    sz = sizeof(g_pCores);
    sysctlbyname("hw.perflevel0.physicalcpu", &g_pCores, &sz, NULL, 0);

    sz = sizeof(g_eCores);
    sysctlbyname("hw.perflevel1.physicalcpu", &g_eCores, &sz, NULL, 0);

    sz = sizeof(g_totalRAMBytes);
    sysctlbyname("hw.memsize", &g_totalRAMBytes, &sz, NULL, 0);

    // Cache GPU IOAccelerator entry once
    io_iterator_t iter = IO_OBJECT_NULL;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iter) == KERN_SUCCESS) {
        io_object_t entry = IOIteratorNext(iter);
        if (entry != IO_OBJECT_NULL) {
            g_gpuEntry = entry; // Keep retained
        }
        IOObjectRelease(iter);
    }

    // Cache AppleSmartBattery entry once
    g_batteryEntry = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"));

    init_hid_sensors();

    // Prime initial CPU ticks so the very first UI display has a baseline
    SystemSnapshot dummy;
    sensors_poll(&dummy, false, false);
}

void sensors_cleanup(void) {
    if (g_gpuEntry != IO_OBJECT_NULL) {
        IOObjectRelease(g_gpuEntry);
        g_gpuEntry = IO_OBJECT_NULL;
    }
    if (g_batteryEntry != IO_OBJECT_NULL) {
        IOObjectRelease(g_batteryEntry);
        g_batteryEntry = IO_OBJECT_NULL;
    }
    if (g_hidServices) {
        CFRelease(g_hidServices);
        g_hidServices = NULL;
    }
    if (g_hidClient) {
        CFRelease(g_hidClient);
        g_hidClient = NULL;
    }
}

static double read_sensor_group(IOHIDServiceClientRef *list, int count, double *outMax) {
    double sum = 0.0;
    double maxVal = 0.0;
    int valid = 0;
    for (int i = 0; i < count; i++) {
        IOHIDEventRef ev = IOHIDServiceClientCopyEvent(list[i], 15, 0, 0);
        if (ev) {
            double v = IOHIDEventGetFloatValue(ev, (15 << 16));
            CFRelease(ev);
            if (v > 5.0 && v < 130.0) {
                sum += v;
                if (v > maxVal) maxVal = v;
                valid++;
            }
        }
    }
    if (outMax) *outMax = (valid > 0) ? maxVal : 0.0;
    return (valid > 0) ? (sum / valid) : 0.0;
}

static int64_t dict_get_int64(CFDictionaryRef dict, CFStringRef key) {
    CFTypeRef val = CFDictionaryGetValue(dict, key);
    if (val && CFGetTypeID(val) == CFNumberGetTypeID()) {
        int64_t num = 0;
        if (CFNumberGetValue((CFNumberRef)val, kCFNumberSInt64Type, &num)) {
            return num;
        }
    }
    return 0;
}

static bool dict_get_bool(CFDictionaryRef dict, CFStringRef key) {
    CFTypeRef val = CFDictionaryGetValue(dict, key);
    if (!val) return false;
    if (CFGetTypeID(val) == CFBooleanGetTypeID()) {
        return CFBooleanGetValue((CFBooleanRef)val);
    }
    if (CFGetTypeID(val) == CFNumberGetTypeID()) {
        int64_t num = 0;
        if (CFNumberGetValue((CFNumberRef)val, kCFNumberSInt64Type, &num)) {
            return num != 0;
        }
    }
    return false;
}

void sensors_poll(SystemSnapshot *out, bool pollGPU, bool pollTemp) {
    if (!out) return;
    memset(out, 0, sizeof(SystemSnapshot));
    out->rawCurrentmAh = -1;
    out->systemPowerWatts = -1.0;

    strncpy(out->cpuBrand, g_cpuBrand, sizeof(out->cpuBrand) - 1);
    out->totalCores = g_totalCores;
    out->pCores = g_pCores;
    out->eCores = g_eCores;
    out->totalRAMBytes = g_totalRAMBytes;

    // 1. CPU Load via Mach host_processor_info
    natural_t numCPUs = 0;
    processor_info_array_t cpuInfo = NULL;
    mach_msg_type_number_t numCPUInfo = 0;
    if (host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &numCPUs, &cpuInfo, &numCPUInfo) == KERN_SUCCESS && cpuInfo) {
        uint64_t totalUser = 0, totalSys = 0, totalIdle = 0;
        for (natural_t i = 0; i < numCPUs; i++) {
            size_t base = (size_t)CPU_STATE_MAX * i;
            totalUser += (uint64_t)cpuInfo[base + CPU_STATE_USER] + (uint64_t)cpuInfo[base + CPU_STATE_NICE];
            totalSys  += (uint64_t)cpuInfo[base + CPU_STATE_SYSTEM];
            totalIdle += (uint64_t)cpuInfo[base + CPU_STATE_IDLE];
        }
        vm_deallocate(mach_task_self(), (vm_address_t)cpuInfo, sizeof(integer_t) * numCPUInfo);

        if (g_hasPrevCPU) {
            uint64_t dUser = (totalUser >= g_prevUser) ? (totalUser - g_prevUser) : 0;
            uint64_t dSys  = (totalSys  >= g_prevSys)  ? (totalSys  - g_prevSys)  : 0;
            uint64_t dIdle = (totalIdle >= g_prevIdle) ? (totalIdle - g_prevIdle) : 0;
            uint64_t dAll  = dUser + dSys + dIdle;
            if (dAll > 0) {
                out->cpuUserPercent  = (double)dUser * 100.0 / (double)dAll;
                out->cpuSysPercent   = (double)dSys  * 100.0 / (double)dAll;
                out->cpuTotalPercent = (double)(dUser + dSys) * 100.0 / (double)dAll;
            }
        }
        g_prevUser = totalUser;
        g_prevSys  = totalSys;
        g_prevIdle = totalIdle;
        g_hasPrevCPU = true;
    }

    // 2. RAM via Mach host_statistics64 (matches macOS Activity Monitor)
    vm_statistics64_data_t vmStats;
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    if (host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&vmStats, &count) == KERN_SUCCESS) {
        uint64_t pageSize = (uint64_t)vm_kernel_page_size;
        uint64_t appPages = (vmStats.internal_page_count > vmStats.purgeable_count)
                            ? (vmStats.internal_page_count - vmStats.purgeable_count)
                            : 0;
        out->ramAppBytes        = appPages * pageSize;
        out->ramWiredBytes      = (uint64_t)vmStats.wire_count * pageSize;
        out->ramCompressedBytes = (uint64_t)vmStats.compressor_page_count * pageSize;
        uint64_t used = out->ramAppBytes + out->ramWiredBytes + out->ramCompressedBytes;
        if (g_totalRAMBytes > 0 && used > g_totalRAMBytes) {
            used = g_totalRAMBytes;
        }
        out->ramUsedBytes = used;
        if (g_totalRAMBytes > 0) {
            out->ramPercent = (double)used * 100.0 / (double)g_totalRAMBytes;
        }
    }

    // 3. GPU via cached IOAccelerator entry
    if (pollGPU && g_gpuEntry != IO_OBJECT_NULL) {
        CFTypeRef perfRef = IORegistryEntryCreateCFProperty(g_gpuEntry, CFSTR("PerformanceStatistics"), kCFAllocatorDefault, 0);
        if (perfRef) {
            if (CFGetTypeID(perfRef) == CFDictionaryGetTypeID()) {
                CFDictionaryRef dict = (CFDictionaryRef)perfRef;
                int64_t devUtil    = dict_get_int64(dict, CFSTR("Device Utilization %"));
                int64_t renderUtil = dict_get_int64(dict, CFSTR("Renderer Utilization %"));
                int64_t tilerUtil  = dict_get_int64(dict, CFSTR("Tiler Utilization %"));
                int64_t inUseMem   = dict_get_int64(dict, CFSTR("In use system memory"));
                out->gpuUtilPercent   = (double)(devUtil < 0 ? 0 : (devUtil > 100 ? 100 : devUtil));
                out->gpuRenderPercent = (double)(renderUtil < 0 ? 0 : (renderUtil > 100 ? 100 : renderUtil));
                out->gpuTilerPercent  = (double)(tilerUtil < 0 ? 0 : (tilerUtil > 100 ? 100 : tilerUtil));
                out->gpuInUseBytes    = (inUseMem > 0) ? (uint64_t)inUseMem : 0;
            }
            CFRelease(perfRef);
        }
    }

    // 4. Temperatures via cached IOHIDServiceClient handles
    if (pollTemp) {
        double cpuMax = 0.0;
        out->cpuTempAvg  = read_sensor_group(g_cpuSensors, g_cpuSensorCount, &cpuMax);
        out->cpuTempMax  = cpuMax;
        out->gpuTempAvg  = read_sensor_group(g_gpuSensors, g_gpuSensorCount, NULL);
        if (out->gpuTempAvg <= 0.0) {
            out->gpuTempAvg = out->cpuTempAvg;
        }
        out->ssdTemp     = read_sensor_group(g_ssdSensors, g_ssdSensorCount, NULL);
        out->batteryTemp = read_sensor_group(g_batSensors, g_batSensorCount, NULL);
    }

    // 5. Battery & Power Telemetry via cached AppleSmartBattery + IOPowerSources
    if (g_batteryEntry != IO_OBJECT_NULL) {
        CFMutableDictionaryRef bProps = NULL;
        if (IORegistryEntryCreateCFProperties(g_batteryEntry, &bProps, kCFAllocatorDefault, 0) == KERN_SUCCESS && bProps) {
            out->hasBattery      = true;
            out->isExternalPower = dict_get_bool(bProps, CFSTR("ExternalConnected"));
            out->isCharging      = dict_get_bool(bProps, CFSTR("IsCharging"));
            out->isFullyCharged  = dict_get_bool(bProps, CFSTR("FullyCharged"));

            int64_t sbCur  = dict_get_int64(bProps, CFSTR("CurrentCapacity"));
            int64_t sbMax  = dict_get_int64(bProps, CFSTR("MaxCapacity"));
            int64_t rawCur = dict_get_int64(bProps, CFSTR("AppleRawCurrentCapacity"));
            int64_t rawMax = dict_get_int64(bProps, CFSTR("AppleRawMaxCapacity"));
            int64_t voltMV = dict_get_int64(bProps, CFSTR("Voltage"));
            // Registry values may encode negative current as unsigned 32/64-bit integers.
            CFTypeRef instant = CFDictionaryGetValue(bProps, CFSTR("InstantAmperage"));
            int32_t ampMA = (int32_t)dict_get_int64(bProps,
                instant ? CFSTR("InstantAmperage") : CFSTR("Amperage"));

            if (sbCur >= 0 && sbMax > 0) {
                int64_t pct = (sbCur * 100 + sbMax / 2) / sbMax;
                out->batteryPercent = (int)(pct > 100 ? 100 : pct);
            } else if (rawMax > 0 && rawCur >= 0) {
                int pct = (int)((rawCur * 100 + rawMax / 2) / rawMax);
                out->batteryPercent = pct > 100 ? 100 : pct;
            }
            out->rawCurrentmAh = (CFDictionaryContainsKey(bProps, CFSTR("AppleRawCurrentCapacity")) &&
                                  rawCur >= 0 && rawCur <= INT32_MAX) ? (int)rawCur : -1;
            out->rawMaxmAh     = (rawMax > 0 && rawMax <= INT32_MAX) ? (int)rawMax : 0;

            if (voltMV > 0 && voltMV < 100000 && ampMA > -100000 && ampMA < 100000) {
                // Discharge (>0 W) when ampMA < 0; Charge (<0 W) when ampMA > 0
                out->batteryPowerWatts = ((double)voltMV * (double)(-ampMA)) / 1000000.0;
            }

            CFTypeRef ptdRef = CFDictionaryGetValue(bProps, CFSTR("PowerTelemetryData"));
            if (ptdRef && CFGetTypeID(ptdRef) == CFDictionaryGetTypeID()) {
                int64_t sysLoadMW = dict_get_int64((CFDictionaryRef)ptdRef, CFSTR("SystemLoad"));
                if (CFDictionaryContainsKey((CFDictionaryRef)ptdRef, CFSTR("SystemLoad")) &&
                    sysLoadMW >= 0 && sysLoadMW < 500000) {
                    out->systemPowerWatts = (double)sysLoadMW / 1000.0;
                }
            }
            if (out->systemPowerWatts < 0.0 && out->batteryPowerWatts > 0.0) {
                out->systemPowerWatts = out->batteryPowerWatts;
            }

            CFRelease(bProps);
        }
    }

    // Refine UI battery percentage with IOPowerSources (matches macOS menu bar battery % exactly)
    CFTypeRef psBlob = IOPSCopyPowerSourcesInfo();
    if (psBlob) {
        CFArrayRef psList = IOPSCopyPowerSourcesList(psBlob);
        if (psList) {
            for (CFIndex i = 0; i < CFArrayGetCount(psList); i++) {
                CFDictionaryRef psDesc = IOPSGetPowerSourceDescription(psBlob, CFArrayGetValueAtIndex(psList, i));
                if (!psDesc) continue;
                CFTypeRef type = CFDictionaryGetValue(psDesc, CFSTR(kIOPSTypeKey));
                if (!type || !CFEqual(type, CFSTR(kIOPSInternalBatteryType))) continue;
                if (!dict_get_bool(psDesc, CFSTR(kIOPSIsPresentKey))) continue;
                out->hasBattery = true;
                out->isCharging = dict_get_bool(psDesc, CFSTR(kIOPSIsChargingKey));
                CFTypeRef state = CFDictionaryGetValue(psDesc, CFSTR(kIOPSPowerSourceStateKey));
                out->isExternalPower = state && CFEqual(state, CFSTR(kIOPSACPowerValue));
                int64_t uiCap = dict_get_int64(psDesc, CFSTR(kIOPSCurrentCapacityKey));
                int64_t uiMax = dict_get_int64(psDesc, CFSTR(kIOPSMaxCapacityKey));
                if (uiMax > 0 && uiCap >= 0) {
                    int pct = (int)((uiCap * 100 + uiMax / 2) / uiMax);
                    out->batteryPercent = (pct < 0) ? 0 : (pct > 100 ? 100 : pct);
                }
                break;
            }
        }
        if (psList) CFRelease(psList);
        CFRelease(psBlob);
    }
}

static int compare_app_ram_desc(const void *a, const void *b) {
    uint64_t ba = ((const AppRAMEntry *)a)->footprintBytes;
    uint64_t bb = ((const AppRAMEntry *)b)->footprintBytes;
    return (bb > ba) ? 1 : ((bb < ba) ? -1 : 0);
}

int sensors_top_ram_apps(AppRAMEntry *outList, int maxCount) {
    if (!outList || maxCount <= 0) return 0;

    int est = proc_listallpids(NULL, 0);
    if (est <= 0) return 0;

    int cap = est + 64;
    pid_t *pids = (pid_t *)calloc((size_t)cap, sizeof(pid_t));
    if (!pids) return 0;

    int bytesRet = proc_listallpids(pids, cap * (int)sizeof(pid_t));
    if (bytesRet <= 0) {
        free(pids);
        return 0;
    }
    int pidCount = bytesRet / (int)sizeof(pid_t);

    const int maxGroups = 512;
    AppRAMEntry *groups = (AppRAMEntry *)calloc((size_t)maxGroups, sizeof(AppRAMEntry));
    if (!groups) {
        free(pids);
        return 0;
    }
    int gCount = 0;

    for (int i = 0; i < pidCount; i++) {
        pid_t pid = pids[i];
        if (pid <= 0) continue;

        struct rusage_info_v4 ri;
        if (proc_pid_rusage(pid, RUSAGE_INFO_V4, (rusage_info_t *)&ri) != 0) continue;
        if (ri.ri_phys_footprint < 512 * 1024) continue; // Ignore tiny <512KB stubs

        char path[PROC_PIDPATHINFO_MAXSIZE] = {0};
        char name[96] = {0};
        char bundlePath[384] = {0};

        if (proc_pidpath(pid, path, sizeof(path)) > 0) {
            // Roll up helpers/renderers into their outermost .app bundle
            char *appExt = strstr(path, ".app/");
            if (appExt) {
                size_t bundleLen = (size_t)(appExt - path) + 4;
                if (bundleLen < sizeof(bundlePath)) {
                    memcpy(bundlePath, path, bundleLen);
                    bundlePath[bundleLen] = '\0';
                }
                char *slash = appExt;
                while (slash > path && *(slash - 1) != '/') slash--;
                size_t nameLen = (size_t)(appExt - slash);
                if (nameLen >= sizeof(name)) nameLen = sizeof(name) - 1;
                memcpy(name, slash, nameLen);
                name[nameLen] = '\0';
            } else {
                char *slash = strrchr(path, '/');
                strncpy(name, slash ? slash + 1 : path, sizeof(name) - 1);
            }
        } else {
            proc_name(pid, name, sizeof(name));
        }

        if (name[0] == '\0') continue;

        int idx = -1;
        for (int g = 0; g < gCount; g++) {
            if (bundlePath[0] != '\0' && groups[g].appPath[0] != '\0') {
                if (strcmp(groups[g].appPath, bundlePath) == 0) { idx = g; break; }
            } else if (bundlePath[0] == '\0' && groups[g].appPath[0] == '\0') {
                if (strcmp(groups[g].name, name) == 0) { idx = g; break; }
            }
        }

        if (idx < 0 && gCount < maxGroups) {
            idx = gCount++;
            strncpy(groups[idx].name, name, sizeof(groups[idx].name) - 1);
            strncpy(groups[idx].appPath, bundlePath, sizeof(groups[idx].appPath) - 1);
        }
        if (idx >= 0) {
            groups[idx].footprintBytes += ri.ri_phys_footprint;
            groups[idx].processCount += 1;
        }
    }

    free(pids);

    if (gCount > 1) {
        qsort(groups, (size_t)gCount, sizeof(AppRAMEntry), compare_app_ram_desc);
    }

    int outCount = (gCount < maxCount) ? gCount : maxCount;
    memcpy(outList, groups, (size_t)outCount * sizeof(AppRAMEntry));
    free(groups);
    return outCount;
}
