# Privacy and integrity

No account, server, ads, AI integration or telemetry. Data stays in the local iOS app container; exports are explicit user actions and may contain sensitive diet, measurement and spending data. Weekly context excludes optional private fields by default, with a preview/selection before sharing. No device identifiers, tokens or private values in application logs.

Treat JSON/photo/backup content as untrusted. The domain import layer applies version/type/ID/reference/date/unit/numeric limits before a staged atomic commit. Never execute imported recipe text, scripts or external URLs. Unknown optional extensions are handled as documented warnings; unsupported critical versions reject. Never silently reset on corrupt persistence or restore failure.

No signing credentials, provisioning profiles or certificates belong in Git. GitHub workflows use contents:read by default; signed builds use explicit manually triggered, trusted-branch secret inputs. Unsigned artifacts are not installable signed apps. HealthKit is capability-gated and optional, and only openMeal-created samples may be corrected/deleted. Physical testing remains a separate release gate.

Images are bounded, decoded/re-encoded locally, referenced by safe file names and stored separately from ordinary plan JSON. Photo packages need bounded entry count/size, no traversal, no symlinks, valid image signatures and complete manifest references before replacement. Backup confirmation is destructive to the current aggregate and must offer backup first. Replace restore preserves the old data until validation and durable save succeed.

Ledger and import receipts protect retries. Corrections append reversible accounting events rather than hiding data. Downstream changes block unsafe reversals. Unknown/incompatible quantities must not be guessed. No fabrication of nutrition or unknown purchase/expiry dates is allowed.
