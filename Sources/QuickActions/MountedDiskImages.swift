import AppKit
import DiskArbitration
import KoogoCore

struct MountedDiskImage: Sendable {
  init?(
    wholeDiskID: String,
    volumeName: String?,
    mountURL: URL,
    isEjectable: Bool,
    deviceModel: String?,
  ) {
    guard isEjectable, deviceModel == "Disk Image" else { return nil }

    self.wholeDiskID = wholeDiskID
    name = volumeName?.nonEmpty ?? mountURL.lastPathComponent
    self.mountURL = mountURL
  }

  let name: String

  fileprivate let wholeDiskID: String
  fileprivate let mountURL: URL
}

struct MountedDiskImages: Sendable {
  init?(_ diskImages: [MountedDiskImage]) {
    let imagesByWholeDisk = Dictionary(diskImages.map { ($0.wholeDiskID, $0) }) { _, last in last }
    guard !imagesByWholeDisk.isEmpty else {
      return nil
    }
    values = imagesByWholeDisk.values.sorted {
      $0.name.localizedStandardCompare($1.name) == .orderedAscending
    }
  }

  let values: [MountedDiskImage]

  @concurrent
  static func mounted() async throws -> MountedDiskImages? {
    let volumeKeys: Set<URLResourceKey> = [.volumeNameKey, .volumeIsEjectableKey]
    guard
      let volumeURLs = FileManager.default.mountedVolumeURLs(
        includingResourceValuesForKeys: Array(volumeKeys),
        options: .skipHiddenVolumes,
      ),
      let session = DASessionCreate(kCFAllocatorDefault)
    else {
      throw ScanFailure()
    }

    let diskImages = volumeURLs.compactMap { mountURL -> MountedDiskImage? in
      guard
        let values = try? mountURL.resourceValues(forKeys: volumeKeys),
        let disk = DADiskCreateFromVolumePath(kCFAllocatorDefault, session, mountURL as CFURL),
        let wholeDisk = DADiskCopyWholeDisk(disk),
        let wholeDiskName = DADiskGetBSDName(wholeDisk)
      else {
        return nil
      }
      let description = DADiskCopyDescription(wholeDisk) as? [String: Any]
      return MountedDiskImage(
        wholeDiskID: String(cString: wholeDiskName),
        volumeName: values.volumeName,
        mountURL: mountURL,
        isEjectable: values.volumeIsEjectable == true,
        deviceModel: description?[kDADiskDescriptionDeviceModelKey as String] as? String,
      )
    }
    return MountedDiskImages(diskImages)
  }

  @concurrent
  func eject() async throws {
    var firstFailure: any Error?
    for diskImage in values {
      do {
        try NSWorkspace.shared.unmountAndEjectDevice(at: diskImage.mountURL)
      } catch {
        firstFailure = firstFailure ?? error
      }
    }
    if let firstFailure {
      throw firstFailure
    }
  }

  private struct ScanFailure: LocalizedError {
    var errorDescription: String? {
      "Could not read mounted disk images."
    }
  }
}
