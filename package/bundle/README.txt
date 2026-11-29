The Frozen North - turn-key server
==================================

Requirements: Docker (Docker Desktop on Windows/macOS) and an internet connection
for the first start (the server image downloads the NWN game files).

Start:   Linux/macOS: ./start.sh        Windows: double-click start.bat
Stop:    Linux/macOS: ./stop.sh         Windows: stop.bat

The first start asks for your server name, passwords, admin name and CD key, and
DM CD keys, then writes only the env files (.env, config/server.env, override/env.2da,
override/env_dm.2da)
for you. To change answers later: start with --reconfigure (start.bat --reconfigure).

Players connect with Direct Connect to <your IP>:<port> (UDP, default 5134). If
friends are outside your network, forward that UDP port on your router.

Updating: unzip a newer bundle over this folder, but keep database/ and the
servervault. Do not copy over .env, config/server.env or override/env*.2da.
The databases in database/ ship prebuilt; a newer bundle will overwrite them unless you skip that folder.

Source code (AGPL): see SOURCE.txt.
