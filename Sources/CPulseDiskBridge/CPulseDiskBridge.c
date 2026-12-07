#include "CPulseDiskBridge.h"

#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/IOBSD.h>
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/storage/IOMedia.h>
#include <IOKit/storage/IOBlockStorageDriver.h>
#include <IOKit/storage/IOStorageProtocolCharacteristics.h>
#include <IOKit/storage/nvme/NVMeSMARTLibExternal.h>

#include <libproc.h>
#include <sys/proc_info.h>
#include <sys/resource.h>
#include <sys/sysctl.h>
#include <sys/time.h>
#include <string.h>
#include <stdlib.h>
#include <ctype.h>

static void pd_trim_ascii_copy(char *dst, size_t dst_size, const uint8_t *src, size_t src_len) {
    if (dst_size == 0) return;
    size_t end = src_len;
    while (end > 0 && (src[end - 1] == ' ' || src[end - 1] == '\0' || !isprint(src[end - 1]))) {
        end--;
    }
    size_t start = 0;
    while (start < end && (src[start] == ' ' || !isprint(src[start]))) {
        start++;
    }
    size_t copy_len = (end > start) ? (end - start) : 0;
    if (copy_len >= dst_size) {
        copy_len = dst_size - 1;
    }
    if (copy_len > 0) {
        memcpy(dst, src + start, copy_len);
    }
    dst[copy_len] = '\0';
}

static void pd_cfstring_copy(char *dst, size_t dst_size, CFTypeRef value) {
    if (dst_size == 0) return;
    dst[0] = '\0';
    if (!value || CFGetTypeID(value) != CFStringGetTypeID()) return;
    CFStringGetCString((CFStringRef)value, dst, (CFIndex)dst_size, kCFStringEncodingUTF8);
}

static uint64_t pd_cfnumber_u64(CFTypeRef value) {
    if (!value || CFGetTypeID(value) != CFNumberGetTypeID()) return 0;
    int64_t signed_val = 0;
    if (CFNumberGetValue((CFNumberRef)value, kCFNumberSInt64Type, &signed_val) && signed_val > 0) {
        return (uint64_t)signed_val;
    }
    return 0;
}

static bool pd_cfbool(CFTypeRef value, bool fallback) {
    if (!value || CFGetTypeID(value) != CFBooleanGetTypeID()) return fallback;
    return CFBooleanGetValue((CFBooleanRef)value);
}

static void pd_extract_protocol_characteristics(io_registry_entry_t entry, PDNVMeDeviceRecord *rec) {
    CFTypeRef protoRef = IORegistryEntrySearchCFProperty(
        entry,
        kIOServicePlane,
        CFSTR(kIOPropertyProtocolCharacteristicsKey),
        kCFAllocatorDefault,
        kIORegistryIterateRecursively | kIORegistryIterateParents
    );
    if (protoRef && CFGetTypeID(protoRef) == CFDictionaryGetTypeID()) {
        CFDictionaryRef dict = (CFDictionaryRef)protoRef;
        CFTypeRef loc = CFDictionaryGetValue(dict, CFSTR(kIOPropertyPhysicalInterconnectLocationKey));
        char loc_buf[32] = {0};
        pd_cfstring_copy(loc_buf, sizeof(loc_buf), loc);
        if (strstr(loc_buf, "Internal") != NULL) {
            rec->is_internal = true;
        } else if (strstr(loc_buf, "External") != NULL) {
            rec->is_internal = false;
        }

        CFTypeRef ic = CFDictionaryGetValue(dict, CFSTR(kIOPropertyPhysicalInterconnectTypeKey));
        if (rec->interconnect[0] == '\0') {
            pd_cfstring_copy(rec->interconnect, sizeof(rec->interconnect), ic);
        }
    }
    if (protoRef) CFRelease(protoRef);
}

