import 'dart:io';

void main() async {
  const port = 8080;
  final webDir = Directory('build/web');
  if (!webDir.existsSync()) {
    stderr.writeln('Error: build/web does not exist');
    exit(1);
  }

  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  print('ResaleHub production web server running on http://localhost:$port');

  final mimeTypes = <String, String>{
    '.html': 'text/html; charset=utf-8',
    '.js': 'application/javascript; charset=utf-8',
    '.mjs': 'application/javascript; charset=utf-8',
    '.json': 'application/json',
    '.css': 'text/css; charset=utf-8',
    '.png': 'image/png',
    '.jpg': 'image/jpeg',
    '.jpeg': 'image/jpeg',
    '.svg': 'image/svg+xml',
    '.ico': 'image/x-icon',
    '.wasm': 'application/wasm',
    '.ttf': 'font/ttf',
    '.otf': 'font/otf',
    '.woff': 'font/woff',
    '.woff2': 'font/woff2',
    '.map': 'application/json',
  };

  await for (final HttpRequest req in server) {
    try {
      var reqPath = req.uri.path;
      if (reqPath == '/' || reqPath.isEmpty) {
        reqPath = '/index.html';
      }

      // Sanitize path
      final decodedPath = Uri.decodeComponent(reqPath).replaceAll('\\', '/');
      var filePath = '${webDir.path}$decodedPath';
      var targetFile = File(filePath);

      if (!targetFile.existsSync() && Directory(filePath).existsSync()) {
        targetFile = File('$filePath/index.html');
      }

      // If file doesn't exist and does not have an extension, fallback to index.html (SPA)
      if (!targetFile.existsSync()) {
        final hasExt = decodedPath.split('/').last.contains('.');
        if (!hasExt) {
          targetFile = File('${webDir.path}/index.html');
        }
      }

      if (!targetFile.existsSync()) {
        req.response.statusCode = HttpStatus.notFound;
        req.response.write('404 Not Found');
        await req.response.close();
        continue;
      }

      final extIndex = targetFile.path.lastIndexOf('.');
      final ext = extIndex != -1 ? targetFile.path.substring(extIndex).toLowerCase() : '';
      final contentType = mimeTypes[ext] ?? 'application/octet-stream';

      req.response.headers.set('Content-Type', contentType);
      // Disable caching for development so user always sees latest changes
      req.response.headers.set('Cache-Control', 'no-store, no-cache, must-revalidate, max-age=0');
      req.response.headers.set('Pragma', 'no-cache');
      req.response.headers.set('Access-Control-Allow-Origin', '*');

      await targetFile.openRead().pipe(req.response);
    } catch (e) {
      try {
        req.response.statusCode = HttpStatus.internalServerError;
        req.response.write('500 Internal Server Error: $e');
        await req.response.close();
      } catch (_) {}
    }
  }
}
