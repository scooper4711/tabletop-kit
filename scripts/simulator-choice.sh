#!/bin/sh
# Sourced by the kit's simulator scripts (run-ipad-uitests.sh, run-ipad-simulator.sh), so they choose the same
# simulator: `. "$(dirname "$0")/simulator-choice.sh"`. It reads IPAD_SIMULATOR and FAMILY (iPad or iPhone).

# Prints the identifier, name and iOS version of the simulator named by IPAD_SIMULATOR, or otherwise of a FAMILY
# device on the newest installed iOS; nothing when there is none. An iPad mini is so narrow that an app may lay itself
# out differently, so it comes last, even behind an older iOS.
chosen_simulator() {
    xcrun simctl list devices available --json | WANTED="${IPAD_SIMULATOR:-}" FAMILY="$FAMILY" /usr/bin/python3 -c '
import json
import os
import sys

wanted = os.environ["WANTED"]
family = os.environ["FAMILY"]
runtimes = json.load(sys.stdin)["devices"]


# A runtime is iOS-27-2, or one made for a device, such as iOS-27-2-iPhone19-4: its version stops at the first part
# that is not a number (#215).
def version(runtime):
    installed = []
    for part in runtime.rsplit("iOS-", 1)[-1].split("-"):
        if not part.isdigit():
            break
        installed.append(int(part))
    return installed


def is_plain(runtime):
    return all(part.isdigit() for part in runtime.rsplit("iOS-", 1)[-1].split("-"))


# Among equal versions, the plain runtime comes before one made for a device.
def rank(candidate):
    installed, plain, device = candidate
    if family != "iPad":
        return (installed, plain)
    return ("mini" not in device["name"], installed, plain, device["name"] == "iPad (A16)")


candidates = [
    (version(runtime), is_plain(runtime), device)
    for runtime, devices in runtimes.items() if "iOS" in runtime
    for device in devices
    if (device["name"] == wanted if wanted else device["name"].startswith(family))
]
candidates.sort(key=rank)
if candidates:
    installed, _, device = candidates[-1]
    print(device["udid"], device["name"], "on iOS", ".".join(map(str, installed)))
'
}
