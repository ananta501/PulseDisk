#ifndef CPULSEDISK_BRIDGE_H
#define CPULSEDISK_BRIDGE_H

#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct PDNVMeDeviceRecord {
    char bsd_name[32];
    char model[64];
    char serial[32];
    char firmware[16];
    char interconnect[32];
    bool is_internal;
    bool smart_valid;

    uint64_t capacity_bytes;
    uint64_t boot_bytes_read;
    uint64_t boot_bytes_written;

    uint8_t critical_warning;
    int32_t temperature_celsius;
    uint8_t available_spare;
    uint8_t available_spare_threshold;
    uint8_t percentage_used;

    uint64_t data_units_read;
    uint64_t data_units_written;
    uint64_t host_read_commands;
    uint64_t host_write_commands;
    uint64_t controller_busy_minutes;
    uint64_t power_cycles;
    uint64_t power_on_hours;
    uint64_t unsafe_shutdowns;
    uint64_t media_errors;
    uint64_t error_log_entries;

    bool is_removable;   /* SD cards, USB sticks: never the boot SSD, even in a built-in slot */
} PDNVMeDeviceRecord;

typedef struct PDSystemTelemetry {
    int64_t boot_epoch_seconds;
    uint64_t physical_ram_bytes;
    uint64_t swap_total_bytes;
    uint64_t swap_used_bytes;
    uint64_t swap_free_bytes;
    bool swap_encrypted;
    bool is_rosetta_translated;
    bool is_arm64_native;
    int32_t cpu_core_count;
    char chip_brand[96];
    char macos_version[32];
} PDSystemTelemetry;

typedef struct PDProcessDiskRecord {
    int32_t pid;
    char name[128];
    char executable_path[512];
    uint64_t bytes_written;
    uint64_t bytes_read;
} PDProcessDiskRecord;

/// Strictly read-only: enumerates NVMe SMART-capable controllers via Apple's public NVMeSMARTLibExternal.h
/// and correlates them with whole-disk IOMedia & IOBlockStorageDriver statistics.
int pd_read_nvme_smart_devices(PDNVMeDeviceRecord *out_records, int max_records);

/// Strictly read-only: enumerates whole-disk physical IOMedia nodes (for non-NVMe or fallback metadata).
int pd_read_whole_disk_media(PDNVMeDeviceRecord *out_records, int max_records);

/// Strictly read-only: resolves any BSD node (volume `disk3s1s1`, partition `disk4s2`, or whole disk)
/// to the PHYSICAL whole disk it lives on (e.g. APFS `disk3s1s1` -> `disk0`). Returns 1 on success.
int pd_physical_whole_disk_for_bsd(const char *bsd_name, char *out_whole, int out_size);

/// Strictly read-only: reads kern.boottime, hw.memsize, and vm.swapusage via Darwin sysctl.
bool pd_read_system_boot_and_swap(PDSystemTelemetry *out_telemetry);

/// Strictly read-only: queries libproc proc_pid_rusage (RUSAGE_INFO_V4) for per-process bytes written/read.
int pd_read_process_disk_io(
    PDProcessDiskRecord *out_records,
    int max_records,
    uint64_t *out_sum_written,
    uint64_t *out_sum_read
);

#ifdef __cplusplus
}
#endif

#endif /* CPULSEDISK_BRIDGE_H */
