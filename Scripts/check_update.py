#!/usr/bin/env python3
"""Checks that updating Glass from an older release keeps a student's work. Run it before every upload.

    python3 Scripts/check_update.py

It builds each release in OLD from its git tag and makes a student with that release's own code: a streak,
practice, exams, roleplays, their own questions, bookmarks and Shop items. Then the app as it is in this
folder now, saved or not, opens that data, and every old record is compared. It also kills the update partway
and damages a database file.

It runs on the Mac without the simulator and never touches the real app's data: every copy reads and writes a
temporary folder and settings of its own. It cannot test a phone, how long the first launch takes on one, or
how the screens look.

Old releases are built once and kept in ~/Library/Caches/glass-update-test, which is safe to delete.
When a version ships, tag it and add it to OLD.
"""
import argparse, hashlib, json, os, plistlib, re, shutil, sqlite3, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = "LCVI DECA Study App"
HARNESS = ROOT / "Scripts" / "update_test"
CACHE = Path.home() / "Library/Caches/glass-update-test"
DOMAIN = "local.glass-update-test"

# Name, tag, compiler flags for seed.swift.
OLD = [("1.0", "v10-submitted", ["-D", "V10"]), ("2.0", "v16-before-v3", [])]

# Settings an update changes on purpose. Anything else that changes is a failure, so a new migration has to
# be added here with the value it should give.
REWRITTEN = {"seededVersion", "widget.snapshot.v1"}
MIGRATED = {"1.0": {"appIcon": "AppIconMichromaEmerald", "appTheme": "theme.orange"}, "2.0": {}}
# 1.0 saved exam mistakes in the shuffled order, and the update corrects them. wrong_mistakes() checks the result.
REPAIRED = {"1.0": {("ZMISTAKE", "ZSELECTEDINDEX"), ("ZMISTAKE", "ZCORRECTINDEX")}, "2.0": set()}

KEYS = {"ZDAILYPROGRESS": "ZDAYKEY", "ZPIMASTERY": "ZCODE", "ZACHIEVEMENTRECORD": "ZCODE",
        "ZMISTAKE": "ZQUESTIONID", "ZSRRECORD": "ZQUESTIONID"}
BUNDLED = {"ZQUESTION", "ZROLEPLAYPROMPT"}

PATCHES = [
    (r"(?m)^@main\s*$", ""),
    (r"UserDefaults\(suiteName: appGroupID\)", "UserDefaults(suiteName: scratchGroup)"),
    (r"FileManager\.default\.containerURL\(forSecurityApplicationGroupIdentifier: appGroupID\) != nil", "true"),
    (r"\(try\? fm\.url\(for: \.applicationSupportDirectory,\s*in: \.userDomainMask,\s*appropriateFor: nil,\s*create: true\)\)",
     "(scratchSupport as URL?)"),
    (r"(?:FileManager\.default|fm)\.urls\(for: \.(?:applicationSupport|document)Directory,\s*in: \.userDomainMask\)", "[scratchSupport]"),
    (r"URL\(fileURLWithPath: NSHomeDirectory\(\)\)", "scratchSupport"),
]
# Anything here that survives the patches could reach the real app's data.
REACHES_OUT = re.compile(r"\.applicationSupportDirectory|\.documentDirectory|\.cachesDirectory|\.libraryDirectory|"
                         r"containerURL\(|suiteName: (?!scratchGroup)|NSHomeDirectory|homeDirectoryForCurrentUser")
SCRATCH = '''import Foundation
nonisolated let scratchSupport = URL(fileURLWithPath: ProcessInfo.processInfo.environment["UPDATE_TEST_DIR"]!, isDirectory: true)
nonisolated let scratchGroup = ProcessInfo.processInfo.environment["UPDATE_TEST_GROUP"]!
'''

failures = []


def check(name, good, detail=""):
    print(f"  {'ok  ' if good else 'FAIL'}  {name}" + (f"  {detail}" if detail and not good else ""))
    if not good:
        failures.append(name)


