// Host/no-device test for the hnp vs hap package-info path.
// Prefer: flutter test test/package_info_test.dart
// Fallback (no Flutter SDK): dart run test/package_info_host_test.dart
import 'dart:convert';
import 'dart:io';

import '../lib/hdc/package_info.dart';

void main() async {
  var failed = 0;

  void check(bool ok, String name) {
    if (ok) {
      print("PASS $name");
    } else {
      failed += 1;
      print("FAIL $name");
    }
  }

  check(packageManifestFileName("bash.hnp") == hnpPackageManifest,
      "hnp uses hnp.json");
  check(packageManifestFileName(r"C:\tmp\bash.HNP") == hnpPackageManifest,
      "hnp extension is case-insensitive");
  check(packageManifestFileName("entry.hap") == hapModuleManifest,
      "hap uses module.json");
  check(packageManifestFileName("shared.hsp") == hapModuleManifest,
      "hsp uses module.json");
  check(isNativeHnpPackage(["/tmp/bash.hnp"]), "pathList detects hnp");
  check(!isNativeHnpPackage(["entry.hap"]), "hap is not native hnp");

  final hnp = parsePackageManifest(
    filePath: "bash.hnp",
    json: {
      "type": "hnp-config",
      "name": "bash",
      "version": "5.2.2",
    },
  );
  check(hnp.isNativeHnp && hnp.packageName == "bash" && hnp.version == "5.2.2",
      "parse hnp.json");

  final hap = parsePackageManifest(
    filePath: "entry.hap",
    json: {
      "app": {"bundleName": "com.example.app", "versionName": "1.0.1"},
      "module": {
        "deviceTypes": ["phone"],
      },
    },
  );
  check(
      !hap.isNativeHnp &&
          hap.packageName == "com.example.app" &&
          hap.version == "1.0.1",
      "parse module.json");

  final hnpDir = await Directory.systemTemp.createTemp("hnp_pkg_");
  try {
    await File("${hnpDir.path}/hnp.json").writeAsString(jsonEncode({
      "type": "hnp-config",
      "name": "bash",
      "version": "5.2.2",
    }));
    check(!File("${hnpDir.path}/module.json").existsSync(),
        "hnp fixture has no module.json");
    final loaded = await readPackageManifestFromDir(
      hnpDir.path,
      ["${hnpDir.path}/bash.hnp"],
    );
    check(loaded.packageName == "bash" && loaded.isNativeHnp,
        "read hnp dir without module.json");
  } finally {
    await hnpDir.delete(recursive: true);
  }

  final hapDir = await Directory.systemTemp.createTemp("hap_pkg_");
  try {
    await File("${hapDir.path}/hnp.json").writeAsString(jsonEncode({
      "name": "should-not-be-used",
    }));
    var threw = false;
    try {
      await readPackageManifestFromDir(hapDir.path, ["${hapDir.path}/entry.hap"]);
    } on FormatException catch (e) {
      threw = e.message.contains("module.json");
    }
    check(threw, "hap dir still requires module.json");
  } finally {
    await hapDir.delete(recursive: true);
  }

  if (failed > 0) {
    stderr.writeln("$failed host test(s) failed");
    exit(1);
  }
  print("All host package-info tests passed");
}
