#!/bin/sh
# Sourced by the kit's simulator scripts (run-ipad-uitests.sh, run-ipad-simulator.sh), so they choose the same
# simulator: `. "$(dirname "$0")/simulator-choice.sh"`. It reads IPAD_SIMULATOR and FAMILY (iPad or iPhone).

# Prints the identifier, name and iOS version of the simulator named by IPAD_SIMULATOR, or otherwise of a FAMILY
# device on the newest installed iOS; nothing when there is none. An iPad mini is so narrow that an app may lay itself
# out differently, so it comes last, even behind an older iOS. Only a simulator somebody gave a name of its own comes
# after it: it may be signed in to an account, or hold data to keep.
chosen_simulator() {
    xcrun simctl list devices available --json | WANTED="${IPAD_SIMULATOR:-}" FAMILY="$FAMILY" /usr/bin/python3 -c '
import json
import os
import re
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


def words(text):
    return re.sub("[^a-z0-9]+", "-", text.lower()).strip("-")


# A new simulator is called what its device type is: iPad Pro 13-inch (M5) is of type iPad-Pro-13-inch-M5-12GB.
def has_own_name(device):
    kind = device.get("deviceTypeIdentifier", "").rsplit(".", 1)[-1]
    return bool(kind) and not words(kind).startswith(words(device["name"]))


# Among equal versions, the plain runtime comes before one made for a device, and then the preferred model: which one
# is listed last changes when somebody adds a simulator.
def rank(candidate):
    installed, plain, device = candidate
    if family != "iPad":
        return (not has_own_name(device), installed, plain, device["name"] == "iPhone 18 Pro")
    is_mini = "mini" in device["name"]
    return (not has_own_name(device), not is_mini, installed, plain, device["name"] == "iPad (A16)")


candidates = [
    (version(runtime), is_plain(runtime), device)
    for runtime, devices in runtimes.items() if "iOS" in runtime
    for device in devices
    if (device["name"] == wanted if wanted else device["name"].startswith(family))
]
candidates.sort(key=rank)
if candidates:
    installed, _, device = candidates[-1]
    if has_own_name(device) and not wanted:
        print("Only a simulator with a name of its own is installed. It may be signed in to an account.",
              file=sys.stderr)
    print(device["udid"], device["name"], "on iOS", ".".join(map(str, installed)))
'
}
