#!/usr/bin/env bash
#
# Runs Logix IDE in development mode (live reload).
#
#   scripts/run.sh [options]
#
#     (no options)                   Run against the releases the dev remote config names
#     --engine-repo-dir <folder>     Build <folder> (cargo build) and set LOGIX_DEV_ENGINE_BINARY
#     --core-repo-dir <folder>       Run <folder>/scripts/build-dev.sh and set LOGIX_ENGINE_DEV_CORE_FOLDER
#     --core-folder <folder>         Set LOGIX_ENGINE_DEV_CORE_FOLDER to an unpacked logix-core folder
#     --catalog-repo-dir <folder>    Set LOGIX_ENGINE_DEV_CATALOG_FOLDER to a logix-catalog clone
#     --examples-local               Set LOGIX_IDE_DEV_EXAMPLES_FOLDER to this repo's examples/
#     --all-local                    Use sibling ../logix-engine, ../logix-core and ../logix-catalog
#                                    clones (unless given by their own flags) plus --examples-local
#     --print-env                    Prepare and print the resolved LOGIX_* overrides, then exit
#     -h, --help                     Show this help
#
# On macOS it runs without LANG, LC_ALL and LC_CTYPE, as an app started from
# Finder does (see the end of the script).
#
# --engine-repo-dir builds the engine in that local logix-engine clone
# (cargo build, debug) and runs Logix IDE with it, through LOGIX_DEV_ENGINE_BINARY.
# Its packages go to ~/.logix/ide/dev/engine-data, apart from the released engine's.
# Restart the script after changing the engine.

set -e

usage() {
  cat <<'EOF'
scripts/run.sh [options]

  (no options)                   Run against the releases the dev remote config names
  --engine-repo-dir <folder>     Build <folder> (cargo build) and set LOGIX_DEV_ENGINE_BINARY
  --core-repo-dir <folder>       Run <folder>/scripts/build-dev.sh and set LOGIX_ENGINE_DEV_CORE_FOLDER
  --core-folder <folder>         Set LOGIX_ENGINE_DEV_CORE_FOLDER to an unpacked logix-core folder
  --catalog-repo-dir <folder>    Set LOGIX_ENGINE_DEV_CATALOG_FOLDER to a logix-catalog clone
  --examples-local               Set LOGIX_IDE_DEV_EXAMPLES_FOLDER to this repo's examples/
  --all-local                    Use sibling ../logix-engine, ../logix-core and ../logix-catalog
                                 clones (unless given by their own flags) plus --examples-local
  --print-env                    Prepare and print the resolved LOGIX_* overrides, then exit
  -h, --help                     Show this help
EOF
}

for dir in /opt/homebrew/bin "$HOME/.cargo/bin" /opt/homebrew/opt/rustup/bin; do
  if [ -d "$dir" ]; then
    case ":$PATH:" in
      *":$dir:"*) ;;
      *) PATH="$dir:$PATH" ;;
    esac
  fi
done
export PATH

caller_pwd="$(pwd)"
repo_root="$(cd "$(dirname "$0")/.." && pwd)"

