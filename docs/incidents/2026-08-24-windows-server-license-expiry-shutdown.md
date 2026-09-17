# 2026-08-24 - Windows Server license expiry caused planned host shutdowns

## Status

Resolved. The host was moved to an organization-authorized licensing path, related security cleanup was completed, and a 48-hour post-remediation monitoring window showed no repeat licensing shutdown or unexpected restart event.

## Scope and impact

A Windows Server Hyper-V host shut down during normal operation. Monitoring reported host unavailability and guest VM restarts while the host recovered.

## Confirmed evidence

Windows System Event ID 1074 identified `wlms.exe` as the process that initiated planned shutdowns. The event message stated that the Windows license period had expired.

This distinguishes those shutdowns from a crash or power loss: the shutdown was initiated by Windows licensing enforcement.

## Root cause

The confirmed shutdowns occurred because the Windows Server installation reached license expiry.

## Earlier restart evidence

Earlier Kernel-Power and unexpected-shutdown events were observed before the first confirmed license-enforcement event. They cannot be attributed to licensing from the evidence reviewed. They did not recur during the 48-hour post-remediation monitoring window; investigate them separately if they return.

## Response

1. Restored host and guest availability.
2. Preserved System event evidence before changing licensing state.
3. Verified the operating-system edition and activation state.
4. Moved the host to an authorized Retail, MAK, or organization KMS licensing path.
5. Completed credential rotation and review/removal of unapproved activation tooling.

## Verification

`slmgr.vbs /dlv` confirmed `Licensed` through the approved licensing channel, and `slmgr.vbs /xpr` was consistent with that channel. No new Windows Event IDs 41, 6008, 1074, 1001, or actionable WHEA events were observed during the completed 48-hour monitoring window; monitoring also showed the host and affected guests available without repeat restart or agent-unavailable alerts.

## Lessons learned

- Windows licensing is an availability dependency for server workloads.
- Event ID 1074 provides decisive evidence for planned shutdowns and should be captured before remediation.
- Guest agent alerts describe the blast radius; they are not necessarily the root cause.
- Separate confirmed causes from concurrent, unresolved infrastructure signals.
- Public incident documentation must omit host identifiers, product keys, credentials, and activation endpoints.
