import Foundation
import ProPresenterSchema

/// The one ProPresenter version written files are stamped with: the version installed on the
/// development Mac (PL-3). The only place these numbers live; the version check will make it public.
enum TargetVersion {
    static let major: UInt32 = 21
    static let minor: UInt32 = 2
    static let build = "352452646"

    /// ProPresenter on macOS at the target version, on the macOS this runs on.
    static var applicationInfo: RVData_ApplicationInfo {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        var info = RVData_ApplicationInfo()
        info.platform = .macos
        info.platformVersion.majorVersion = UInt32(os.majorVersion)
        info.platformVersion.minorVersion = UInt32(os.minorVersion)
        info.platformVersion.patchVersion = UInt32(os.patchVersion)
        info.application = .propresenter
        info.applicationVersion.majorVersion = major
        info.applicationVersion.minorVersion = minor
        info.applicationVersion.build = build
        return info
    }
}
