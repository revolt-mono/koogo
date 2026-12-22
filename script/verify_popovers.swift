import AppKit
import ApplicationServices

func fail(_ message: String) -> Never {
  FileHandle.standardError.write(Data("\(message)\n".utf8))
  exit(1)
}

func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
  var value: CFTypeRef?
  AXUIElementCopyAttributeValue(element, name as CFString, &value)
  return value
}

func button(in element: AXUIElement, named name: String, depth: Int = 0) -> AXUIElement? {
  guard depth < 30 else { return nil }
  if
    attribute(element, kAXRoleAttribute) as? String == kAXButtonRole,
    attribute(element, kAXTitleAttribute) as? String == name
    || attribute(element, kAXDescriptionAttribute) as? String == name
  {
    return element
  }
  for child in attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] {
    if let found = button(in: child, named: name, depth: depth + 1) {
      return found
    }
  }
  return nil
}

func waitUntil(_ description: String, _ condition: () -> Bool) {
  let deadline = Date().addingTimeInterval(3)
  while !condition() {
    guard Date() < deadline else { fail(description) }
    Thread.sleep(forTimeInterval: 0.01)
  }
}

guard AXIsProcessTrusted() else { fail("Accessibility permission is required") }
let applications = NSRunningApplication.runningApplications(withBundleIdentifier: "com.revolt.koogo")
guard applications.count == 1 else { fail("Run the signed Koogo app first") }
let processIdentifier = applications[0].processIdentifier
let root = AXUIElementCreateApplication(processIdentifier)
let source = CGEventSource(stateID: .hidSystemState)
var eventNumber: Int64 = 1

func windows(_ options: CGWindowListOption = .optionOnScreenOnly) -> [[String: Any]] {
  CGWindowListCopyWindowInfo(options, 0) as? [[String: Any]] ?? []
}

func isOwned(_ window: [String: Any]) -> Bool {
  (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == processIdentifier
}

func frame(of window: [String: Any]) -> CGRect {
  (window[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) } ?? .zero
}

func panelWindows() -> [[String: Any]] {
  windows().filter { isOwned($0) && frame(of: $0).height > 40 }
}

let openWindows = panelWindows()
guard openWindows.count == 1 else { fail("Open the menu panel and close every other Koogo window") }
let panel = openWindows[0][kCGWindowNumber as String] as? Int

struct Trigger {
  init(named name: String) {
    guard
      let button = button(in: root, named: name),
      let position = attribute(button, kAXPositionAttribute),
      CFGetTypeID(position) == AXValueGetTypeID(),
      let size = attribute(button, kAXSizeAttribute),
      CFGetTypeID(size) == AXValueGetTypeID()
    else { fail("Open the menu panel and wait for \(name)") }
    var origin = CGPoint.zero
    var dimensions = CGSize.zero
    // swift cannot refine a core foundation type from its type id.
    guard
      AXValueGetValue(position as! AXValue, .cgPoint, &origin),
      AXValueGetValue(size as! AXValue, .cgSize, &dimensions)
    else { fail("Invalid trigger frame for \(name)") }
    self.name = name
    center = CGPoint(x: origin.x + dimensions.width / 2, y: origin.y + dimensions.height / 2)
  }

  let name: String
  let center: CGPoint

  var isPresented: Bool {
    guard
      let current = button(in: root, named: name),
      let value = attribute(current, kAXValueAttribute) as? String,
      value == "Expanded" || value == "Collapsed"
    else { fail("Presentation state unavailable for \(name)") }
    return value == "Expanded"
  }

  func click(count: Int) {
    // a popover can cover a trigger with buttons that act on the system.
    let topmost = windows([.optionOnScreenOnly, .excludeDesktopElements]).first { frame(of: $0).contains(center) }
    guard topmost?[kCGWindowNumber as String] as? Int == panel else { fail("Another window covers \(name)") }
    if CGEvent(source: nil)?.location != center {
      post(.mouseMoved)
    }
    eventNumber += 1
    for type in [CGEventType.leftMouseDown, .leftMouseUp] {
      post(type) {
        $0.setIntegerValueField(.mouseEventClickState, value: Int64(count))
        $0.setIntegerValueField(.mouseEventNumber, value: eventNumber)
      }
    }
  }

  func assertPresentation(_ expected: Bool) {
    waitUntil("\(name) stopped responding (expected expanded: \(expected))") {
      isPresented == expected && panelWindows().count == (expected ? 2 : 1)
    }
  }

  private func post(_ type: CGEventType, configure: (CGEvent) -> Void = { _ in }) {
    guard
      let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: center, mouseButton: .left)
    else { fail("Could not create mouse event") }
    configure(event)
    event.post(tap: .cghidEventTap)
    Thread.sleep(forTimeInterval: 0.01)
  }
}

let requestedTriggers = Array(CommandLine.arguments.dropFirst())
// the quick actions popover covers the banked reset trigger, so the two must not be neighbors.
let defaultTriggers = ["Quick Actions", "Codex Today model usage", "Codex 7 days model usage", "Banked reset details"]
let triggers = (requestedTriggers.isEmpty ? defaultTriggers : requestedTriggers).map(Trigger.init(named:))
for trigger in triggers {
  trigger.assertPresentation(false)
  var expected = false
  // native multi-clicks exercise a regression that accessibility presses and single clicks miss.
  for count in 1...6 {
    trigger.click(count: count)
    expected.toggle()
    trigger.assertPresentation(expected)
  }
  for length in [3, 4, 7, 8] {
    for count in 1...length {
      trigger.click(count: count)
      expected.toggle()
      Thread.sleep(forTimeInterval: 0.035)
    }
    trigger.assertPresentation(expected)
    trigger.click(count: length + 1)
    expected.toggle()
    trigger.assertPresentation(expected)
  }
  if expected {
    trigger.click(count: 1)
  }
  trigger.assertPresentation(false)
  // swiftlint:disable:next no_direct_standard_out_logs
  print("\(trigger.name): multi-click and burst input passed")
}

for (first, second) in zip(triggers, triggers.dropFirst()) {
  for (open, next) in [(first, second), (second, first)] {
    open.click(count: 1)
    open.assertPresentation(true)
    next.click(count: 1)
    next.assertPresentation(true)
    guard !open.isPresented else { fail("\(open.name) stayed open") }
    next.click(count: 1)
    next.assertPresentation(false)
  }
  // swiftlint:disable:next no_direct_standard_out_logs
  print("\(first.name) <-> \(second.name): switching passed")
}
