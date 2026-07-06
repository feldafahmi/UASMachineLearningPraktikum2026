# cPanel "Setup Python App" entry point (Phusion Passenger / WSGI).
# Passenger imports the `application` callable from this file.
from app import app as application
