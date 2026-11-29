"""
ResaleHub Flutter Web Server
-----------------------------
Properly serves build/web including subdirectories (canvaskit, assets, icons, etc.)
with correct MIME types for .wasm, .js, .html, fonts, and SPA routing fallback.
"""
import http.server
import socketserver
import os
import sys
import urllib.parse

PORT = 8080
DIRECTORY = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'build', 'web')

if not os.path.exists(DIRECTORY):
    print(f"Error: '{DIRECTORY}' does not exist.", file=sys.stderr)
    print("Run 'flutter build web --release' first.", file=sys.stderr)
    sys.exit(1)

MIME_TYPES = {
    '.html': 'text/html; charset=utf-8',
    '.js':   'application/javascript; charset=utf-8',
    '.mjs':  'application/javascript; charset=utf-8',
    '.json': 'application/json',
    '.css':  'text/css; charset=utf-8',
    '.wasm': 'application/wasm',
    '.png':  'image/png',
    '.jpg':  'image/jpeg',
    '.jpeg': 'image/jpeg',
    '.gif':  'image/gif',
    '.svg':  'image/svg+xml',
    '.ico':  'image/x-icon',
    '.webp': 'image/webp',
    '.ttf':  'font/ttf',
    '.otf':  'font/otf',
    '.woff': 'font/woff',
    '.woff2':'font/woff2',
    '.map':  'application/json',
    '.bin':  'application/octet-stream',
    '.txt':  'text/plain; charset=utf-8',
    '.xml':  'application/xml',
}


class FlutterWebHandler(http.server.BaseHTTPRequestHandler):

    def log_message(self, fmt, *args):
        # Cleaner log: skip noisy 200s for static assets, show errors
        status = args[1] if len(args) > 1 else '???'
        if status not in ('200', '304'):
            print(f"[{status}] {args[0]}")

    def do_HEAD(self):
        self._handle_request(send_body=False)

    def do_GET(self):
        self._handle_request(send_body=True)

    def _handle_request(self, send_body=True):
        # Decode URL and strip query string / fragment
        raw_path = urllib.parse.unquote(self.path.split('?')[0].split('#')[0])

        # Prevent path traversal
        safe_path = os.path.normpath(raw_path).lstrip(os.sep).lstrip('/')
        full_path = os.path.join(DIRECTORY, safe_path)

        # If it's a directory, try index.html inside it
        if os.path.isdir(full_path):
            full_path = os.path.join(full_path, 'index.html')

        # If file doesn't exist and has no extension → SPA fallback to index.html
        if not os.path.isfile(full_path):
            basename = os.path.basename(safe_path)
            if '.' not in basename:
                full_path = os.path.join(DIRECTORY, 'index.html')

        if not os.path.isfile(full_path):
            self.send_error(404, f"File not found: {raw_path}")
            return

        # Determine MIME type
        _, ext = os.path.splitext(full_path)
        content_type = MIME_TYPES.get(ext.lower(), 'application/octet-stream')

        try:
            with open(full_path, 'rb') as f:
                data = f.read()

            self.send_response(200)
            self.send_header('Content-Type', content_type)
            self.send_header('Content-Length', str(len(data)))
            self.send_header('Cache-Control', 'no-store, no-cache, must-revalidate, max-age=0')
            self.send_header('Pragma', 'no-cache')
            self.send_header('Access-Control-Allow-Origin', '*')
            # Required for SharedArrayBuffer / WASM multithreading
            self.send_header('Cross-Origin-Opener-Policy', 'same-origin')
            self.send_header('Cross-Origin-Embedder-Policy', 'require-corp')
            self.end_headers()
            if send_body:
                self.wfile.write(data)
        except OSError as e:
            self.send_error(500, f"Internal error: {e}")


if __name__ == '__main__':
    socketserver.TCPServer.allow_reuse_address = True
    with socketserver.TCPServer(('', PORT), FlutterWebHandler) as httpd:
        print(f"✅  ResaleHub Web Server → http://localhost:{PORT}")
        print(f"    Serving: {DIRECTORY}")
        print("    Press Ctrl+C to stop.\n")
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            print("\nServer stopped.")
