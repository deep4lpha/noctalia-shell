import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Services.Control
import qs.Services.UI

Item {
  id: root

  // Registry to store references to active custom buttons by their user-defined identifier
  // Changed from single reference to array of references to support multi-monitor setups
  property var customButtonRegistry: ({})

  // Queue for buttons that tried to register before the service was globally available
  property var _pendingButtons: []

  Component.onCompleted: {
    Logger.i("CustomButtonIPCService", "Service started");

    // Make this service globally accessible
    if (typeof Qt !== 'undefined' && Qt && Qt.application) {
      Qt.application.customButtonIPCService = root;
    }

    // Process any buttons that tried to register before we were ready
    if (_pendingButtons.length > 0) {
      Logger.i("CustomButtonIPCService", `Processing ${_pendingButtons.length} pending button registration(s)`);
      for (var i = 0; i < _pendingButtons.length; i++) {
        registerButton(_pendingButtons[i]);
      }
      _pendingButtons = [];
    }
  }

  // Register a custom button instance
  function registerButton(button) {
    if (!button || !button.ipcIdentifier) {
      Logger.w("CustomButtonIPCService", "Cannot register button without ipcIdentifier");
      return false;
    }

    var id = button.ipcIdentifier;
    if (!customButtonRegistry[id]) {
      customButtonRegistry[id] = [];
    }

    // Avoid duplicate registration of the same instance
    for (var i = 0; i < customButtonRegistry[id].length; i++) {
      if (customButtonRegistry[id][i] === button) {
        Logger.d("CustomButtonIPCService", `Button already registered with identifier: ${id}`);
        return true;
      }
    }

    customButtonRegistry[id].push(button);
    Logger.d("CustomButtonIPCService", `Registered button with identifier: ${id} (${customButtonRegistry[id].length} instance(s))`);
    return true;
  }

  // Queue a button for later registration (called when service isn't ready yet)
  function queueButton(button) {
    if (!button || !button.ipcIdentifier) {
      return false;
    }
    // Avoid duplicates in the queue
    for (var i = 0; i < _pendingButtons.length; i++) {
      if (_pendingButtons[i] === button) {
        return true;
      }
    }
    _pendingButtons.push(button);
    Logger.d("CustomButtonIPCService", `Queued button with identifier: ${button.ipcIdentifier} for later registration`);
    return true;
  }

  // Unregister a custom button instance
  function unregisterButton(button) {
    if (!button || !button.ipcIdentifier) {
      return false;
    }

    var id = button.ipcIdentifier;
    if (!customButtonRegistry[id]) {
      return false;
    }

    for (var i = 0; i < customButtonRegistry[id].length; i++) {
      if (customButtonRegistry[id][i] === button) {
        customButtonRegistry[id].splice(i, 1);
        Logger.d("CustomButtonIPCService", `Unregistered button with identifier: ${id} (${customButtonRegistry[id].length} instance(s) remaining)`);
        if (customButtonRegistry[id].length === 0) {
          delete customButtonRegistry[id];
        }
        return true;
      }
    }
    return false;
  }

  // Find all buttons by identifier
  function findButtons(identifier) {
    var buttons = customButtonRegistry[identifier];
    if (!buttons || buttons.length === 0) {
      return null;
    }
    return buttons;
  }

  // Keep backward compatibility: find first button by identifier
  function findButton(identifier) {
    var buttons = findButtons(identifier);
    return buttons ? buttons[0] : null;
  }

  // Helper: execute an action on all button instances for a given identifier
  function _forEachButton(identifier, callback) {
    var buttons = findButtons(identifier);
    if (!buttons) {
      Logger.w("CustomButtonIPCService", `Button with identifier '${identifier}' not found`);
      return false;
    }
    for (var i = 0; i < buttons.length; i++) {
      callback(buttons[i]);
    }
    return true;
  }

  // IpcHandler for custom button commands using short alias 'cb'
  IpcHandler {
    target: "cb"

    // Handle left click: cb left "identifier"
    function left(identifier: string) {
      if (!_forEachButton(identifier, function(button) {
        if (button.leftClickExec || button.textCommand) {
          button.clicked();
        }
      })) return;
      Logger.i("CustomButtonIPCService", `Triggered left click on button '${identifier}'`);
    }

    // Handle right click: cb right "identifier"
    function right(identifier: string) {
      if (!_forEachButton(identifier, function(button) {
        if (button.rightClickExec) {
          button.rightClicked();
        }
      })) return;
      Logger.i("CustomButtonIPCService", `Triggered right click on button '${identifier}'`);
    }

    // Handle middle click: cb middle "identifier"
    function middle(identifier: string) {
      if (!_forEachButton(identifier, function(button) {
        if (button.middleClickExec) {
          button.middleClicked();
        }
      })) return;
      Logger.i("CustomButtonIPCService", `Triggered middle click on button '${identifier}'`);
    }

    // Handle wheel up: cb up "identifier"
    function up(identifier: string) {
      if (!_forEachButton(identifier, function(button) {
        if (button.wheelMode === "separate" && button.wheelUpExec) {
          button.wheeled(1);
        }
      })) return;
      Logger.i("CustomButtonIPCService", `Triggered wheel up on button '${identifier}'`);
    }

    // Handle wheel down: cb down "identifier"
    function down(identifier: string) {
      if (!_forEachButton(identifier, function(button) {
        if (button.wheelMode === "separate" && button.wheelDownExec) {
          button.wheeled(-1);
        }
      })) return;
      Logger.i("CustomButtonIPCService", `Triggered wheel down on button '${identifier}'`);
    }

    // Handle wheel action: cb wheel "identifier"
    function wheel(identifier: string) {
      if (!_forEachButton(identifier, function(button) {
        if (button.wheelMode === "unified" && button.wheelExec) {
          button.wheeled(1);
        }
      })) return;
      Logger.i("CustomButtonIPCService", `Triggered wheel action on button '${identifier}'`);
    }

    // Handle refresh: cb refresh "identifier"
    function refresh(identifier: string) {
      if (!_forEachButton(identifier, function(button) {
        if (button.textCommand && button.textCommand.length > 0 && !button.textStream) {
          button.runTextCommand();
        }
      })) return;
      Logger.i("CustomButtonIPCService", `Triggered refresh on button '${identifier}'`);
    }
  }
}
