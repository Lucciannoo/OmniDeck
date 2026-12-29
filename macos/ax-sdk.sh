#!/bin/bash
# Keep the app and standalone Swift fixtures on the same SDK feature set.
set -euo pipefail
sdk="${SDKROOT:-$(xcrun --show-sdk-path)}"
if [[ "$sdk" != /* ]]; then sdk="$(xcrun --sdk "$sdk" --show-sdk-path)"; fi
header="$sdk/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/Headers/AXUIElement.h"
if [[ -f "$header" ]] && grep -q 'kAXTrustedCheckTargetAllApplications' "$header"; then
    echo OMNIDECK_AX_TARGETS
else
    echo OMNIDECK_LEGACY_AX
fi