# MARK: building

def build(name, source, main, flags):
    """Compiles a patched copy of `source` (a folder of Swift) and returns its folder in the cache."""
    files = {}
    for path in sorted(source.rglob("*.swift")):
        text = path.read_text()
        for pattern, new in PATCHES:
            text = re.sub(pattern, new, text)
        for n, line in enumerate(text.splitlines(), 1):
            if not line.lstrip().startswith("//") and REACHES_OUT.search(line):
                sys.exit(f"{path.name}:{n} of {name} could reach real app data. Add a patch for it to PATCHES:\n  {line.strip()}")
        files[str(path.relative_to(source))] = text
    files["UpdateTestMain.swift"] = (HARNESS / main).read_text()
    files["UpdateTestScratch.swift"] = SCRATCH
    generated = sorted((source / "Data/Generated").glob("*.json"))

    sdk = subprocess.check_output(["xcrun", "--sdk", "macosx", "--show-sdk-path"], text=True).strip()
    swift = subprocess.check_output(["xcrun", "swiftc", "--version"], text=True, stderr=subprocess.DEVNULL)
    options = ["-Onone", "-j6", "-swift-version", "5", "-default-isolation", "MainActor",
               "-enable-upcoming-feature", "MemberImportVisibility",
               "-enable-upcoming-feature", "NonisolatedNonsendingByDefault",
               "-enable-upcoming-feature", "InferIsolatedConformances", "-D", "DEBUG", *flags, "-parse-as-library",
               "-target", "arm64-apple-ios17.0-macabi", "-sdk", sdk,
               "-Fsystem", f"{sdk}/System/iOSSupport/System/Library/Frameworks",
               "-I", f"{sdk}/System/iOSSupport/usr/lib/swift", "-L", f"{sdk}/System/iOSSupport/usr/lib/swift"]
    digest = hashlib.sha256(repr((swift, options, sorted(files.items()))).encode())
    for path in generated:
        digest.update(path.name.encode() + path.read_bytes())
    folder = CACHE / f"{name}-{digest.hexdigest()[:16]}"
    if (folder / "app").exists():
        print(f"{name}: already built")
        return folder

    started = time.time()
    CACHE.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=CACHE, prefix="building-") as work:
        work = Path(work)
        for relative, text in files.items():
            (work / "src" / relative).parent.mkdir(parents=True, exist_ok=True)
            (work / "src" / relative).write_text(text)
        (work / "out").mkdir()
        for path in generated:
            shutil.copy(path, work / "out")
        result = subprocess.run(["xcrun", "swiftc", *options, *[str(work / "src" / f) for f in files], "-o", str(work / "out/app")],
                                capture_output=True, text=True, cwd=work)
        if result.returncode:
            errors = [l for l in (result.stdout + result.stderr).splitlines() if "error:" in l]
            sys.exit(f"{name} did not build:\n" + "\n".join(errors[:20] or [result.stderr[-2000:]]))
        # Only the newest build of each version is worth its space.
        for old in CACHE.glob(f"{name}-*"):
            shutil.rmtree(old)
        shutil.move(work / "out", folder)
    print(f"{name}: built in {time.time() - started:.0f}s")
    return folder


def old_source(tag, into):
    archive = subprocess.run(["git", "archive", tag, APP], cwd=ROOT, capture_output=True, check=True).stdout
    into.mkdir()
    subprocess.run(["tar", "x", "-C", str(into)], input=archive, check=True)
    return into / APP


# MARK: one student

