import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hap_installer/hdc/package_info.dart';

void main() {
  group("hnp vs hap package-info path", () {
    test("hnp extracts hnp.json and never requires module.json", () {
      expect(packageManifestFileName("bash.hnp"), hnpPackageManifest);
      expect(packageManifestFileName(r"C:\tmp\bash.HNP"), hnpPackageManifest);
      expect(isNativeHnpPath("/data/bash.hnp"), isTrue);
      expect(isNativeHnpPackage(["/tmp/bash.hnp"]), isTrue);
    });

    test("hap and hsp still use module.json", () {
      expect(packageManifestFileName("entry.hap"), hapModuleManifest);
      expect(packageManifestFileName("shared.hsp"), hapModuleManifest);
      expect(packageManifestFileName("bundle.app"), hapModuleManifest);
      expect(isNativeHnpPackage(["entry.hap", "shared.hsp"]), isFalse);
    });

    test("parse hnp.json name/version without module.json fields", () {
      final manifest = parsePackageManifest(
        filePath: "bash.hnp",
        json: {
          "type": "hnp-config",
          "name": "bash",
          "version": "5.2.2",
          "install": {
            "links": [
              {"source": "/bin/bash", "target": "bash"},
            ],
          },
        },
      );
      expect(manifest.isNativeHnp, isTrue);
      expect(manifest.fileName, hnpPackageManifest);
      expect(manifest.packageName, "bash");
      expect(manifest.version, "5.2.2");
      expect(manifest.deviceTypes, isEmpty);
    });

    test("parse hap module.json bundleName without looking for hnp.json", () {
      final manifest = parsePackageManifest(
        filePath: "entry.hap",
        json: {
          "app": {
            "bundleName": "com.example.app",
            "versionName": "1.0.1",
          },
          "module": {
            "deviceTypes": ["phone", "tablet"],
          },
        },
      );
      expect(manifest.isNativeHnp, isFalse);
      expect(manifest.fileName, hapModuleManifest);
      expect(manifest.packageName, "com.example.app");
      expect(manifest.version, "1.0.1");
      expect(manifest.deviceTypes, ["phone", "tablet"]);
    });

    test("read extracted hnp dir succeeds when only hnp.json exists", () async {
      final dir = await Directory.systemTemp.createTemp("hnp_pkg_");
      addTearDown(() => dir.delete(recursive: true));
      await File("${dir.path}/hnp.json").writeAsString(jsonEncode({
        "type": "hnp-config",
        "name": "bash",
        "version": "5.2.2",
      }));
      expect(File("${dir.path}/module.json").existsSync(), isFalse);

      final manifest = await readPackageManifestFromDir(
        dir.path,
        ["${dir.path}/bash.hnp"],
      );
      expect(manifest.isNativeHnp, isTrue);
      expect(manifest.packageName, "bash");
      expect(manifest.version, "5.2.2");
    });

    test("read extracted hap dir still requires module.json", () async {
      final dir = await Directory.systemTemp.createTemp("hap_pkg_");
      addTearDown(() => dir.delete(recursive: true));
      await File("${dir.path}/hnp.json").writeAsString(jsonEncode({
        "type": "hnp-config",
        "name": "should-not-be-used",
      }));

      expect(
        () => readPackageManifestFromDir(dir.path, ["${dir.path}/entry.hap"]),
        throwsA(isA<FormatException>().having(
          (e) => e.message,
          "message",
          contains("module.json"),
        )),
      );
    });
  });
}
