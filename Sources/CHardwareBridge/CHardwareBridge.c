#include "CHardwareBridge.h"

#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/pwr_mgt/IOPMLib.h>
#include <IOKit/pwr_mgt/IOPM.h>
#include <libproc.h>
#include <mach/mach_time.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>

// MARK: - AppleSMC Kernel Structures

#define KERNEL_INDEX_SMC 2

#define SMC_CMD_READ_BYTES    5
#define SMC_CMD_WRITE_BYTES   6
#define SMC_CMD_READ_INDEX    8
#define SMC_CMD_READ_KEYINFO  9

typedef struct {
    uint8_t major;
    uint8_t minor;
    uint8_t build;
    uint8_t reserved[1];
    uint16_t release;
} SMCKeyData_vers_t;

typedef struct {
    uint16_t version;
    uint16_t length;
    uint32_t cpuPLimit;
    uint32_t gpuPLimit;
    uint32_t memPLimit;
} SMCKeyData_pLimitData_t;

typedef struct {
    uint32_t dataSize;
    uint32_t dataType;
    uint8_t dataAttributes;
} SMCKeyData_keyInfo_t;

typedef struct {
    uint32_t key;
    SMCKeyData_vers_t vers;
    SMCKeyData_pLimitData_t pLimitData;
    SMCKeyData_keyInfo_t keyInfo;
    uint8_t result;
    uint8_t status;
    uint8_t data8;
    uint32_t data32;
    uint8_t bytes[32];
} SMCKeyData_t;

_Static_assert(sizeof(SMCKeyData_t) == 80, "SMCKeyData_t must be exactly 80 bytes");

static IOReturn smc_call(io_connect_t conn, const SMCKeyData_t *input, SMCKeyData_t *output) {
    size_t inputSize = sizeof(SMCKeyData_t);
    size_t outputSize = sizeof(SMCKeyData_t);
    memset(output, 0, sizeof(SMCKeyData_t));
    return IOConnectCallStructMethod(conn, KERNEL_INDEX_SMC, input, inputSize, output, &outputSize);
}

IOReturn mp_smc_open(io_connect_t *outConn) {
    if (!outConn) {
        return kIOReturnBadArgument;
    }
    *outConn = IO_OBJECT_NULL;

    CFMutableDictionaryRef matching = IOServiceMatching("AppleSMC");
    if (!matching) {
        return kIOReturnNoMemory;
    }

    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, matching);
    if (service == IO_OBJECT_NULL) {
        return kIOReturnNotFound;
    }

    io_connect_t conn = IO_OBJECT_NULL;
    IOReturn kr = IOServiceOpen(service, mach_task_self(), 0, &conn);
    IOObjectRelease(service);
    if (kr != kIOReturnSuccess) {
        return kr;
    }

    *outConn = conn;
    return kIOReturnSuccess;
}

void mp_smc_close(io_connect_t conn) {
    if (conn != IO_OBJECT_NULL) {
        IOServiceClose(conn);
    }
}

IOReturn mp_smc_read_key(io_connect_t conn,
                         uint32_t key,
                         uint32_t *outType,
                         uint32_t *outSize,
                         uint8_t outBytes[32]) {
    if (conn == IO_OBJECT_NULL || !outBytes) {
        return kIOReturnBadArgument;
    }

    SMCKeyData_t input;
    SMCKeyData_t output;
    memset(&input, 0, sizeof(input));
    input.key = key;
    input.data8 = SMC_CMD_READ_KEYINFO;

    IOReturn kr = smc_call(conn, &input, &output);
    if (kr != kIOReturnSuccess) {
        return kr;
    }
    if (output.result != 0) {
        return kIOReturnNotFound;
    }

    uint32_t dataSize = output.keyInfo.dataSize;
    uint32_t dataType = output.keyInfo.dataType;
    if (dataSize > 32) {
        dataSize = 32;
    }

    kr = mp_smc_read_bytes(conn, key, dataSize, outBytes);
    if (kr != kIOReturnSuccess) {
        return kr;
    }

    if (outType) {
        *outType = dataType;
    }
    if (outSize) {
        *outSize = dataSize;
    }
    return kIOReturnSuccess;
}

