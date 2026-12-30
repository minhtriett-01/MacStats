#ifndef CHardwareBridge_h
#define CHardwareBridge_h

#include <stdint.h>
#include <stdbool.h>
#include <IOKit/IOKitLib.h>

#ifdef __cplusplus
extern "C" {
#endif

// MARK: - AppleSMC

typedef struct {
    char name[64];
    double value;
} MPHIDTempReading;

typedef struct {
    int32_t pid;
    char name[128];
    uint64_t cpuTimeNs;
    uint64_t residentBytes;
} MPProcessRaw;

IOReturn mp_smc_open(io_connect_t *outConn);
void mp_smc_close(io_connect_t conn);
IOReturn mp_smc_read_key(io_connect_t conn,
                         uint32_t key,
                         uint32_t *outType,
                         uint32_t *outSize,
                         uint8_t outBytes[32]);
// One kernel call instead of two, for a key whose size mp_smc_read_key already returned.
IOReturn mp_smc_read_bytes(io_connect_t conn,
                           uint32_t key,
                           uint32_t dataSize,
                           uint8_t outBytes[32]);
IOReturn mp_smc_write_key(io_connect_t conn,
                          uint32_t key,
                          uint32_t dataSize,
                          const uint8_t bytes[32]);
IOReturn mp_smc_key_count(io_connect_t conn, uint32_t *outCount);
IOReturn mp_smc_key_at_index(io_connect_t conn, uint32_t index, uint32_t *outKey);

// MARK: - Apple Silicon IOHID Temperature Sensors

// Reads only the sensors for whose name `isWanted` returns true.
int mp_hid_read_temperatures(MPHIDTempReading *outReadings,
                             int maxCount,
                             bool (^isWanted)(const char *name) __attribute__((noescape)));

// MARK: - CPU Thermal Throttling (IOPM)

void mp_read_cpu_power_status(int32_t *outSpeedLimit,
                              int32_t *outSchedulerLimit,
                              int32_t *outAvailableCPUs,
                              bool *outIsKnown);

// MARK: - Fast Process Snapshot (libproc)

int mp_list_processes(MPProcessRaw *outList, int maxCount);

#ifdef __cplusplus
}
#endif

#endif /* CHardwareBridge_h */
