#!/usr/bin/env python3
"""App Store Connect setup for eSIMCompare's iPhone app, through the Founden platform's API door.

Usage: asc.py <step> [args]   (FOUNDEN_BACKEND_URL, FOUNDEN_COMPANY_ID, FOUNDEN_API_TOKEN in the environment)
  info                    the app, its appInfo and its 1.0 version ids
  listing                 category, age rating, content rights, subtitle, privacy URL, description, keywords, URLs
  price                   free, in every territory
  screenshots <dir>       uploads the PNGs in <dir> (sorted; the release's store-*.png, captioned) to the 6.9"/6.7" iPhone slot of en-US
  build <build number>    attaches that processed build to version 1.0
  review <phone>          review contact details + notes
  notes                   the review notes alone (the contact stays as saved)
  attach <mp4>            the file App Review reads beside the notes: the screen recording from a physical iPhone
  locales                 the English storefront listings beyond en-US (listing.json "locales"), each with its own keywords
  submit                  sends version 1.0 to App Review, again when it was rejected
The listing text lives in listing.json beside this file.
"""
import hashlib, json, os, sys, time, urllib.request, urllib.error

BASE = f"{os.environ['FOUNDEN_BACKEND_URL']}/enterprise/companies/{os.environ['FOUNDEN_COMPANY_ID']}/app-store/api/"
TOKEN = os.environ["FOUNDEN_API_TOKEN"]
BUNDLE = "co.esimcompare.app"
HERE = os.path.dirname(os.path.abspath(__file__))
META = json.load(open(os.path.join(HERE, "listing.json")))


def call(method, path, body=None):
    req = urllib.request.Request(BASE + path.lstrip("/"), method=method,
                                 data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Authorization": f"Bearer {TOKEN}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        raise SystemExit(f"{method} {path} -> {e.code}: {e.read().decode()[:1500]}")


def ids():
    apps = call("GET", f"v1/apps?filter[bundleId]={BUNDLE}")["data"]
    if not apps:
        raise SystemExit("No App Store record for co.esimcompare.app yet (made once in App Store Connect).")
    app = apps[0]["id"]
    infos = call("GET", f"v1/apps/{app}/appInfos")["data"]
    info = next((i for i in infos if i["attributes"].get("appStoreState") != "READY_FOR_SALE"), infos[0])["id"]
    versions = call("GET", f"v1/apps/{app}/appStoreVersions?filter[platform]=IOS")["data"]
    version = versions[0]["id"] if versions else None
    return app, info, version


def listing():
    app, info, version = ids()
    call("PATCH", f"v1/apps/{app}", {"data": {"type": "apps", "id": app, "attributes": {
        "contentRightsDeclaration": "USES_THIRD_PARTY_CONTENT"}}})
    call("PATCH", f"v1/appInfos/{info}", {"data": {"type": "appInfos", "id": info, "relationships": {
        "primaryCategory": {"data": {"type": "appCategories", "id": "TRAVEL"}},
        "secondaryCategory": {"data": {"type": "appCategories", "id": "UTILITIES"}}}}})
    age = call("GET", f"v1/appInfos/{info}/ageRatingDeclaration")["data"]
    none_fields = {
        "alcoholTobaccoOrDrugUseOrReferences", "contests", "gamblingSimulated",
        "gunsOrOtherWeapons", "horrorOrFearThemes", "matureOrSuggestiveThemes",
        "medicalOrTreatmentInformation", "profanityOrCrudeHumor",
        "sexualContentGraphicAndNudity", "sexualContentOrNudity",
        "violenceCartoonOrFantasy", "violenceRealistic",
        "violenceRealisticProlongedGraphicOrSadistic",
    }
    bool_fields = {
        "advertising", "ageAssurance", "datingAndRelationships", "gambling",
        "healthOrWellnessTopics", "lootBox", "messagingAndChat", "parentalControls",
        "sharedLocation", "socialMedia", "socialMediaAgeRestricted",
        "unrestrictedWebAccess", "userGeneratedContent",
    }
    attrs = {}
    for k in age["attributes"]:
        if k in none_fields:
            attrs[k] = "NONE"
        elif k in bool_fields:
            attrs[k] = False
    call("PATCH", f"v1/ageRatingDeclarations/{age['id']}", {"data": {"type": "ageRatingDeclarations", "id": age["id"], "attributes": attrs}})
    for loc in call("GET", f"v1/appInfos/{info}/appInfoLocalizations")["data"]:
        if loc["attributes"]["locale"] == "en-US":
            call("PATCH", f"v1/appInfoLocalizations/{loc['id']}", {"data": {"type": "appInfoLocalizations", "id": loc["id"], "attributes": {
                "name": META["name"], "subtitle": META["subtitle"], "privacyPolicyUrl": META["privacyPolicyUrl"]}}})
    call("PATCH", f"v1/appStoreVersions/{version}", {"data": {"type": "appStoreVersions", "id": version, "attributes": {
        "copyright": META["copyright"]}}})
    for loc in call("GET", f"v1/appStoreVersions/{version}/appStoreVersionLocalizations")["data"]:
        if loc["attributes"]["locale"] == "en-US":
            call("PATCH", f"v1/appStoreVersionLocalizations/{loc['id']}", {"data": {"type": "appStoreVersionLocalizations", "id": loc["id"], "attributes": {
                "description": META["description"], "keywords": META["keywords"], "promotionalText": META["promotionalText"],
                "supportUrl": META["supportUrl"], "marketingUrl": META["marketingUrl"]}}})
    print("listing set", app, info, version)


def price():
    app, _, _ = ids()
    points = call("GET", f"v1/apps/{app}/appPricePoints?filter[territory]=USA&limit=200")["data"]
    free = next(p for p in points if float(p["attributes"]["customerPrice"]) == 0)
    call("POST", "v1/appPriceSchedules", {
        "data": {"type": "appPriceSchedules", "relationships": {
            "app": {"data": {"type": "apps", "id": app}},
            "baseTerritory": {"data": {"type": "territories", "id": "USA"}},
            "manualPrices": {"data": [{"type": "appPrices", "id": "${free}"}]}}},
        "included": [{"type": "appPrices", "id": "${free}", "attributes": {"startDate": None},
                      "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": free["id"]}}}}]})
    territories = []
    url = "v1/territories?limit=200"
    while url:
        page = call("GET", url)
        territories += [t["id"] for t in page["data"]]
        nxt = page.get("links", {}).get("next")
        url = nxt.split("api.appstoreconnect.apple.com/", 1)[1] if nxt else None
    call("POST", "v2/appAvailabilities", {
        "data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": True}, "relationships": {
            "app": {"data": {"type": "apps", "id": app}},
            "territoryAvailabilities": {"data": [{"type": "territoryAvailabilities", "id": f"${{{t}}}"} for t in territories]}}},
        "included": [{"type": "territoryAvailabilities", "id": f"${{{t}}}", "attributes": {"available": True},
                      "relationships": {"territory": {"data": {"type": "territories", "id": t}}}} for t in territories]})
    print("free in", len(territories), "territories")


