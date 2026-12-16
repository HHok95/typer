#!/usr/bin/env python3
"""Write ios/KhmerSwift.xctestplan with the target ids from the generated project.

XcodeGen gives each target a new id when project.yml changes. The test plan has to
name those ids or Xcode Cloud's Test action does not see the tests. Run this after
`xcodegen generate`.
"""
import json
import pathlib
import re

root = pathlib.Path(__file__).resolve().parent
project = (root / "KhmerSwift.xcodeproj" / "project.pbxproj").read_text()
names = [
    "KhmerSwift",
    "KhmerSwiftShots",
    "KhmerSwiftSystemShots",
    "KhmerSwiftUITests",
]
ids = {}
for name in names:
    match = re.search(
        rf"([A-F0-9]{{24}}) /\* {name} \*/ = \{{\s*isa = PBXNativeTarget;",
        project,
    )
    if not match:
        raise SystemExit(f"no PBXNativeTarget id for {name}")
    ids[name] = match.group(1)


def target(name):
    body = {
        "target": {
            "containerPath": "container:KhmerSwift.xcodeproj",
            "identifier": ids[name],
            "name": name,
        }
    }
    if name == "KhmerSwiftUITests":
        body["parallelizable"] = False
    return body


plan = {
    "configurations": [
        {
            "id": "A1B2C3D4-E5F6-4789-A111-000000000001",
            "name": "Light",
            "options": {
                "environmentVariableEntries": [{"key": "APPEARANCE", "value": "light"}],
                "userInterfaceStyle": "Light",
            },
        },
        {
            "id": "A1B2C3D4-E5F6-4789-A111-000000000002",
            "name": "Dark",
            "options": {
                "environmentVariableEntries": [{"key": "APPEARANCE", "value": "dark"}],
                "userInterfaceStyle": "Dark",
            },
        },
    ],
    "defaultOptions": {
        "targetForVariableExpansion": {
            "containerPath": "container:KhmerSwift.xcodeproj",
            "identifier": ids["KhmerSwift"],
            "name": "KhmerSwift",
        }
    },
    "testTargets": [target(name) for name in names if name != "KhmerSwift"],
    "version": 1,
}
path = root / "KhmerSwift.xctestplan"
path.write_text(json.dumps(plan, indent=2) + "\n")
print(f"wrote {path.name}")
