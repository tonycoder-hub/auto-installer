import 'dart:convert';
import 'dart:io';

/// HAP/HSP use module.json; standalone native packages use hnp.json.
const String hapModuleManifest = "module.json";
const String hnpPackageManifest = "hnp.json";

class PackageManifest {
  final String fileName;
  final bool isNativeHnp;
  final String packageName;
  final String? version;
  final List<String> deviceTypes;

  const PackageManifest({
    required this.fileName,
    required this.isNativeHnp,
    required this.packageName,
    this.version,
    this.deviceTypes = const [],
  });
}

String fileExtensionLower(String filePath) {
  final name = filePath.replaceAll("\\", "/").split("/").last;
  final dot = name.lastIndexOf(".");
  if (dot < 0) return "";
  return name.substring(dot).toLowerCase();
}

String fileStem(String filePath) {
  final name = filePath.replaceAll("\\", "/").split("/").last;
  final dot = name.lastIndexOf(".");
  if (dot <= 0) return name;
  return name.substring(0, dot);
}

bool isNativeHnpPath(String filePath) {
  return fileExtensionLower(filePath) == ".hnp";
}

bool isNativeHnpPackage(Iterable<String> pathList) {
  return pathList.any(isNativeHnpPath);
}

/// Manifest to extract from a package archive. .hnp never requires module.json.
String packageManifestFileName(String filePath) {
  return isNativeHnpPath(filePath) ? hnpPackageManifest : hapModuleManifest;
}

String _joinPath(String dir, String name) {
  if (dir.endsWith("/") || dir.endsWith("\\")) {
    return "$dir$name";
  }
  return "$dir${Platform.pathSeparator}$name";
}

PackageManifest parsePackageManifest({
  required String filePath,
  required Map<String, dynamic> json,
}) {
  if (isNativeHnpPath(filePath)) {
    final name = (json["name"] ?? json["pkgname"] ?? "").toString().trim();
    return PackageManifest(
      fileName: hnpPackageManifest,
      isNativeHnp: true,
      packageName: name.isEmpty ? fileStem(filePath) : name,
      version: json["version"]?.toString(),
      deviceTypes: const [],
    );
  }

  final app = json["app"];
  final module = json["module"];
  final appMap = app is Map<String, dynamic> ? app : null;
  final moduleMap = module is Map<String, dynamic> ? module : null;
  final bundleName = (appMap?["bundleName"] ?? "").toString().trim();
  final deviceTypes = <String>[];
  final rawTypes = moduleMap?["deviceTypes"];
  if (rawTypes is List) {
    for (final item in rawTypes) {
      deviceTypes.add(item.toString());
    }
  }
  return PackageManifest(
    fileName: hapModuleManifest,
    isNativeHnp: false,
    packageName: bundleName.isEmpty ? "未知" : bundleName,
    version: appMap?["versionName"]?.toString(),
    deviceTypes: deviceTypes,
  );
}

/// Read the already-extracted package manifest. HNP dirs only need hnp.json.
Future<PackageManifest> readPackageManifestFromDir(
  String debugDir,
  List<String> pathList,
) async {
  final first = pathList.isEmpty ? "" : pathList.first;
  final fileName = packageManifestFileName(first);
  final manifestFile = File(_joinPath(debugDir, fileName));
  if (!await manifestFile.exists()) {
    throw FormatException("文件不存在: $fileName");
  }
  try {
    final dict = jsonDecode(await manifestFile.readAsString());
    if (dict is! Map<String, dynamic>) {
      throw FormatException("无效的$fileName");
    }
    return parsePackageManifest(filePath: first, json: dict);
  } catch (e) {
    if (e is FormatException) rethrow;
    throw FormatException("加载$fileName失败: $e");
  }
}