IOReturn mp_smc_read_bytes(io_connect_t conn,
                           uint32_t key,
                           uint32_t dataSize,
                           uint8_t outBytes[32]) {
    if (conn == IO_OBJECT_NULL || !outBytes || dataSize > 32) {
        return kIOReturnBadArgument;
    }

    SMCKeyData_t input;
    SMCKeyData_t output;
    memset(&input, 0, sizeof(input));
    input.key = key;
    input.keyInfo.dataSize = dataSize;
    input.data8 = SMC_CMD_READ_BYTES;

    IOReturn kr = smc_call(conn, &input, &output);
    if (kr != kIOReturnSuccess) {
        return kr;
    }
    if (output.result != 0) {
        return kIOReturnError;
    }

    memcpy(outBytes, output.bytes, 32);
    return kIOReturnSuccess;
}

IOReturn mp_smc_write_key(io_connect_t conn,
                          uint32_t key,
                          uint32_t dataSize,
                          const uint8_t bytes[32]) {
    if (conn == IO_OBJECT_NULL || !bytes || dataSize == 0 || dataSize > 32) {
        return kIOReturnBadArgument;
    }

    SMCKeyData_t input;
    SMCKeyData_t output;
    memset(&input, 0, sizeof(input));
    input.key = key;
    input.data8 = SMC_CMD_READ_KEYINFO;

    IOReturn kr = smc_call(conn, &input, &output);
    if (kr != kIOReturnSuccess) {
        return kr;
    }
    if (output.result != 0) {
        return kIOReturnNotFound;
    }

    uint32_t actualSize = output.keyInfo.dataSize;
    if (actualSize != dataSize) {
        return kIOReturnBadArgument;
    }

    memset(&input, 0, sizeof(input));
    input.key = key;
    input.keyInfo.dataSize = actualSize;
    input.data8 = SMC_CMD_WRITE_BYTES;
    memcpy(input.bytes, bytes, actualSize);

    kr = smc_call(conn, &input, &output);
    if (kr != kIOReturnSuccess) {
        return kr;
    }
    if (output.result != 0) {
        return kIOReturnNotPrivileged;
    }
    return kIOReturnSuccess;
}

IOReturn mp_smc_key_count(io_connect_t conn, uint32_t *outCount) {
    if (conn == IO_OBJECT_NULL || !outCount) {
        return kIOReturnBadArgument;
    }

    // '#KEY' == 0x234B4559
    uint32_t type = 0;
    uint32_t size = 0;
    uint8_t bytes[32] = {0};
    IOReturn kr = mp_smc_read_key(conn, 0x234B4559U, &type, &size, bytes);
    if (kr != kIOReturnSuccess || size < 4) {
        return kr != kIOReturnSuccess ? kr : kIOReturnError;
    }

    *outCount = ((uint32_t)bytes[0] << 24) |
                ((uint32_t)bytes[1] << 16) |
                ((uint32_t)bytes[2] << 8) |
                ((uint32_t)bytes[3]);
    return kIOReturnSuccess;
}

IOReturn mp_smc_key_at_index(io_connect_t conn, uint32_t index, uint32_t *outKey) {
    if (conn == IO_OBJECT_NULL || !outKey) {
        return kIOReturnBadArgument;
    }

    SMCKeyData_t input;
    SMCKeyData_t output;
    memset(&input, 0, sizeof(input));
    input.data8 = SMC_CMD_READ_INDEX;
    input.data32 = index;

    IOReturn kr = smc_call(conn, &input, &output);
    if (kr != kIOReturnSuccess) {
        return kr;
    }
    if (output.result != 0) {
        return kIOReturnNotFound;
    }

    *outKey = output.key;
    return kIOReturnSuccess;
}

// MARK: - Apple Silicon IOHID Temperature Sensors

#include <IOKit/hidsystem/IOHIDEventSystemClient.h>
#include <IOKit/hidsystem/IOHIDServiceClient.h>

typedef void *MPHIDEventRef;

