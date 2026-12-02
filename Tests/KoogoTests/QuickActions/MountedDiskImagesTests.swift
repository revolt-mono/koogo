import Foundation
import Testing

@testable import Koogo

struct MountedDiskImagesTests {
  @Test
  func `only ejectable disk images are accepted`() {
    #expect(diskImage() != nil)
    #expect(diskImage(deviceModel: "External Physical Volume") == nil)
    #expect(diskImage(isEjectable: false) == nil)
  }

  @Test
  func `an unnamed volume takes its mount directory name`() {
    #expect([nil, ""].map { diskImage(volumeName: $0)?.name } == ["Mount", "Mount"])
  }

  @Test
  func `the last image of each whole disk is kept in localized standard order`() throws {
    let diskImages = MountedDiskImages(
      try [("disk4", "First Volume"), ("disk5", "Disk 2"), ("disk4", "Disk 10")].map {
        try #require(diskImage(wholeDiskID: $0, volumeName: $1))
      }
    )

    #expect(diskImages?.values.map(\.name) == ["Disk 2", "Disk 10"])
  }

  private func diskImage(
    wholeDiskID: String = "disk4",
    volumeName: String? = "Example",
    isEjectable: Bool = true,
    deviceModel: String = "Disk Image",
  ) -> MountedDiskImage? {
    MountedDiskImage(
      wholeDiskID: wholeDiskID,
      volumeName: volumeName,
      mountURL: URL(filePath: "/Volumes/Mount"),
      isEjectable: isEjectable,
      deviceModel: deviceModel,
    )
  }
}