def screenshots(folder, display="APP_IPHONE_67"):
    _, _, version = ids()
    loc = next(l for l in call("GET", f"v1/appStoreVersions/{version}/appStoreVersionLocalizations")["data"] if l["attributes"]["locale"] == "en-US")
    sets = call("GET", f"v1/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets")["data"]
    s = next((x for x in sets if x["attributes"]["screenshotDisplayType"] == display), None)
    if s is None:
        s = call("POST", "v1/appScreenshotSets", {"data": {"type": "appScreenshotSets", "attributes": {"screenshotDisplayType": display},
             "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": loc["id"]}}}}})["data"]
    for old in call("GET", f"v1/appScreenshotSets/{s['id']}/appScreenshots")["data"]:
        call("DELETE", f"v1/appScreenshots/{old['id']}")
    for name in sorted(f for f in os.listdir(folder) if f.endswith(".png")):
        data = open(os.path.join(folder, name), "rb").read()
        shot = call("POST", "v1/appScreenshots", {"data": {"type": "appScreenshots", "attributes": {"fileName": name, "fileSize": len(data)},
               "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": s["id"]}}}}})["data"]
        for op in shot["attributes"]["uploadOperations"]:
            part = data[op["offset"]:op["offset"] + op["length"]]
            req = urllib.request.Request(op["url"], data=part, method=op["method"],
                                         headers={h["name"]: h["value"] for h in op.get("requestHeaders", [])})
            urllib.request.urlopen(req, timeout=120).read()
        call("PATCH", f"v1/appScreenshots/{shot['id']}", {"data": {"type": "appScreenshots", "id": shot["id"], "attributes": {
            "uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
        print("uploaded", name)


def preview(path, display="IPHONE_67"):
    """The app preview video (886 x 1920, 15-30 s) for the iPhone 6.9"/6.7" set, replacing any earlier one."""
    _, _, version = ids()
    loc = next(l for l in call("GET", f"v1/appStoreVersions/{version}/appStoreVersionLocalizations")["data"] if l["attributes"]["locale"] == "en-US")
    sets = call("GET", f"v1/appStoreVersionLocalizations/{loc['id']}/appPreviewSets")["data"]
    s = next((x for x in sets if x["attributes"]["previewType"] == display), None)
    if s is None:
        s = call("POST", "v1/appPreviewSets", {"data": {"type": "appPreviewSets", "attributes": {"previewType": display},
             "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": loc["id"]}}}}})["data"]
    for old in call("GET", f"v1/appPreviewSets/{s['id']}/appPreviews")["data"]:
        call("DELETE", f"v1/appPreviews/{old['id']}")
    data = open(path, "rb").read()
    name = os.path.basename(path)
    prev = call("POST", "v1/appPreviews", {"data": {"type": "appPreviews", "attributes": {"fileName": name, "fileSize": len(data), "mimeType": "video/mp4"},
           "relationships": {"appPreviewSet": {"data": {"type": "appPreviewSets", "id": s["id"]}}}}})["data"]
    for op in prev["attributes"]["uploadOperations"]:
        part = data[op["offset"]:op["offset"] + op["length"]]
        req = urllib.request.Request(op["url"], data=part, method=op["method"],
                                     headers={h["name"]: h["value"] for h in op.get("requestHeaders", [])})
        urllib.request.urlopen(req, timeout=300).read()
    call("PATCH", f"v1/appPreviews/{prev['id']}", {"data": {"type": "appPreviews", "id": prev["id"], "attributes": {
        "uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
    print("uploaded preview", name)


def build(number):
    app, _, version = ids()
    builds = call("GET", f"v1/builds?filter[app]={app}&filter[version]={number}")["data"]
    if not builds:
        raise SystemExit(f"build {number} not in App Store Connect yet")
    b = builds[0]
    print("build", b["id"], b["attributes"].get("processingState"))
    call("PATCH", f"v1/appStoreVersions/{version}/relationships/build", {"data": {"type": "builds", "id": b["id"]}})
    print("attached to", version)


def review(phone):
    _, _, version = ids()
    attrs = {"contactFirstName": "Yuma", "contactLastName": "Heymans", "contactPhone": phone, "contactEmail": "hello@esimcompare.co",
             "demoAccountRequired": False, "notes": META["reviewNotes"]}
    try:
        cur = call("GET", f"v1/appStoreVersions/{version}/appStoreReviewDetail")["data"]
    except SystemExit:
        cur = None
    if cur:
        call("PATCH", f"v1/appStoreReviewDetails/{cur['id']}", {"data": {"type": "appStoreReviewDetails", "id": cur["id"], "attributes": attrs}})
    else:
        call("POST", "v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": attrs,
             "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": version}}}}})
    print("review details set")