resolve_user_path() {
  case "$1" in
    /*) printf '%s\n' "$1" ;;
    *) printf '%s/%s\n' "$caller_pwd" "$1" ;;
  esac
}

engine_repo_dir=""
core_repo_dir=""
core_folder=""
catalog_repo_dir=""
examples_local=0
all_local=0
print_env=0

while [ $# -gt 0 ]; do
  case "$1" in
    --engine-repo-dir)
      [ $# -ge 2 ] && [ -n "$2" ] || { echo "--engine-repo-dir needs a folder" >&2; exit 2; }
      engine_repo_dir="$(resolve_user_path "$2")"
      shift 2
      ;;
    --core-repo-dir)
      [ $# -ge 2 ] && [ -n "$2" ] || { echo "--core-repo-dir needs a folder" >&2; exit 2; }
      core_repo_dir="$(resolve_user_path "$2")"
      shift 2
      ;;
    --core-folder)
      [ $# -ge 2 ] && [ -n "$2" ] || { echo "--core-folder needs a folder" >&2; exit 2; }
      core_folder="$(resolve_user_path "$2")"
      shift 2
      ;;
    --catalog-repo-dir)
      [ $# -ge 2 ] && [ -n "$2" ] || { echo "--catalog-repo-dir needs a folder" >&2; exit 2; }
      catalog_repo_dir="$(resolve_user_path "$2")"
      shift 2
      ;;
    --examples-local)
      examples_local=1
      shift
      ;;
    --all-local)
      all_local=1
      shift
      ;;
    --print-env)
      print_env=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1 (try $0 --help)" >&2
      exit 2
      ;;
  esac
done

if [ -n "$core_repo_dir" ] && [ -n "$core_folder" ]; then
  echo "Use either --core-repo-dir or --core-folder, not both." >&2
  exit 2
fi

if [ "$all_local" -eq 1 ]; then
  if [ -z "$engine_repo_dir" ]; then
    engine_repo_dir="$repo_root/../logix-engine"
  fi
  if [ -z "$core_repo_dir" ] && [ -z "$core_folder" ]; then
    core_repo_dir="$repo_root/../logix-core"
  fi
  if [ -z "$catalog_repo_dir" ]; then
    catalog_repo_dir="$repo_root/../logix-catalog"
  fi
  examples_local=1
fi

# Run from the repo root, wherever the script is called from.
cd "$repo_root"

if [ "$print_env" -eq 0 ]; then
  set -x
fi

if [ -n "$engine_repo_dir" ]; then
  [ -f "$engine_repo_dir/Cargo.toml" ] || { echo "Not a logix-engine clone: $engine_repo_dir" >&2; exit 2; }
  (cd "$engine_repo_dir" && cargo build >&2)
  export LOGIX_DEV_ENGINE_BINARY="$(cd "$engine_repo_dir" && pwd)/target/debug/logix-engine"
fi

if [ -n "$core_repo_dir" ]; then
  build_dev="$core_repo_dir/scripts/build-dev.sh"
  [ -x "$build_dev" ] || { echo "Not a logix-core clone with an executable $build_dev" >&2; exit 2; }
  core_out="$("$build_dev")"
  [ -n "$core_out" ] && [ -f "$core_out/logix-core.json" ] || {
    echo "build-dev.sh did not output an unpacked logix-core folder with logix-core.json: $core_out" >&2
    exit 2
  }
  export LOGIX_ENGINE_DEV_CORE_FOLDER="$(cd "$core_out" && pwd)"
fi

if [ -n "$core_folder" ]; then
  [ -f "$core_folder/logix-core.json" ] || {
    echo "Not an unpacked logix-core folder (missing logix-core.json): $core_folder" >&2
    exit 2
  }
  export LOGIX_ENGINE_DEV_CORE_FOLDER="$(cd "$core_folder" && pwd)"
fi

if [ -n "$catalog_repo_dir" ]; then
  [ -d "$catalog_repo_dir/boards" ] && [ -d "$catalog_repo_dir/fpgas" ] || {
    echo "Not a logix-catalog clone (missing boards/ or fpgas/): $catalog_repo_dir" >&2
    exit 2
  }
  export LOGIX_ENGINE_DEV_CATALOG_FOLDER="$(cd "$catalog_repo_dir" && pwd)"
fi

if [ "$examples_local" -eq 1 ]; then
  [ -d "$repo_root/examples" ] || { echo "Missing examples folder: $repo_root/examples" >&2; exit 2; }
  export LOGIX_IDE_DEV_EXAMPLES_FOLDER="$repo_root/examples"
fi

if [ "$print_env" -eq 1 ]; then
  env | awk '/^LOGIX_/' | LC_ALL=C sort
  exit 0
fi

# (Re)install the JS packages if they're missing (e.g. after ./clean.sh) or
# changed since the last install (e.g. a pull that added a package).
if [ ! -d node_modules ] || [ package-lock.json -nt node_modules/.package-lock.json ]; then
  npm install
fi

# On macOS, run it as an app started from Finder runs, which has no
# LANG, LC_ALL or LC_CTYPE (a terminal sets them): what every user gets.
# A bug that showed only without them (copying "│" pasted as "‚îÇ") never
# showed in development (the user's request, 2026-11-17). Linux desktops
# do set LANG for apps, so it stays there.
if [ "$(uname)" = Darwin ]; then
  unset LANG LC_ALL LC_CTYPE
fi

npm run tauri dev
