"""Sert un dossier sur 127.0.0.1:8765, sans recherche de nom (macOS y verrait une recherche d'appareils)."""
import functools
import http.server
import socketserver
import sys

handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=sys.argv[1])
socketserver.ThreadingTCPServer.allow_reuse_address = True
socketserver.ThreadingTCPServer(("127.0.0.1", 8765), handler).serve_forever()
