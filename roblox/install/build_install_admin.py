"""Builds install/install_admin.lua from the admin sources.

  src/server/AdminServer.server.lua   -> ServerScriptService.AdminServer
  src/client/AdminClient.client.lua   -> StarterPlayerScripts.AdminClient
  src/server/StableAdminHook.lua      -> appended to (or refreshed in) MountServer
The template also patches CombatServer with the ServerStorage.SpawnDummy hook.
Edit the sources and rerun this rather than editing install_admin.lua.
"""
from pathlib import Path

root = Path(__file__).resolve().parent.parent
t = (root / "install" / "install_admin_template.lua").read_text(encoding="utf-8")
parts = {
    "__STABLE_HOOK__": root / "src" / "server" / "StableAdminHook.lua",
    "__ADMIN_SERVER__": root / "src" / "server" / "AdminServer.server.lua",
    "__ADMIN_CLIENT__": root / "src" / "client" / "AdminClient.client.lua",
}
for key, path in parts.items():
    src = path.read_text(encoding="utf-8")
    if "]==========]" in src:
        raise SystemExit(f"{path.name} contains the long-string terminator")
    t = t.replace(key, src)
(root / "install" / "install_admin.lua").write_text(t, encoding="utf-8", newline="\n")
print(f"built install_admin.lua ({len(t)} chars)")
