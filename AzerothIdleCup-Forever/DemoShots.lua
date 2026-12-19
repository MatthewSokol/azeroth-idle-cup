-- Dev only, never packaged (a #@do-not-package@ block in the .toc; release.ps1 and tools/check-zip.js keep it out
-- of the zip): lets /aic demo shots hide the DEMO marker for screenshots. Players always see the marker.
local _, ns = ...
ns.DemoShotsAllowed = true
