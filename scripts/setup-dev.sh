#!/usr/bin/env bash
# Set up the local clone of draw-things-community required by Package.swift.
#
# Usage: ./scripts/setup-dev.sh
#
# This clones drawthingsai/draw-things-community at the pinned SHA into an
# in-tree, gitignored directory (.sdk-src/draw-things-community), and applies
# the patch in scripts/dtc-products.patch which:
#   1. exposes `ModelZoo` as a library product (so we can consume the typed
#      asset catalogs from our server);
#   2. adds a public `MediaGenerationPipeline.Result.encodedData(type:)`
#      method so we don't have to roundtrip through a temp file to encode;
#   3. adds the `_MediaGenerationKit.BaseModelImporter` facade — a curated
#      wrapper over `ModelOp.ModelImporter` used to import local base-model
#      checkpoints (mirrors the existing LoRAImporter facade);
#   4. exposes `Downloader` as a library product (community-catalog fetch +
#      file-size metadata) and makes the four `communityOnDisk` catalog
#      arrays public so the server can label community-origin assets;
#   5. turns the forced lookups of the CoreML tiny-decoder archives
#      (`*_tae.zip`, bundled only by the Draw Things app) into a `nil`
#      return, so live previews fall back to the latent-to-RGB path instead
#      of crashing a headless binary;
#   6. adds `MediaGenerationPipeline.Preview.image(at:)`, a non-trapping twin
#      of the `Preview` subscript: LTX-2 / LTX-2.3 have no latent-to-RGB
#      path, so without the archives of (5) the subscript aborts the process;
#   7. splits the Ideogram 4 model-input expression, which Xcode 26.3 (CI)
#      gives up type-checking;
#   8. drops the `#filePath` resource fallback when DHT_DISTRIBUTION is
#      defined (scripts/notarize.sh), so no build path is compiled in.
#
# The patch no longer touches the engine's s4nnc / ccv pins: DHT follows the
# revisions the engine itself resolves.
#
# The patch lives only in the local clone — it is never pushed upstream.
# When the pinned SHA is bumped, re-run this script; if Package.swift has
# changed upstream, the patch may need to be regenerated.

set -euo pipefail

PINNED_SHA="91469a894539da050a24529a6335a49cc5736d82"
REPO_URL="https://github.com/drawthingsai/draw-things-community.git"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DHT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CLONE_DIR="$DHT_ROOT/.sdk-src/draw-things-community"
PATCH_FILE="$SCRIPT_DIR/dtc-products.patch"

if [ ! -d "$CLONE_DIR" ]; then
  echo "Cloning draw-things-community into $CLONE_DIR ..."
  mkdir -p "$(dirname "$CLONE_DIR")"
  git clone "$REPO_URL" "$CLONE_DIR"
fi

cd "$CLONE_DIR"

CURRENT_SHA="$(git rev-parse HEAD)"
if [ "$CURRENT_SHA" != "$PINNED_SHA" ]; then
  echo "Checking out pinned SHA $PINNED_SHA (was $CURRENT_SHA) ..."
  git fetch origin "$PINNED_SHA"
  git checkout "$PINNED_SHA"
fi

# Idempotent patch application:
#   - already applied         → reverse-check succeeds, skip;
#   - applies cleanly          → apply;
#   - neither (upstream drift) → fail loud with a pointer, never half-apply.
if git apply --reverse --check "$PATCH_FILE" 2>/dev/null; then
  echo "Patch already applied, skipping."
elif git apply --check "$PATCH_FILE" 2>/dev/null; then
  echo "Applying $PATCH_FILE ..."
  git apply "$PATCH_FILE"
else
  echo "ERROR: $PATCH_FILE does not apply cleanly to $PINNED_SHA." >&2
  echo "       The pinned SHA and the patch have drifted apart — either the" >&2
  echo "       SHA was bumped without regenerating the patch, or the clone" >&2
  echo "       is in an unexpected state. Regenerate the patch against the" >&2
  echo "       pinned SHA, then re-run this script. Nothing was modified." >&2
  exit 1
fi

echo "Done. draw-things-community ready at $CLONE_DIR @ $PINNED_SHA + dtc-products patch."