/// True for disk images (.dmg, sparsebundles), RAM disks and other virtual media — never real SSDs.
static bool pd_is_virtual_media(io_registry_entry_t entry) {
    bool is_virtual = false;

    CFTypeRef protoRef = IORegistryEntrySearchCFProperty(
        entry,
        kIOServicePlane,
        CFSTR(kIOPropertyProtocolCharacteristicsKey),
        kCFAllocatorDefault,
        kIORegistryIterateRecursively | kIORegistryIterateParents
    );
    if (protoRef && CFGetTypeID(protoRef) == CFDictionaryGetTypeID()) {
        CFDictionaryRef dict = (CFDictionaryRef)protoRef;
        char loc_buf[48] = {0};
        char type_buf[48] = {0};
        pd_cfstring_copy(loc_buf, sizeof(loc_buf), CFDictionaryGetValue(dict, CFSTR(kIOPropertyPhysicalInterconnectLocationKey)));
        pd_cfstring_copy(type_buf, sizeof(type_buf), CFDictionaryGetValue(dict, CFSTR(kIOPropertyPhysicalInterconnectTypeKey)));
        if (strstr(loc_buf, "File") || strstr(loc_buf, "Virtual") || strstr(loc_buf, "RAM")
            || strstr(type_buf, "Virtual") || strstr(type_buf, "Disk Image")) {
            is_virtual = true;
        }
    }
    if (protoRef) CFRelease(protoRef);
    if (is_virtual) return true;

    // Walk up the service plane looking for disk-image / RAM-disk drivers.
    io_registry_entry_t cur = entry;
    IOObjectRetain(cur);
    for (int depth = 0; depth < 24 && cur != IO_OBJECT_NULL; depth++) {
        io_name_t cls = {0};
        if (IOObjectGetClass(cur, cls) == KERN_SUCCESS) {
            if (strstr(cls, "DiskImage") || strstr(cls, "HDIX") || strstr(cls, "RAMDisk") || strstr(cls, "RamDisk")) {
                is_virtual = true;
                break;
            }
        }
        io_registry_entry_t parent = IO_OBJECT_NULL;
        kern_return_t kr = IORegistryEntryGetParentEntry(cur, kIOServicePlane, &parent);
        IOObjectRelease(cur);
        cur = (kr == KERN_SUCCESS) ? parent : IO_OBJECT_NULL;
    }
    if (cur != IO_OBJECT_NULL) IOObjectRelease(cur);
    return is_virtual;
}

static void pd_populate_descendant_media_and_stats(io_registry_entry_t root_entry, PDNVMeDeviceRecord *rec) {
    io_iterator_t child_iter = IO_OBJECT_NULL;
    if (IORegistryEntryCreateIterator(
            root_entry,
            kIOServicePlane,
            kIORegistryIterateRecursively,
            &child_iter
        ) != KERN_SUCCESS) {
        return;
    }

    io_object_t child = IO_OBJECT_NULL;
    while ((child = IOIteratorNext(child_iter)) != IO_OBJECT_NULL) {
        if (IOObjectConformsTo(child, kIOBlockStorageDriverClass)) {
            CFTypeRef statsRef = IORegistryEntryCreateCFProperty(
                child,
                CFSTR(kIOBlockStorageDriverStatisticsKey),
                kCFAllocatorDefault,
                0
            );
            if (statsRef && CFGetTypeID(statsRef) == CFDictionaryGetTypeID()) {
                CFDictionaryRef stats = (CFDictionaryRef)statsRef;
                uint64_t br = pd_cfnumber_u64(CFDictionaryGetValue(stats, CFSTR(kIOBlockStorageDriverStatisticsBytesReadKey)));
                uint64_t bw = pd_cfnumber_u64(CFDictionaryGetValue(stats, CFSTR(kIOBlockStorageDriverStatisticsBytesWrittenKey)));
                if (br > rec->boot_bytes_read) rec->boot_bytes_read = br;
                if (bw > rec->boot_bytes_written) rec->boot_bytes_written = bw;
            }
            if (statsRef) CFRelease(statsRef);
        }

        if (IOObjectConformsTo(child, kIOMediaClass)) {
            CFTypeRef wholeRef = IORegistryEntryCreateCFProperty(child, CFSTR(kIOMediaWholeKey), kCFAllocatorDefault, 0);
            bool is_whole = pd_cfbool(wholeRef, false);
            if (wholeRef) CFRelease(wholeRef);

            if (is_whole && !IOObjectConformsTo(child, "AppleAPFSMedia")) {
                CFTypeRef bsdRef = IORegistryEntryCreateCFProperty(child, CFSTR(kIOBSDNameKey), kCFAllocatorDefault, 0);
                if (bsdRef && rec->bsd_name[0] == '\0') {
                    pd_cfstring_copy(rec->bsd_name, sizeof(rec->bsd_name), bsdRef);
                }
                if (bsdRef) CFRelease(bsdRef);

                CFTypeRef sizeRef = IORegistryEntryCreateCFProperty(child, CFSTR(kIOMediaSizeKey), kCFAllocatorDefault, 0);
                uint64_t sz = pd_cfnumber_u64(sizeRef);
                if (sz > rec->capacity_bytes) rec->capacity_bytes = sz;
                if (sizeRef) CFRelease(sizeRef);

                if (rec->model[0] == '\0') {
                    io_name_t media_name = {0};
                    if (IORegistryEntryGetName(child, media_name) == KERN_SUCCESS) {
                        snprintf(rec->model, sizeof(rec->model), "%s", media_name);
                    }
                }
            }
        }
        IOObjectRelease(child);
    }
    IOObjectRelease(child_iter);
}