def attach(path):
    """The file App Review reads beside the notes (the screen recording from a physical iPhone), replacing an earlier one."""
    _, _, version = ids()
    detail = call("GET", f"v1/appStoreVersions/{version}/appStoreReviewDetail")["data"]["id"]
    for old in call("GET", f"v1/appStoreReviewDetails/{detail}/appStoreReviewAttachments")["data"]:
        call("DELETE", f"v1/appStoreReviewAttachments/{old['id']}")
    data = open(path, "rb").read()
    made = call("POST", "v1/appStoreReviewAttachments", {"data": {"type": "appStoreReviewAttachments",
           "attributes": {"fileName": os.path.basename(path), "fileSize": len(data)},
           "relationships": {"appStoreReviewDetail": {"data": {"type": "appStoreReviewDetails", "id": detail}}}}})["data"]
    for op in made["attributes"]["uploadOperations"]:
        part = data[op["offset"]:op["offset"] + op["length"]]
        req = urllib.request.Request(op["url"], data=part, method=op["method"],
                                     headers={h["name"]: h["value"] for h in op.get("requestHeaders", [])})
        urllib.request.urlopen(req, timeout=300).read()
    call("PATCH", f"v1/appStoreReviewAttachments/{made['id']}", {"data": {"type": "appStoreReviewAttachments", "id": made["id"], "attributes": {
        "uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
    print("attached for App Review", os.path.basename(path))


def notes():
    _, _, version = ids()
    cur = call("GET", f"v1/appStoreVersions/{version}/appStoreReviewDetail")["data"]
    call("PATCH", f"v1/appStoreReviewDetails/{cur['id']}", {"data": {"type": "appStoreReviewDetails", "id": cur["id"], "attributes": {"notes": META["reviewNotes"]}}})
    print("review notes set")


def locales():
    _, info, version = ids()
    have_info = {l["attributes"]["locale"]: l["id"] for l in call("GET", f"v1/appInfos/{info}/appInfoLocalizations")["data"]}
    for locale, extra in META.get("locales", {}).items():
        info_attrs = {"name": META["name"], "subtitle": META["subtitle"], "privacyPolicyUrl": META["privacyPolicyUrl"]}
        if locale in have_info:
            call("PATCH", f"v1/appInfoLocalizations/{have_info[locale]}", {"data": {"type": "appInfoLocalizations", "id": have_info[locale], "attributes": info_attrs}})
        else:
            call("POST", "v1/appInfoLocalizations", {"data": {"type": "appInfoLocalizations", "attributes": {"locale": locale, **info_attrs},
                 "relationships": {"appInfo": {"data": {"type": "appInfos", "id": info}}}}})
    # Re-fetch after appInfoLocalizations: Apple auto-creates matching version localizations when adding an appInfo locale.
    have_ver = {l["attributes"]["locale"]: l["id"] for l in call("GET", f"v1/appStoreVersions/{version}/appStoreVersionLocalizations")["data"]}
    for locale, extra in META.get("locales", {}).items():
        ver_attrs = {"description": META["description"], "keywords": extra["keywords"],
                     "promotionalText": extra["promotionalText"], "supportUrl": META["supportUrl"], "marketingUrl": META["marketingUrl"]}
        if locale in have_ver:
            call("PATCH", f"v1/appStoreVersionLocalizations/{have_ver[locale]}", {"data": {"type": "appStoreVersionLocalizations", "id": have_ver[locale], "attributes": ver_attrs}})
        else:
            call("POST", "v1/appStoreVersionLocalizations", {"data": {"type": "appStoreVersionLocalizations", "attributes": {"locale": locale, **ver_attrs},
                 "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": version}}}}})
        print("locale", locale)


def send(submission):
    """Hands one submission to App Review. Seconds after a build or a picture changed Apple answers "Version is not ready
    to be submitted yet, please try again later": that is a wait, never a refusal (22 Dec 2026)."""
    for turn in range(20):
        try:
            done = call("PATCH", f"v1/reviewSubmissions/{submission}", {"data": {"type": "reviewSubmissions", "id": submission,
                        "attributes": {"submitted": True}}})
            print("submitted", submission, done["data"]["attributes"].get("state"))
            return
        except SystemExit as why:
            if "try again later" not in str(why) or turn == 19:
                raise
            print("Apple is still preparing the version, asking again in 15 seconds", flush=True)
            time.sleep(15)


def submit():
    """Sends version 1.0 to App Review. A rejected submission stays open (UNRESOLVED_ISSUES) and Apple takes no second one
    beside it, so that one is sent again; where Apple refuses that, it is cancelled and a new one made. One that was made
    and not sent yet (READY_FOR_REVIEW) is the one to send."""
    app, _, version = ids()
    held = call("GET", f"v1/reviewSubmissions?filter[app]={app}&filter[platform]=IOS")["data"]
    waiting = next((r for r in held if r["attributes"].get("state") == "READY_FOR_REVIEW"), None)
    if waiting:
        return send(waiting["id"])
    rejected = [r for r in held if r["attributes"].get("state") == "UNRESOLVED_ISSUES"]
    for r in rejected:
        try:
            return send(r["id"])
        except SystemExit as why:
            if "try again later" in str(why):
                raise
            print("Apple does not take it again, cancelling it:", str(why)[:1500])
            call("PATCH", f"v1/reviewSubmissions/{r['id']}", {"data": {"type": "reviewSubmissions", "id": r["id"], "attributes": {"canceled": True}}})
    for _ in range(12):  # a cancelled submission takes a moment to let go of the version
        state = call("GET", f"v1/appStoreVersions/{version}")["data"]["attributes"].get("appStoreState")
        if not rejected or state in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "READY_FOR_REVIEW"):
            break
        time.sleep(5)
    sub = call("POST", "v1/reviewSubmissions", {"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
          "relationships": {"app": {"data": {"type": "apps", "id": app}}}}})["data"]
    call("POST", "v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
        "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub["id"]}},
        "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version}}}}})
    send(sub["id"])


if __name__ == "__main__":
    step = sys.argv[1]
    if step == "info":
        print(ids())
    elif step == "listing":
        listing()
    elif step == "price":
        price()
    elif step == "screenshots":
        screenshots(sys.argv[2], *(sys.argv[3:4]))
    elif step == "preview":
        preview(sys.argv[2], *(sys.argv[3:4]))
    elif step == "build":
        build(sys.argv[2])
    elif step == "review":
        review(sys.argv[2])
    elif step == "notes":
        notes()
    elif step == "attach":
        attach(sys.argv[2])
    elif step == "locales":
        locales()
    elif step == "submit":
        submit()
