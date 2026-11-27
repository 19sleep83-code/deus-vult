#!/bin/bash
# Run the Godot binary headless-with-display (Xvfb + software Vulkan) for checks and screenshots.
G=${GODOT:-/tmp/claude-0/-home-user-Jobcenter/cd911fa3-025a-5428-8d9f-306e2c4eaa1e/scratchpad/godot/godot}
cd "$(dirname "$0")/.."
VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" "$G" --path . --audio-driver Dummy "$@" 2>&1 | grep -v "ALSA\|^\s*at: \|^$\|audio driver"