extern IOHIDEventSystemClientRef IOHIDEventSystemClientCreate(CFAllocatorRef allocator);
extern int IOHIDEventSystemClientSetMatching(IOHIDEventSystemClientRef client, CFDictionaryRef match);
extern MPHIDEventRef IOHIDServiceClientCopyEvent(IOHIDServiceClientRef service, int64_t type, int32_t options, int64_t timestamp);
extern double IOHIDEventGetFloatValue(MPHIDEventRef event, int32_t field);

#define kMPHIDEventTypeTemperature 15
#define kMPHIDEventFieldTemperatureLevel (kMPHIDEventTypeTemperature << 16)

static pthread_mutex_t g_hid_mutex = PTHREAD_MUTEX_INITIALIZER;
static IOHIDEventSystemClientRef g_hid_client = NULL;

static IOHIDEventSystemClientRef get_hid_client_locked(void) {
    if (g_hid_client != NULL) {
        return g_hid_client;
    }

    IOHIDEventSystemClientRef client = IOHIDEventSystemClientCreate(kCFAllocatorDefault);
    if (!client) {
        return NULL;
    }

    int page = 0xff00;
    int usage = 0x0005;
    CFNumberRef pageNum = CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &page);
    CFNumberRef usageNum = CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &usage);

    const void *keys[2] = { CFSTR("PrimaryUsagePage"), CFSTR("PrimaryUsage") };
    const void *vals[2] = { pageNum, usageNum };
    CFDictionaryRef match = CFDictionaryCreate(
        kCFAllocatorDefault,
        keys,
        vals,
        2,
        &kCFTypeDictionaryKeyCallBacks,
        &kCFTypeDictionaryValueCallBacks
    );

    if (match) {
        IOHIDEventSystemClientSetMatching(client, match);
        CFRelease(match);
    }
    if (pageNum) CFRelease(pageNum);
    if (usageNum) CFRelease(usageNum);

    g_hid_client = client;
    return g_hid_client;
}

int mp_hid_read_temperatures(MPHIDTempReading *outReadings,
                             int maxCount,
                             bool (^isWanted)(const char *name)) {
    if (!outReadings || maxCount <= 0 || !isWanted) {
        return 0;
    }

    pthread_mutex_lock(&g_hid_mutex);
    IOHIDEventSystemClientRef client = get_hid_client_locked();
    if (!client) {
        pthread_mutex_unlock(&g_hid_mutex);
        return 0;
    }

    CFArrayRef services = IOHIDEventSystemClientCopyServices(client);
    if (!services) {
        pthread_mutex_unlock(&g_hid_mutex);
        return 0;
    }

    CFIndex count = CFArrayGetCount(services);
    int written = 0;

    for (CFIndex i = 0; i < count && written < maxCount; i++) {
        IOHIDServiceClientRef service = (IOHIDServiceClientRef)CFArrayGetValueAtIndex(services, i);
        if (!service) continue;

        CFTypeRef productProp = IOHIDServiceClientCopyProperty(service, CFSTR("Product"));
        if (!productProp || CFGetTypeID(productProp) != CFStringGetTypeID()) {
            if (productProp) CFRelease(productProp);
            continue;
        }

        char nameBuf[64];
        nameBuf[0] = '\0';
        Boolean ok = CFStringGetCString((CFStringRef)productProp, nameBuf, sizeof(nameBuf), kCFStringEncodingUTF8);
        CFRelease(productProp);
        if (!ok || nameBuf[0] == '\0' || !isWanted(nameBuf)) continue;

        MPHIDEventRef event = IOHIDServiceClientCopyEvent(service, kMPHIDEventTypeTemperature, 0, 0);
        if (!event) continue;

        double temp = IOHIDEventGetFloatValue(event, kMPHIDEventFieldTemperatureLevel);
        CFRelease(event);

        strncpy(outReadings[written].name, nameBuf, sizeof(outReadings[written].name) - 1);
        outReadings[written].name[sizeof(outReadings[written].name) - 1] = '\0';
        outReadings[written].value = temp;
        written++;
    }

    CFRelease(services);
    pthread_mutex_unlock(&g_hid_mutex);
    return written;
}