class Student:
    """A folder for the database and two settings domains, as one install of the app has."""

    def __init__(self, work, name):
        self.name, self.work = name, work
        self.folder = work / "data" / name
        self.standard, self.group = f"{DOMAIN}.{name}", f"{DOMAIN}.group.{name}"
        self.out = work / f"{name}.json"
        self.forget()

    def forget(self):
        for domain in (self.standard, self.group):
            subprocess.run(["defaults", "delete", domain], capture_output=True)
            # That leaves an empty file behind.
            (Path.home() / f"Library/Preferences/{domain}.plist").unlink(missing_ok=True)

    def copy(self, name):
        other = Student(self.work, name)
        shutil.copytree(self.folder, other.folder)
        for mine, theirs in ((self.standard, other.standard), (self.group, other.group)):
            exported = subprocess.run(["defaults", "export", mine, "-"], capture_output=True).stdout
            subprocess.run(["defaults", "import", theirs, "-"], input=exported, check=True)
        return other

    def start(self, version):
        self.folder.mkdir(parents=True, exist_ok=True)
        self.out.unlink(missing_ok=True)
        contents = self.work / "apps" / f"{version.name}-{self.name}.app" / "Contents"
        if not contents.exists():
            (contents / "MacOS").mkdir(parents=True)
            subprocess.run(["cp", "-c", str(version / "app"), str(contents / "MacOS/app")], check=True)
            (contents / "Resources").mkdir()
            for path in version.glob("*.json"):
                subprocess.run(["cp", "-c", str(path), str(contents / "Resources")], check=True)
            (contents / "Info.plist").write_bytes(plistlib.dumps({
                "CFBundleExecutable": "app", "CFBundleIdentifier": self.standard,
                "CFBundlePackageType": "APPL", "LSUIElement": True}))
            subprocess.run(["codesign", "-s", "-", "-f", str(contents.parent)], capture_output=True, check=True)
        self.log = open(self.work / f"{self.name}.log", "w")
        return subprocess.Popen([str(contents / "MacOS/app")], stdout=self.log, stderr=self.log, env={
            **os.environ, "UPDATE_TEST_DIR": str(self.folder), "UPDATE_TEST_GROUP": self.group, "UPDATE_TEST_OUT": str(self.out)})

    def run(self, version):
        process = self.start(version)
        try:
            process.wait(120)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
        if not self.out.exists():
            tail = "\n".join((self.work / f"{self.name}.log").read_text(errors="replace").splitlines()[-15:])
            print(f"  {self.name} crashed or hung (exit {process.returncode}):\n{tail[-3000:]}")
            return None
        return json.loads(self.out.read_text())

    @property
    def store(self):
        return self.folder / "DECAStudy/DECAStudy.sqlite"

    def questions(self):
        try:
            with sqlite3.connect(f"file:{self.store}?mode=ro", uri=True, timeout=0.05) as db:
                return db.execute("select count(*) from ZQUESTION").fetchone()[0]
        except sqlite3.Error:
            return 0

    def tables(self):
        db = sqlite3.connect(f"file:{self.store}?mode=ro", uri=True)
        db.row_factory = sqlite3.Row
        names = [r[0] for r in db.execute("select name from sqlite_master where type='table' and name glob 'Z[A-Z]*'")]
        found = {n: [{k: r[k] for k in r.keys() if k not in ("Z_PK", "Z_ENT", "Z_OPT")} for r in db.execute(f"select * from {n}")]
                 for n in names}
        db.close()
        return found

    def settings(self, domain):
        exported = subprocess.run(["defaults", "export", domain, "-"], capture_output=True).stdout
        return plistlib.loads(exported) if exported else {}

    def everything(self):
        return self.tables(), self.settings(self.group), self.settings(self.standard)


# MARK: comparing

