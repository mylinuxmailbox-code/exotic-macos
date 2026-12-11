import Foundation

public struct MetalFXCapabilities: Sendable, Equatable {
    public let supportsSpatialUpscaling: Bool
    public let supportsTemporalUpscaling: Bool
    public let supportsFrameGeneration: Bool
    public let supportsHardwareRayTracing: Bool
    public let supportsPathTracingPipeline: Bool

    public init(
        supportsSpatialUpscaling: Bool,
        supportsTemporalUpscaling: Bool,
        supportsFrameGeneration: Bool,
        supportsHardwareRayTracing: Bool,
        supportsPathTracingPipeline: Bool
    ) {
        self.supportsSpatialUpscaling = supportsSpatialUpscaling
        self.supportsTemporalUpscaling = supportsTemporalUpscaling
        self.supportsFrameGeneration = supportsFrameGeneration
        self.supportsHardwareRayTracing = supportsHardwareRayTracing
        self.supportsPathTracingPipeline = supportsPathTracingPipeline
    }
}

public struct HostSystemSnapshot: Sendable, Equatable {
    public let macOSVersion: String
    public let architecture: String
    public let isAppleSilicon: Bool
    public let cpuBrand: String
    public let physicalCoreCount: Int
    public let logicalCoreCount: Int
    public let totalMemoryBytes: UInt64
    public let gpuName: String
    public let gpuRecommendedWorkingSetBytes: UInt64?
    public let supportsMetal3: Bool
    public let metalFX: MetalFXCapabilities
    public let supportsVirtualization: Bool
    public let availableDiskBytes: Int64

    public var totalMemoryGB: Double {
        Double(totalMemoryBytes) / 1_073_741_824.0
    }

    public var availableDiskGB: Double {
        Double(availableDiskBytes) / 1_073_741_824.0
    }
}

public struct SystemTelemetrySample: Sendable, Identifiable, Equatable {
    public let id: UUID
    public let timestamp: Date
    /// Real host CPU usage percentage (0...100), measured via `host_processor_info`.
    public let cpuUsagePercent: Double
    /// Real host memory used in gigabytes, measured via `host_statistics64`.
    public let memoryUsedGB: Double
    /// Total installed physical RAM in gigabytes.
    public let memoryTotalGB: Double
    /// Real memory usage percentage (0...100).
    public let memoryUsagePercent: Double
    /// Measured FPS from an active instrumented session, or `nil` when unavailable.
    public let measuredFPS: Double?
    /// Measured frame time in milliseconds, or `nil` when unavailable.
    public let measuredFrameTimeMS: Double?

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        cpuUsagePercent: Double,
        memoryUsedGB: Double,
        memoryTotalGB: Double,
        measuredFPS: Double? = nil,
        measuredFrameTimeMS: Double? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.cpuUsagePercent = cpuUsagePercent
        self.memoryUsedGB = memoryUsedGB
        self.memoryTotalGB = memoryTotalGB
        self.memoryUsagePercent = memoryTotalGB > 0 ? (memoryUsedGB / memoryTotalGB) * 100.0 : 0.0
        self.measuredFPS = measuredFPS
        self.measuredFrameTimeMS = measuredFrameTimeMS
    }
}
