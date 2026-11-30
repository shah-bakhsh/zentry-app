"""Check accessibility labels and touch navigation on the installed test APK."""
import pathlib
import subprocess
import time
import xml.etree.ElementTree as ET
import re


def adb(*args):
    return subprocess.check_output(["adb", *args], timeout=25)


def find(label):
    for _ in range(15):
        adb("shell", "uiautomator", "dump", "/sdcard/zentry-ui.xml")
        tree = ET.fromstring(adb("exec-out", "cat", "/sdcard/zentry-ui.xml"))
        for node in tree.iter("node"):
            if label in (node.get("content-desc", ""), node.get("text", "")):
                return list(map(int, re.findall(r"\d+", node.attrib["bounds"])))
        time.sleep(1)
    raise AssertionError("Missing Android UI element: " + label)


def tap(label):
    left, top, right, bottom = find(label)
    adb("shell", "input", "tap", str((left+right)//2), str((top+bottom)//2))


def screenshot(name):
    pathlib.Path("screenshots").mkdir(exist_ok=True)
    pathlib.Path("screenshots", name + ".png").write_bytes(adb("exec-out", "screencap", "-p"))


find("Create your account")
screenshot("welcome")
tap("Create your account")
find("Already registered? Sign in")
screenshot("registration")
adb("shell", "input", "keyevent", "4")
tap("I already have an account")
find("Create a test account")
screenshot("sign-in")
print("Verified welcome, registration and sign-in routes on Android.")
