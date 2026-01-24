import os
import shutil
import subprocess
import sys
from hatchling.builders.hooks.plugin.interface import BuildHookInterface

class CustomBuildHook(BuildHookInterface):
    def initialize(self, version, build_data):
        if self.target_name not in ["wheel", "sdist"]:
            return

        print("Building frontend assets...", file=sys.stderr)
        
        # Ensure npm is available
        if not shutil.which("npm"):
            print("Error: 'npm' is not installed or not in PATH.", file=sys.stderr)
            sys.exit(1)

        # Install dependencies
        print("Installing npm dependencies...", file=sys.stderr)
        subprocess.check_call(["npm", "install"], shell=False)

        # Build assets
        print("Compiling assets with npm...", file=sys.stderr)
        subprocess.check_call(["npm", "run", "build"], shell=False)

        # Destination path in the package
        # We want assets/dist -> sacro/static/sacro
        source_dir = os.path.join(self.root, "assets", "dist")
        dest_dir = os.path.join(self.root, "sacro", "static", "sacro")

        # Clean destination
        if os.path.exists(dest_dir):
            shutil.rmtree(dest_dir)
        
        # Copy assets
        print(f"Copying assets from {source_dir} to {dest_dir}...", file=sys.stderr)
        shutil.copytree(source_dir, dest_dir, dirs_exist_ok=True)
        
        # Add the static directory to the included files for the build
        # This is important so hatch knows to package it even if it's gitignored
        # However, we configured `include` in pyproject.toml generally, 
        # but since we are generating it dynamically, we might need to be explicit or ensure
        # force_include is set if it's outside. But since we moved it INSIDE `sacro`, 
        # and `sacro` is included, it should be fine as long as artifacts are not excluded.
        # To be safe, we can add it to build_data['force_include'] if needed, 
        # but usually modifying the file system inside the package root before build is enough 
        # provided it's not excluded by .gitignore (which it probably is).
        
        # If it is gitignored, we must force include it.
        # build_data["force_include"][dest_dir] = "sacro/static/sacro/dist" 
        # Actually hatch respects .gitignore by default.
        # So we probably should use force_include or ensure we allow it.
        # Simpler is to use force_include mapping: absolute path -> relative path in distribution
        
        # Let's try to rely on file presence first, but since we just created it and it's likely gitignored...
        # Let's look at .gitignore later. For now, let's play safe and use force_include mechanism if possible,
        # OR just rely on standard behavior if we can config it in pyproject.toml to include 'sacro/static'.
