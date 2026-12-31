// Switch2BT / Cyanide QuickLoader diagnostic
// Read-only: checks whether selected Objective-C classes are visible from
// SpringBoard. It does not register devices, change preferences, or modify iOS.
//
// Load this file with Cyanide QuickLoader, then inspect Cyanide's Log tab.
// A visible class is NOT proof that iOS permits virtual-controller registration.

(() => {
  const classes = [
    "UIApplication",
    "SpringBoard",
    "GCController",
    "GCVirtualController",
    "GCControllerElement",
    "GCDevice",
    "IOHIDManager",
    "IOHIDUserDevice",
    "IOHIDEventSystemClient",
    "IOHIDEventSystemConnection"
  ];

  log("=== Switch2BT HID visibility diagnostic ===");
  log("Execution context: Cyanide QuickLoader / SpringBoard");
  log("Read-only class lookup only; no controller is created.");

  classes.forEach((name) => {
    try {
      const pointer = r_class(name);
      log(name + " => " + String(pointer));
    } catch (error) {
      log(name + " => lookup error: " + String(error));
    }
  });

  log("=== End diagnostic ===");
})();