int pd_read_nvme_smart_devices(PDNVMeDeviceRecord *out_records, int max_records) {
    if (!out_records || max_records <= 0) return 0;

    CFMutableDictionaryRef match = IOServiceMatching("IOService");
    if (!match) return 0;

    CFMutableDictionaryRef prop_match = CFDictionaryCreateMutable(
        kCFAllocatorDefault,
        1,
        &kCFTypeDictionaryKeyCallBacks,
        &kCFTypeDictionaryValueCallBacks
    );
    if (!prop_match) {
        CFRelease(match);
        return 0;
    }
    CFDictionarySetValue(prop_match, CFSTR(kIOPropertyNVMeSMARTCapableKey), kCFBooleanTrue);
    CFDictionarySetValue(match, CFSTR(kIOPropertyMatchKey), prop_match);
    CFRelease(prop_match);

    io_iterator_t iter = IO_OBJECT_NULL;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, match, &iter) != KERN_SUCCESS) {
        return 0;
    }

    int count = 0;
    io_service_t service = IO_OBJECT_NULL;
    while ((service = IOIteratorNext(iter)) != IO_OBJECT_NULL && count < max_records) {
        PDNVMeDeviceRecord rec;
        memset(&rec, 0, sizeof(rec));
        rec.is_internal = true;
        rec.temperature_celsius = -1;

        IOCFPlugInInterface **plugin = NULL;
        SInt32 score = 0;
        kern_return_t kr = IOCreatePlugInInterfaceForService(
            service,
            kIONVMeSMARTUserClientTypeID,
            kIOCFPlugInInterfaceID,
            &plugin,
            &score
        );

        if (kr == KERN_SUCCESS && plugin != NULL) {
            IONVMeSMARTInterface **smart_iface = NULL;
            HRESULT hr = (*plugin)->QueryInterface(
                plugin,
                CFUUIDGetUUIDBytes(kIONVMeSMARTInterfaceID),
                (LPVOID *)&smart_iface
            );

            if (hr == S_OK && smart_iface != NULL) {
                NVMeSMARTData smart_data;
                memset(&smart_data, 0, sizeof(smart_data));
                if ((*smart_iface)->SMARTReadData(smart_iface, &smart_data) == kIOReturnSuccess) {
                    rec.smart_valid = true;
                    rec.critical_warning = smart_data.CRITICAL_WARNING;
                    if (smart_data.TEMPERATURE >= 200 && smart_data.TEMPERATURE <= 420) {
                        rec.temperature_celsius = (int32_t)smart_data.TEMPERATURE - 273;
                    } else if (smart_data.TEMPERATURE > 0 && smart_data.TEMPERATURE < 150) {
                        rec.temperature_celsius = (int32_t)smart_data.TEMPERATURE;
                    }
                    rec.available_spare = smart_data.AVAILABLE_SPARE;
                    rec.available_spare_threshold = smart_data.AVAILABLE_SPARE_THRESHOLD;
                    rec.percentage_used = smart_data.PERCENTAGE_USED;

                    rec.data_units_read = smart_data.DATA_UNITS_READ[0];
                    rec.data_units_written = smart_data.DATA_UNITS_WRITTEN[0];
                    rec.host_read_commands = smart_data.HOST_READ_COMMANDS[0];
                    rec.host_write_commands = smart_data.HOST_WRITE_COMMANDS[0];
                    rec.controller_busy_minutes = smart_data.CONTROLLER_BUSY_TIME[0];
                    rec.power_cycles = smart_data.POWER_CYCLES[0];
                    rec.power_on_hours = smart_data.POWER_ON_HOURS[0];
                    rec.unsafe_shutdowns = smart_data.UNSAFE_SHUTDOWNS[0];
                    rec.media_errors = smart_data.MEDIA_ERRORS[0];
                    rec.error_log_entries = smart_data.NUM_ERROR_INFO_LOG_ENTRIES[0];
                }

                NVMeIdentifyControllerStruct id_data;
                memset(&id_data, 0, sizeof(id_data));
                if ((*smart_iface)->GetIdentifyData(smart_iface, &id_data, 0) == kIOReturnSuccess) {
                    pd_trim_ascii_copy(rec.model, sizeof(rec.model), id_data.MODEL_NUMBER, kNVMeIdentifyControllerModelNumberLen);
                    pd_trim_ascii_copy(rec.serial, sizeof(rec.serial), id_data.SERIAL_NUMBER, kNVMeIdentifyControllerSerialNumberLen);
                    pd_trim_ascii_copy(rec.firmware, sizeof(rec.firmware), id_data.FW_REVISION, kNVMeIdentifyControllerFirmwareRevisionLen);
                }

                (*smart_iface)->Release(smart_iface);
            }
            IODestroyPlugInInterface(plugin);
        }

        pd_extract_protocol_characteristics(service, &rec);
        pd_populate_descendant_media_and_stats(service, &rec);

        if (rec.smart_valid || rec.bsd_name[0] != '\0') {
            if (rec.bsd_name[0] == '\0') {
                snprintf(rec.bsd_name, sizeof(rec.bsd_name), "disk%d", count);
            }
            out_records[count++] = rec;
        }

        IOObjectRelease(service);
    }

    IOObjectRelease(iter);
    return count;
}

