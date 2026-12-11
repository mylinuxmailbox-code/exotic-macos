import ExoticCore
import SwiftUI

public enum ExoticTheme {
    // Unslopped neutral graphite ramp (Logic Pro / Keynote / Pages dark studio)
    public static let deepestSurface = Color(red: 0.059, green: 0.059, blue: 0.063)  // #0F0F10
    public static let canvasBackground = Color(red: 0.078, green: 0.078, blue: 0.082) // #141415
    public static let surfacePrimary = Color(red: 0.098, green: 0.098, blue: 0.106)   // #19191B
    public static let surfaceElevated = Color(red: 0.137, green: 0.137, blue: 0.145)  // #232325
    public static let hairline = Color.white.opacity(0.08)
    public static let hairlineStrong = Color.white.opacity(0.14)

    // Single restrained Exotic violet accent (used sparingly on primary actions & selection)
    public static let accent = Color(red: 0.486, green: 0.227, blue: 0.929)         // #7C3AED
    public static let accentMuted = Color(red: 0.427, green: 0.157, blue: 0.851)    // #6D28D9
    public static let accentHighlight = Color(red: 0.655, green: 0.545, blue: 0.980) // #A78BFA

    // Toned semantic status colors
    public static let statusHealthy = Color(red: 0.298, green: 0.765, blue: 0.541)  // #4CC38A
    public static let statusWarning = Color(red: 0.900, green: 0.670, blue: 0.280)
    public static let statusError = Color(red: 0.898, green: 0.282, blue: 0.302)    // #E5484D

    // Three quiet text roles
    public static let textPrimary = Color(red: 0.929, green: 0.929, blue: 0.929)    // #EDEDED
    public static let textSecondary = Color(red: 0.631, green: 0.631, blue: 0.651)  // #A1A1A6
    public static let textMuted = Color(red: 0.522, green: 0.522, blue: 0.545)      // #85858B
}
