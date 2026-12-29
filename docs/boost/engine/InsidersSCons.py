"""Launch SCons 4.11.1 with the Visual Studio 2026 Insiders toolchain.

This process alone includes prerelease installations in the discovery query
and lets SCons use the selected x64 developer prompt's matching instance.
"""
import os
import sys
from pathlib import Path

from SCons.Tool.MSCommon import vc

base_query = vc._VSWhere._vswhere_query_json_output


def include_insiders(cls, vswhere_exe, args):
    return base_query(vswhere_exe, [*args, "-prerelease"])


def select_toolchain():
    toolchain = Path(os.environ["VCINSTALLDIR"]).resolve()
    if not (toolchain / "Auxiliary" / "Build" / "vcvars64.bat").is_file():
        sys.exit("Run from the x64 Visual Studio developer prompt")
    vc._VSWhere._vswhere_query_json_output = classmethod(include_insiders)
    vc._VSWhere.reset()
    vc._reset_installed_vcs()
    instances = vc._VSWhere.vswhere_update_msvc_map(None)
    # SCons 4.11.1 only reads the release list when resolving the
    # compiler directory. Include only the active 14.5 instance.
    candidates = [
        item for is_release in (True, False)
        for item in instances.get(("14.5", is_release), [])
        if Path(item.vc_path).resolve() == toolchain
    ]
    if len(candidates) != 1:
        sys.exit("No unique Visual Studio 2026 instance matching VCINSTALLDIR")
    instances[("14.5", True)] = candidates
    if "14.5" not in vc.get_installed_vcs():
        sys.exit("Visual Studio 2026 x64 C++ tools were not found")
    print("Selected Visual Studio toolchain:", candidates[0])


if __name__ == "__main__":
    select_toolchain()
    from SCons.Script import main
    main()