def compare(release, before, after):
    """Every way `after` is worse than `before`, as sentences."""
    problems = []
    (old, group, standard), (new, new_group, new_standard) = before, after
    if len(old) < 13:
        problems.append(f"only {len(old)} tables were read from the old data")
    for table, rows in old.items():
        if table not in new:
            problems.append(f"{table} is gone")
            continue
        key, found = KEYS.get(table, "ZID"), {}
        for row in new[table]:
            found.setdefault(row[key], []).append(row)
        doubled = sum(len(r) > 1 for r in found.values())
        if doubled:
            problems.append(f"{table}: {doubled} records doubled")
        lost, changed = 0, {}
        for row in rows:
            # The app may rewrite or retire its own questions, but not what the student made of them.
            theirs = table not in BUNDLED or not row.get("ZISSAMPLE", 1) or row.get("ZISBOOKMARKED") \
                or "REWORDED" in (row.get("ZTEXT") or "")
            match = found.get(row[key], [None])[0]
            if match is None:
                lost += bool(theirs)
                continue
            if table in BUNDLED:
                written = not row.get("ZISSAMPLE", 1) or "REWORDED" in (row.get("ZTEXT") or "")
                fields = ["ZTEXT", "ZCHOICEA", "ZCHOICEB", "ZCHOICEC", "ZCHOICED", "ZCORRECTINDEX", "ZISBOOKMARKED"] \
                    if written and table == "ZQUESTION" else ["ZISBOOKMARKED"] if "ZISBOOKMARKED" in row else []
            else:
                fields = [f for f in row if (table, f) not in REPAIRED[release]]
            for field in fields:
                if match.get(field) != row[field]:
                    changed[field] = changed.get(field, 0) + 1
        if lost:
            problems.append(f"{table}: {lost} of the student's records lost")
        if changed:
            problems.append(f"{table}: changed {changed}")
    for was, now in ((group, new_group), (standard, new_standard)):
        for name, value in was.items():
            got, wanted = now.get(name), MIGRATED[release].get(name, value)
            if name == "ownedAppItems":
                missing = set(value) - set(got or [])
                if missing:
                    problems.append(f"Shop items lost: {sorted(missing)}")
            elif name == "streakState":
                kept = json.loads(got) if got else {}
                if any(kept.get(k) != v for k, v in json.loads(value).items()):
                    problems.append("the streak changed")
            elif name not in now:
                problems.append(f"the setting {name} is gone")
            elif name not in REWRITTEN and got != wanted:
                problems.append(f"the setting {name} is {got!r}, not {wanted!r}")
    return problems


def wrong_mistakes(seeded, opened):
    """Mistakes that show an answer the student did not pick, or mark the wrong one correct."""
    shown = opened["mistakes"]
    bad = [q for q, pick in seeded["truth"].items() if q not in shown or shown[q][0] != pick or shown[q][1] != shown[q][2]]
    return bad + [q for q in shown if q not in seeded["truth"]]


def same_totals(seeded, opened):
    return [f"{k} {seeded[k]} became {opened[k]}" for k in ("streak", "longest", "coins", "answered", "exams") if seeded[k] != opened[k]] \
        + ([] if opened["onboarded"] else ["setup starts again"])


def main():
    options = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    options.add_argument("--app", type=Path, default=ROOT / APP, help="a different copy of the app's source to test")
    options = options.parse_args()
    started = time.time()
    with tempfile.TemporaryDirectory(prefix="glass-update-test-") as work:
        work = Path(work)
        # One at a time, since each build already uses every core and this has to run on 8 GB.
        built = {release: build(release, old_source(tag, work / release), "seed.swift", flags) for release, tag, flags in OLD}
        current = build("current" if options.app == ROOT / APP else "other", options.app, "open.swift", [])
        students = []

        def student(name, copy_of=None):
            made = copy_of.copy(name) if copy_of else Student(work, name)
            students.append(made)
            return made

        try:
            with ThreadPoolExecutor(3) as pool:
                run(pool, student, built, current)
        finally:
            for one in students:
                one.forget()
    print(f"\n{len(failures)} failed" if failures else "\nEverything a student had was kept", f"({time.time() - started:.0f}s)")
    sys.exit(bool(failures))