int pd_read_whole_disk_media(PDNVMeDeviceRecord *out_records, int max_records) {
    if (!out_records || max_records <= 0) return 0;

    CFMutableDictionaryRef match = IOServiceMatching(kIOMediaClass);
    if (!match) return 0;

    io_iterator_t iter = IO_OBJECT_NULL;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, match, &iter) != KERN_SUCCESS) {
        return 0;
    }

    int count = 0;
    io_service_t media = IO_OBJECT_NULL;
    while ((media = IOIteratorNext(iter)) != IO_OBJECT_NULL && count < max_records) {
        if (IOObjectConformsTo(media, "AppleAPFSMedia")) {
            IOObjectRelease(media);
            continue;
        }

        CFTypeRef wholeRef = IORegistryEntryCreateCFProperty(media, CFSTR(kIOMediaWholeKey), kCFAllocatorDefault, 0);
        bool has_whole_prop = (wholeRef != NULL);
        bool is_whole = pd_cfbool(wholeRef, false);
        if (wholeRef) CFRelease(wholeRef);

        io_name_t media_name = {0};
        IORegistryEntryGetName(media, media_name);

        // In restricted sandboxes where properties are masked, check top-level SSD media name safely
        if (!is_whole && !( !has_whole_prop && strstr(media_name, "SSD") != NULL )) {
            IOObjectRelease(media);
            continue;
        }

        // Disk images, RAM disks and other virtual media are not drives to monitor.
        if (pd_is_virtual_media(media)) {
            IOObjectRelease(media);
            continue;
        }

        PDNVMeDeviceRecord rec;
        memset(&rec, 0, sizeof(rec));
        rec.is_internal = false; // only "Internal" from protocol characteristics may promote this
        rec.temperature_celsius = -1;
        snprintf(rec.model, sizeof(rec.model), "%s", media_name);

        CFTypeRef remRef = IORegistryEntryCreateCFProperty(media, CFSTR(kIOMediaRemovableKey), kCFAllocatorDefault, 0);
        CFTypeRef ejRef = IORegistryEntryCreateCFProperty(media, CFSTR(kIOMediaEjectableKey), kCFAllocatorDefault, 0);
        rec.is_removable = pd_cfbool(remRef, false) || pd_cfbool(ejRef, false);
        if (remRef) CFRelease(remRef);
        if (ejRef) CFRelease(ejRef);

        CFTypeRef bsdRef = IORegistryEntryCreateCFProperty(media, CFSTR(kIOBSDNameKey), kCFAllocatorDefault, 0);
        pd_cfstring_copy(rec.bsd_name, sizeof(rec.bsd_name), bsdRef);
        if (bsdRef) CFRelease(bsdRef);

        CFTypeRef sizeRef = IORegistryEntryCreateCFProperty(media, CFSTR(kIOMediaSizeKey), kCFAllocatorDefault, 0);
        rec.capacity_bytes = pd_cfnumber_u64(sizeRef);
        if (sizeRef) CFRelease(sizeRef);

        pd_extract_protocol_characteristics(media, &rec);
        if (rec.is_removable) {
            // A card in the built-in SD slot reports "Internal" but is never the boot SSD.
            rec.is_internal = false;
        }

        io_registry_entry_t parent = IO_OBJECT_NULL;
        if (IORegistryEntryGetParentEntry(media, kIOServicePlane, &parent) == KERN_SUCCESS) {
            if (IOObjectConformsTo(parent, kIOBlockStorageDriverClass)) {
                CFTypeRef statsRef = IORegistryEntryCreateCFProperty(
                    parent,
                    CFSTR(kIOBlockStorageDriverStatisticsKey),
                    kCFAllocatorDefault,
                    0
                );
                if (statsRef && CFGetTypeID(statsRef) == CFDictionaryGetTypeID()) {
                    CFDictionaryRef stats = (CFDictionaryRef)statsRef;
                    rec.boot_bytes_read = pd_cfnumber_u64(CFDictionaryGetValue(stats, CFSTR(kIOBlockStorageDriverStatisticsBytesReadKey)));
                    rec.boot_bytes_written = pd_cfnumber_u64(CFDictionaryGetValue(stats, CFSTR(kIOBlockStorageDriverStatisticsBytesWrittenKey)));
                }
                if (statsRef) CFRelease(statsRef);
            }
            IOObjectRelease(parent);
        }

        if (rec.bsd_name[0] == '\0') {
            snprintf(rec.bsd_name, sizeof(rec.bsd_name), "disk%d", count);
        }
        out_records[count++] = rec;
        IOObjectRelease(media);
    }

    IOObjectRelease(iter);
    return count;
}

