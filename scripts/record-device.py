"""Plays the eSIMCompare app on a PHYSICAL iPhone at Sauce Labs (their real-device cloud), which films the session: the screen
recording App Review asks of a new app (guideline 2.1). Upload the .ipa first:
  curl -u "$USER:$KEY" -X POST https://api.<region>.saucelabs.com/v1/storage/upload -F "payload=@ESIMCompare.ipa" -F "name=ESIMCompare.ipa"
Then: record-device.py <username> <file holding the access key> <region, e.g. us-west-1> <uploaded file name> [device id or name pattern]
Devices with their iOS versions: GET https://api.<region>.saucelabs.com/v1/rdc/devices (and /available). Take one on the newest iOS.
The film is the session's video.mp4 on Sauce Labs. Watch it whole before it goes to Apple (asc.py attach <mp4>)."""
import base64, json, sys, time, urllib.request, urllib.error
user, keyfile, region, app = sys.argv[1:5]
key = open(keyfile).read().strip()
HUB = f"https://ondemand.{region}.saucelabs.com/wd/hub"
AUTH = "Basic " + base64.b64encode(f"{user}:{key}".encode()).decode()
def call(method, path, body=None, timeout=300):
    req = urllib.request.Request(HUB + path, method=method, data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Content-Type": "application/json", "Authorization": AUTH})
    try:
        return json.load(urllib.request.urlopen(req, timeout=timeout))
    except urllib.error.HTTPError as e:
        raise SystemExit(f"{method} {path[:60]} -> {e.code} {e.read().decode()[:900]}")
caps = {"platformName": "iOS", "appium:automationName": "XCUITest", "appium:deviceName": sys.argv[5] if len(sys.argv) > 5 else "iPhone.*",
        "appium:app": f"storage:filename={app}", "appium:autoLaunch": False, "appium:newCommandTimeout": 240,
        "sauce:options": {"name": "eSIMCompare App Review recording", "appiumVersion": "latest", "resigningEnabled": True, "phoneOnly": True}}
s = call("POST", "/session", {"capabilities": {"alwaysMatch": caps, "firstMatch": [{}]}})["value"]
sid = s["sessionId"]; c = s["capabilities"]
print("session", sid, c.get("appium:deviceName") or c.get("deviceName"), c.get("appium:platformVersion") or c.get("platformVersion"), flush=True)
P = f"/session/{sid}"
BUNDLE = c.get("appium:bundleId") or c.get("bundleId") or "co.esimcompare.app"
def ex(script, *args): return call("POST", P + "/execute/sync", {"script": script, "args": list(args)}).get("value")
def find(using, value, wait=25):
    end = time.time() + wait
    while True:
        r = call("POST", P + "/elements", {"using": using, "value": value})["value"]
        if r: return list(r[0].values())[0]
        if time.time() > end: raise SystemExit("not found: " + value)
        time.sleep(1)
def pred(v, **k): return find("-ios predicate string", v, **k)
def tap(e): call("POST", P + f"/element/{e}/click", {})
def typ(e, t): call("POST", P + f"/element/{e}/value", {"text": t})
def swipe(d): ex("mobile: swipe", {"direction": d, "velocity": 900})
def step(name): print(time.strftime("%H:%M:%S"), name, flush=True)
try:
    step("home"); ex("mobile: pressButton", {"name": "home"}); time.sleep(2)
    step("launch"); ex("mobile: activateApp", {"bundleId": BUNDLE}); time.sleep(5)
    step("search"); f = pred("type == 'XCUIElementTypeSearchField'"); tap(f); time.sleep(1); typ(f, "Japan"); time.sleep(2)
    step("open Japan"); tap(pred("type == 'XCUIElementTypeButton' AND label CONTAINS 'Japan'")); time.sleep(6)
    step("10 GB"); tap(pred("type == 'XCUIElementTypeButton' AND label == '10 GB'")); time.sleep(4)
    step("longer trip"); inc = pred("type == 'XCUIElementTypeButton' AND label CONTAINS 'ncrement'"); tap(inc); time.sleep(1); tap(inc); time.sleep(4)
    step("save"); tap(pred("type == 'XCUIElementTypeButton' AND label == 'Save this trip'")); time.sleep(2)
    step("scroll"); swipe("up"); time.sleep(3); swipe("up"); time.sleep(3); swipe("down"); swipe("down"); time.sleep(2)
    step("plan page in Safari"); tap(pred("type == 'XCUIElementTypeButton' AND label BEGINSWITH 'View plan at'")); time.sleep(9)
    step("back to the app"); ex("mobile: activateApp", {"bundleId": BUNDLE}); time.sleep(3)
    step("reminder"); tap(pred("type == 'XCUIElementTypeSwitch'")); time.sleep(3)
    r = call("POST", P + "/elements", {"using": "-ios predicate string", "value": "type == 'XCUIElementTypeButton' AND label == 'Allow'"})["value"]
    if r: tap(list(r[0].values())[0])
    else:
        try: ex("mobile: alert", {"action": "accept"})
        except SystemExit as e: print("no alert", str(e)[:120])
    time.sleep(4)
    step("install tab"); tap(pred("type == 'XCUIElementTypeButton' AND label == 'Install'")); time.sleep(4)
    step("paste sample"); t = pred("type IN {'XCUIElementTypeTextField','XCUIElementTypeTextView'}"); tap(t); time.sleep(1); typ(t, "LPA:1$smdp.example.com$TRAVEL-ESIM-2027"); time.sleep(4)
    swipe("up"); time.sleep(4)
    step("done")
finally:
    call("DELETE", P); print("ended", sid)