def run(pool, student, built, current):
    olds = {release: student(release.replace(".", "-")) for release in built}
    seeded = dict(zip(olds, pool.map(lambda r: olds[r].run(built[r]), olds)))
    if not all(seeded.values()):
        sys.exit("An old release could not make its student, so nothing was tested.")
    before = {release: one.everything() for release, one in olds.items()}
    first = olds["1.0"]
    cuts = {f"cut-{n}": n for n in (0, 1000, 3500, 7000)}
    copies = {name: student(name, first) for name in cuts}
    broken = student("broken", first)

    def update(release):
        one = olds[release]
        opened = one.run(current)
        after = one.everything() if opened else None
        again = one.run(current) if opened else None
        return opened, after, again, one.everything() if again else None

    def cut(name):
        """Kills the update once this many questions are on disk (0: before it has written any)."""
        one, rows = copies[name], cuts[name]
        process, start = one.start(current), time.time()
        while process.poll() is None and time.time() - start < 60:
            if (time.time() - start > 0.15) if rows == 0 else one.questions() >= rows:
                process.kill()
            time.sleep(0.002)
        process.kill()
        process.wait()
        killed, written = not one.out.exists(), one.questions()
        opened = one.run(current)
        return killed, written, opened, one.everything() if opened else None

    def damage():
        with open(broken.store, "r+b") as file:
            file.write(b"not a database. " * 512)
        was = {p.name: p.read_bytes() for p in broken.store.parent.glob("DECAStudy.sqlite*") if not p.name.endswith("-shm")}
        opened = broken.run(current)
        kept = {p.name: p.read_bytes() for p in (broken.store.parent / "Recovery").rglob("DECAStudy.sqlite*")}
        return opened, all(kept.get(n) == data for n, data in was.items())

    updates = {r: pool.submit(update, r) for r in olds}
    cutting = {n: pool.submit(cut, n) for n in cuts}
    damaging = pool.submit(damage)

    for release in olds:
        opened, after, again, later = updates[release].result()
        print(f"\nUpdating from {release}")
        check("the app opens", opened is not None)
        if not opened:
            continue
        print(f"        {opened['questions']} questions, {opened['answered']} answered, opened in {opened['took']:.1f}s on this Mac")
        problems = compare(release, before[release], after) + same_totals(seeded[release], opened)
        check("every record and setting is kept", not problems, "; ".join(problems))
        bad = wrong_mistakes(seeded[release], opened)
        check(f"all {len(seeded[release]['truth'])} mistakes show what the student picked", not bad, f"{len(bad)} wrong")
        problems = compare(release, before[release], later) + same_totals(opened, again) if again else ["it did not open"]
        for table in after[0]:
            if again and sorted(map(repr, after[0][table])) != sorted(map(repr, later[0][table])):
                problems.append(f"{table} changed")
        check("opening it a second time changes nothing", not problems, "; ".join(problems))

    whole = updates["1.0"].result()[0]
    print("\nUpdating from 1.0, killed partway")
    for name, rows in cuts.items():
        killed, written, opened, after = cutting[name].result()
        label = f"killed with {written:,} questions on disk"
        problems = [] if killed else ["the update finished before it was killed"]
        problems += compare("1.0", before["1.0"], after) + same_totals(seeded["1.0"], opened) if opened else ["it did not open again"]
        if opened and whole and opened["questions"] != whole["questions"]:
            problems.append(f"{opened['questions']} questions, not {whole['questions']}")
        if opened and wrong_mistakes(seeded["1.0"], opened):
            problems.append("mistakes show the wrong answers")
        check(label, not problems, "; ".join(problems))

    opened, untouched = damaging.result()
    print("\nUpdating from 1.0 with a damaged database")
    check("the app opens", opened is not None)
    if opened:
        kept = [k for k in ("streak", "longest", "coins") if opened[k] != seeded["1.0"][k]]
        check("the streak and coins are kept", not kept, ", ".join(kept))
        check("it says so, and keeps the damaged files unchanged", opened["recovered"] and untouched)


if __name__ == "__main__":
    main()