int pd_physical_whole_disk_for_bsd(const char *bsd_name, char *out_whole, int out_size) {
    if (!bsd_name || !out_whole || out_size <= 0) return 0;
    out_whole[0] = '\0';

    const char *name = bsd_name;
    if (strncmp(name, "/dev/", 5) == 0) name += 5;
    if (strncmp(name, "rdisk", 5) == 0) name += 1;
    if (strncmp(name, "disk", 4) != 0) return 0;

    CFMutableDictionaryRef match = IOBSDNameMatching(kIOMainPortDefault, 0, name);
    if (!match) return 0;
    io_service_t start = IOServiceGetMatchingService(kIOMainPortDefault, match); // consumes `match`
    if (start == IO_OBJECT_NULL) return 0;

    // Walk up: volume -> (APFS container media) -> APFS container -> partition -> physical whole disk.
    io_registry_entry_t cur = start;
    int found = 0;
    for (int depth = 0; depth < 64 && cur != IO_OBJECT_NULL; depth++) {
        if (IOObjectConformsTo(cur, kIOMediaClass) && !IOObjectConformsTo(cur, "AppleAPFSMedia")) {
            CFTypeRef wholeRef = IORegistryEntryCreateCFProperty(cur, CFSTR(kIOMediaWholeKey), kCFAllocatorDefault, 0);
            bool whole = pd_cfbool(wholeRef, false);
            if (wholeRef) CFRelease(wholeRef);
            if (whole) {
                CFTypeRef bsdRef = IORegistryEntryCreateCFProperty(cur, CFSTR(kIOBSDNameKey), kCFAllocatorDefault, 0);
                pd_cfstring_copy(out_whole, (size_t)out_size, bsdRef);
                if (bsdRef) CFRelease(bsdRef);
                found = (out_whole[0] != '\0');
                break;
            }
        }
        io_registry_entry_t parent = IO_OBJECT_NULL;
        kern_return_t kr = IORegistryEntryGetParentEntry(cur, kIOServicePlane, &parent);
        IOObjectRelease(cur);
        cur = (kr == KERN_SUCCESS) ? parent : IO_OBJECT_NULL;
    }
    if (cur != IO_OBJECT_NULL) IOObjectRelease(cur);
    return found;
}