// MARK: - CPU Thermal Throttling (IOPM)

void mp_read_cpu_power_status(int32_t *outSpeedLimit,
                              int32_t *outSchedulerLimit,
                              int32_t *outAvailableCPUs,
                              bool *outIsKnown) {
    if (outSpeedLimit) *outSpeedLimit = 100;
    if (outSchedulerLimit) *outSchedulerLimit = 100;
    if (outAvailableCPUs) *outAvailableCPUs = 0;
    if (outIsKnown) *outIsKnown = false;

    CFDictionaryRef status = NULL;
    IOReturn kr = IOPMCopyCPUPowerStatus(&status);
    if (kr != kIOReturnSuccess || !status) {
        return;
    }

    int32_t val = 0;
    CFNumberRef speedRef = (CFNumberRef)CFDictionaryGetValue(status, CFSTR(kIOPMCPUPowerLimitProcessorSpeedKey));
    if (speedRef && CFGetTypeID(speedRef) == CFNumberGetTypeID() && CFNumberGetValue(speedRef, kCFNumberSInt32Type, &val)) {
        if (outSpeedLimit) *outSpeedLimit = val;
        if (outIsKnown) *outIsKnown = true;
    }

    CFNumberRef schedRef = (CFNumberRef)CFDictionaryGetValue(status, CFSTR(kIOPMCPUPowerLimitSchedulerTimeKey));
    if (schedRef && CFGetTypeID(schedRef) == CFNumberGetTypeID() && CFNumberGetValue(schedRef, kCFNumberSInt32Type, &val)) {
        if (outSchedulerLimit) *outSchedulerLimit = val;
        if (outIsKnown) *outIsKnown = true;
    }

    CFNumberRef cpuRef = (CFNumberRef)CFDictionaryGetValue(status, CFSTR(kIOPMCPUPowerLimitProcessorCountKey));
    if (cpuRef && CFGetTypeID(cpuRef) == CFNumberGetTypeID() && CFNumberGetValue(cpuRef, kCFNumberSInt32Type, &val)) {
        if (outAvailableCPUs) *outAvailableCPUs = val;
        if (outIsKnown) *outIsKnown = true;
    }

    CFRelease(status);
}

// MARK: - Fast Process Snapshot (libproc)

int mp_list_processes(MPProcessRaw *outList, int maxCount) {
    if (!outList || maxCount <= 0) {
        return 0;
    }

    static mach_timebase_info_data_t timebase = {0, 0};
    if (timebase.denom == 0) {
        mach_timebase_info(&timebase);
    }

    // proc_listallpids() returns a number of PIDs, not a number of bytes.
    int estimatedCount = proc_listallpids(NULL, 0);
    if (estimatedCount <= 0) {
        return 0;
    }

    int capacity = estimatedCount + 64;
    pid_t *pids = (pid_t *)malloc((size_t)capacity * sizeof(pid_t));
    if (!pids) {
        return 0;
    }

    int pidCount = proc_listallpids(pids, capacity * (int)sizeof(pid_t));
    int written = 0;

    for (int i = 0; i < pidCount && written < maxCount; i++) {
        pid_t pid = pids[i];
        if (pid <= 0) continue;

        struct proc_taskinfo ti;
        int ret = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &ti, sizeof(ti));
        if (ret != (int)sizeof(ti)) {
            continue;
        }

        MPProcessRaw *entry = &outList[written];
        entry->pid = pid;
        entry->name[0] = '\0';

        proc_name(pid, entry->name, (uint32_t)sizeof(entry->name));
        if (entry->name[0] == '\0') {
            continue;
        }

        uint64_t totalTicks = ti.pti_total_user + ti.pti_total_system;
        if (timebase.denom > 0) {
            entry->cpuTimeNs = (totalTicks / timebase.denom) * timebase.numer +
                               ((totalTicks % timebase.denom) * timebase.numer) / timebase.denom;
        } else {
            entry->cpuTimeNs = totalTicks;
        }
        entry->residentBytes = ti.pti_resident_size;
        written++;
    }

    free(pids);
    return written;
}
