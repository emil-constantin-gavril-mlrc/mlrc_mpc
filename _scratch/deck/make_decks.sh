#!/usr/bin/env bash
# Builds both decks and both speech scripts.
#   NODE_PATH=<dir>/node_modules APPLY=<pptx skill>/scripts/apply_theme.js bash make_decks.sh
#   compact (main):  MPC_SS_vs_IO_presentation.pptx           + MPC_presentation_speech.md
#   detailed backup: MPC_SS_vs_IO_presentation_detailed.pptx  + MPC_presentation_speech_detailed.md
set -e
cd "$(dirname "$0")"
ROOT="$(cd ../.. && pwd)"
start=$(grep -n "^// =* SLIDES" build_deck.js | cut -d: -f1)
end=$(grep -n "^// -* write + post-process" build_deck.js | cut -d: -f1)
{
  echo 'const SPEECH_FILE = "./speech_compact.js";'
  head -n $((start - 1)) build_deck.js
  cat compact_slides.js
  tail -n +"$end" build_deck.js
} > build_compact.gen.js
SPEECH=full node build_deck.js "$ROOT/MPC_SS_vs_IO_presentation_detailed.pptx" "$APPLY"
node build_compact.gen.js "$ROOT/MPC_SS_vs_IO_presentation.pptx" "$APPLY"
node export_speech.js compact
node export_speech.js full