bool pd_read_system_boot_and_swap(PDSystemTelemetry *out_telemetry) {
    if (!out_telemetry) return false;
    memset(out_telemetry, 0, sizeof(*out_telemetry));

    struct timeval boottime = {0};
    size_t bt_size = sizeof(boottime);
    int mib_boot[2] = {CTL_KERN, KERN_BOOTTIME};
    if (sysctl(mib_boot, 2, &boottime, &bt_size, NULL, 0) == 0) {
        out_telemetry->boot_epoch_seconds = (int64_t)boottime.tv_sec;
    }

    uint64_t memsize = 0;
    size_t mem_size = sizeof(memsize);
    int mib_mem[2] = {CTL_HW, HW_MEMSIZE};
    if (sysctl(mib_mem, 2, &memsize, &mem_size, NULL, 0) == 0) {
        out_telemetry->physical_ram_bytes = memsize;
    }

    struct xsw_usage swap = {0};
    size_t swap_size = sizeof(swap);
    if (sysctlbyname("vm.swapusage", &swap, &swap_size, NULL, 0) == 0) {
        out_telemetry->swap_total_bytes = swap.xsu_total;
        out_telemetry->swap_used_bytes = swap.xsu_used;
        out_telemetry->swap_free_bytes = swap.xsu_avail;
        out_telemetry->swap_encrypted = (swap.xsu_encrypted != 0);
    }

    int ncpu = 0;
    size_t ncpu_size = sizeof(ncpu);
    if (sysctlbyname("hw.ncpu", &ncpu, &ncpu_size, NULL, 0) == 0 && ncpu > 0) {
        out_telemetry->cpu_core_count = (int32_t)ncpu;
    }

    size_t brand_size = sizeof(out_telemetry->chip_brand) - 1;
    if (sysctlbyname("machdep.cpu.brand_string", out_telemetry->chip_brand, &brand_size, NULL, 0) != 0
        || out_telemetry->chip_brand[0] == '\0') {
        snprintf(out_telemetry->chip_brand, sizeof(out_telemetry->chip_brand), "Apple Silicon (arm64)");
    }

    size_t os_size = sizeof(out_telemetry->macos_version) - 1;
    sysctlbyname("kern.osproductversion", out_telemetry->macos_version, &os_size, NULL, 0);

    int translated = 0;
    size_t trans_size = sizeof(translated);
    if (sysctlbyname("sysctl.proc_translated", &translated, &trans_size, NULL, 0) == 0) {
        out_telemetry->is_rosetta_translated = (translated == 1);
    }

    int arm64_cap = 0;
    size_t arm64_size = sizeof(arm64_cap);
    if (sysctlbyname("hw.optional.arm64", &arm64_cap, &arm64_size, NULL, 0) == 0) {
        out_telemetry->is_arm64_native = (arm64_cap == 1) && !out_telemetry->is_rosetta_translated;
    } else {
#if defined(__arm64__) || defined(__aarch64__)
        out_telemetry->is_arm64_native = !out_telemetry->is_rosetta_translated;
#else
        out_telemetry->is_arm64_native = false;
#endif
    }

    return out_telemetry->boot_epoch_seconds > 0;
}

