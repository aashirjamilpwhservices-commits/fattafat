/// The admin panel's address. It is chosen by the owner and passed at build
/// time with the `ADMIN_PATH` value in env.json (from the GitHub variable of
/// the same name). Without it the panel stays at /admin. The real value is
/// never written in the code, docs or tests.
library;

const _fromBuild = String.fromEnvironment('ADMIN_PATH');

/// The first part of every admin address, such as `/admin`.
final String adminRoot = () {
  final p = _fromBuild.trim().replaceAll(RegExp(r'^/+|/+$'), '');
  return '/${RegExp(r'^[A-Za-z0-9._~-]+(/[A-Za-z0-9._~-]+)*$').hasMatch(p) ? p : 'admin'}';
}();

/// True when [path] is the admin panel or a page in it.
bool isAdminPath(String path) => path == adminRoot || path.startsWith('$adminRoot/');
