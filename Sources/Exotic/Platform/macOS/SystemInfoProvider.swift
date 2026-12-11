import Foundation
import Darwin
import Metal
import MetalFX
import Virtualization

public actor SystemInfoProvider {
    private var previousUserTicks: UInt64 = 0
    private var previousSystemTicks: UInt64 = 0
    private var previousIdleTicks: UInt64 = 0
    private var previousNiceTicks: UInt64 = 0
    private var hasPreviousCPUSample = false

    public init() {}

    public func readHostSnapshot() -> HostSystemSnapshot {
        let osVersion = ProcessInfo.processInfo.operatingSystemVersion
        let versionString = "macOS \(osVersion.majorVersion).\(osVersion.minorVersion).\(osVersion.patchVersion)"

        #if arch(arm64)
        let arch = "Apple Silicon (arm64)"
        let isArm = true
        #else
        let arch = "Intel (x86_64)"
        let isArm = false
        #endif

        let cpuBrand = Self.sysctlString("machdep.cpu.brand_string") ?? (isArm ? "Apple Silicon" : "x86_64 Processor")
        let physicalCores = Self.sysctlInt("hw.physicalcpu") ?? ProcessInfo.processInfo.processorCount
        let logicalCores = Self.sysctlInt("hw.logicalcpu") ?? ProcessInfo.processInfo.activeProcessorCount
        let totalMemory = ProcessInfo.processInfo.physicalMemory

        let metalDevice = MTLCreateSystemDefaultDevice()
        let gpuName = metalDevice?.name ?? "Unavailable"
        let workingSet = metalDevice?.recommendedMaxWorkingSetSize
        let supportsMetal3 = metalDevice?.supportsFamily(.metal3) ?? false

        let spatialOK = metalDevice.map { MTLFXSpatialScalerDescriptor.supportsDevice($0) } ?? false
        let temporalOK = metalDevice.map { MTLFXTemporalScalerDescriptor.supportsDevice($0) } ?? false
        let rayTracingOK = metalDevice?.supportsRaytracing ?? false
        // Frame interpolation / generation requires Metal 3 + temporal scaler + Apple Silicon
        let frameGenOK = isArm && supportsMetal3 && temporalOK
        // Hardware-accelerated path tracing requires Metal 3 + hardware ray tracing
        let pathTracingOK = supportsMetal3 && rayTracingOK

        let metalFX = MetalFXCapabilities(
            supportsSpatialUpscaling: spatialOK,
            supportsTemporalUpscaling: temporalOK,
            supportsFrameGeneration: frameGenOK,
            supportsHardwareRayTracing: rayTracingOK,
            supportsPathTracingPipeline: pathTracingOK
        )

        let supportsVirt = VZVirtualMachine.isSupported
        let availableDisk = Self.availableDiskSpaceBytes()

        return HostSystemSnapshot(
            macOSVersion: versionString,
            architecture: arch,
            isAppleSilicon: isArm,
            cpuBrand: cpuBrand,
            physicalCoreCount: physicalCores,
            logicalCoreCount: logicalCores,
            totalMemoryBytes: totalMemory,
            gpuName: gpuName,
            gpuRecommendedWorkingSetBytes: workingSet,
            supportsMetal3: supportsMetal3,
            metalFX: metalFX,
            supportsVirtualization: supportsVirt,
            availableDiskBytes: availableDisk
        )
    }

    public func sampleTelemetry() -> SystemTelemetrySample {
        let cpuPercent = measureCPUUsagePercent()
        let totalGB = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0
        let usedGB = Self.measureUsedMemoryGB()

        return SystemTelemetrySample(
            cpuUsagePercent: cpuPercent,
            memoryUsedGB: min(usedGB, totalGB),
            memoryTotalGB: totalGB,
            measuredFPS: nil,
            measuredFrameTimeMS: nil
        )
    }

    private func measureCPUUsagePercent() -> Double {
        var cpuInfo: processor_info_array_t?
        var numCpuInfo: mach_msg_type_number_t = 0
        var numCPUs: natural_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &numCPUs,
            &cpuInfo,
            &numCpuInfo
        )
        guard result == KERN_SUCCESS, let info = cpuInfo else {
            return 0.0
        }
        defer {
            let size = vm_size_t(numCpuInfo) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), size)
        }

        var user: UInt64 = 0
        var system: UInt64 = 0
        var idle: UInt64 = 0
        var nice: UInt64 = 0

        let stride = Int(CPU_STATE_MAX)
        for i in 0..<Int(numCPUs) {
            let base = i * stride
            user += UInt64(info[base + Int(CPU_STATE_USER)])
            system += UInt64(info[base + Int(CPU_STATE_SYSTEM)])
            idle += UInt64(info[base + Int(CPU_STATE_IDLE)])
            nice += UInt64(info[base + Int(CPU_STATE_NICE)])
        }

        defer {
            previousUserTicks = user
            previousSystemTicks = system
            previousIdleTicks = idle
            previousNiceTicks = nice
            hasPreviousCPUSample = true
        }

        guard hasPreviousCPUSample else {
            let total = Double(user + system + idle + nice)
            return total > 0 ? (Double(user + system + nice) / total) * 100.0 : 0.0
        }

        let dUser = user >= previousUserTicks ? user - previousUserTicks : 0
        let dSystem = system >= previousSystemTicks ? system - previousSystemTicks : 0
        let dIdle = idle >= previousIdleTicks ? idle - previousIdleTicks : 0
        let dNice = nice >= previousNiceTicks ? nice - previousNiceTicks : 0
        let dTotal = Double(dUser + dSystem + dIdle + dNice)
        guard dTotal > 0 else { return 0.0 }
        return min(100.0, max(0.0, (Double(dUser + dSystem + dNice) / dTotal) * 100.0))
    }

    private static func measureUsedMemoryGB() -> Double {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0.0 }
        let pageSize = UInt64(getpagesize())
        let active = UInt64(stats.active_count) * pageSize
        let wired = UInt64(stats.wire_count) * pageSize
        let compressed = UInt64(stats.compressor_page_count) * pageSize
        return Double(active + wired + compressed) / 1_073_741_824.0
    }

    private static func sysctlString(_ name: String) -> String? {
        var size: size_t = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }

    private static func sysctlInt(_ name: String) -> Int? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return Int(value)
    }

    private static func availableDiskSpaceBytes() -> Int64 {
        let homeURL = FileManager.default.homeDirectoryForCurrentUser
        let values = try? homeURL.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values?.volumeAvailableCapacityForImportantUsage ?? 0
    }
}