typedef struct {
    int32_t pid;
    uint64_t bytes_written;
    uint64_t bytes_read;
} PDProcSortEntry;

static int pd_compare_proc_desc(const void *a, const void *b) {
    const PDProcSortEntry *pa = (const PDProcSortEntry *)a;
    const PDProcSortEntry *pb = (const PDProcSortEntry *)b;
    if (pb->bytes_written > pa->bytes_written) return 1;
    if (pb->bytes_written < pa->bytes_written) return -1;
    if (pb->bytes_read > pa->bytes_read) return 1;
    if (pb->bytes_read < pa->bytes_read) return -1;
    return 0;
}

int pd_read_process_disk_io(
    PDProcessDiskRecord *out_records,
    int max_records,
    uint64_t *out_sum_written,
    uint64_t *out_sum_read
) {
    if (out_sum_written) *out_sum_written = 0;
    if (out_sum_read) *out_sum_read = 0;
    if (!out_records || max_records <= 0) return 0;

    int est_bytes = proc_listallpids(NULL, 0);
    if (est_bytes <= 0) return 0;

    int cap_pids = (est_bytes / (int)sizeof(pid_t)) + 64;
    pid_t *pids = (pid_t *)calloc((size_t)cap_pids, sizeof(pid_t));
    if (!pids) return 0;

    int actual_bytes = proc_listallpids(pids, cap_pids * (int)sizeof(pid_t));
    if (actual_bytes <= 0) {
        free(pids);
        return 0;
    }

    int pid_count = actual_bytes / (int)sizeof(pid_t);
    PDProcSortEntry *entries = (PDProcSortEntry *)calloc((size_t)pid_count, sizeof(PDProcSortEntry));
    if (!entries) {
        free(pids);
        return 0;
    }

    int valid_count = 0;
    uint64_t total_w = 0;
    uint64_t total_r = 0;

    for (int i = 0; i < pid_count; i++) {
        pid_t pid = pids[i];
        if (pid <= 0) continue;

        struct rusage_info_v4 ri;
        memset(&ri, 0, sizeof(ri));
        if (proc_pid_rusage(pid, RUSAGE_INFO_V4, (rusage_info_t *)&ri) != 0) {
            continue;
        }

        uint64_t bw = ri.ri_diskio_byteswritten;
        uint64_t br = ri.ri_diskio_bytesread;
        total_w += bw;
        total_r += br;

        if (bw == 0 && br == 0) continue;

        entries[valid_count].pid = (int32_t)pid;
        entries[valid_count].bytes_written = bw;
        entries[valid_count].bytes_read = br;
        valid_count++;
    }

    qsort(entries, (size_t)valid_count, sizeof(PDProcSortEntry), pd_compare_proc_desc);

    int copy_count = (valid_count < max_records) ? valid_count : max_records;
    for (int i = 0; i < copy_count; i++) {
        PDProcessDiskRecord rec;
        memset(&rec, 0, sizeof(rec));
        pid_t pid = (pid_t)entries[i].pid;
        rec.pid = entries[i].pid;
        rec.bytes_written = entries[i].bytes_written;
        rec.bytes_read = entries[i].bytes_read;

        if (proc_name(pid, rec.name, sizeof(rec.name)) <= 0) {
            snprintf(rec.name, sizeof(rec.name), "pid-%d", (int)pid);
        }
        proc_pidpath(pid, rec.executable_path, sizeof(rec.executable_path));
        out_records[i] = rec;
    }

    if (out_sum_written) *out_sum_written = total_w;
    if (out_sum_read) *out_sum_read = total_r;

    free(entries);
    free(pids);
    return copy_count;
}
