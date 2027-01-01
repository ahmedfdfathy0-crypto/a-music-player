# Security & Privacy

## Scope
This document describes repository-level security/privacy rules for A Music. It complements existing master-plan security policy docs.

## 1. Permission Boundaries

A Music uses Android permissions required for its features (media/library access, playback service/notifications, network for online/update features where applicable, etc.). Principles:
- Request only permissions needed for a user-facing feature.
- Document why a permission is needed.
- Handle denial gracefully.
- Do not add microphone/camera/raw-audio capture permissions for NEXUS.

Planned NEXUS additions (if ever authorized):
- Overlay permission only for explicit floating-companion mode.
- No microphone permission by default; voice features require explicit separate design/consent.

## 2. Local Data Handling

- Playback/library state and settings are stored locally.
- Diagnostics are local-only, bounded, and sanitized.
- Diagnostic reports are exported/shared only by explicit user action.
- No automatic telemetry/diagnostic upload is implemented by this documentation standard.

## 3. Diagnostics Privacy (SENTINEL)

Diagnostics must not include:
- API keys/tokens/credentials
- raw file paths/URIs/media content
- personal data not required for debugging
- raw audio/microphone data

Reports must clearly mark unknown/incomplete collection and unknown audible output.

## 4. Secrets and Signing

Never commit:
- keystore files
- signing passwords
- GitHub secrets/tokens
- service credentials

Release signing uses configured CI secrets/local secure configuration per project policy.

References:
- [../PROJECT_MASTER_PLAN/SECURITY_SIGNING_POLICY.md](../PROJECT_MASTER_PLAN/SECURITY_SIGNING_POLICY.md)
- [../PROJECT_MASTER_PLAN/GITHUB_WORKFLOW_POLICY.md](../PROJECT_MASTER_PLAN/GITHUB_WORKFLOW_POLICY.md)

## 5. External Providers / Network

- Network features (updates/online sources/lyrics/provider integrations where present) must be explicit and bounded.
- Planned NEXUS external AI providers are optional and user-configured; local/offline core capabilities remain the default target.
- No silent data exfiltration.

## 6. User Consent and Control

User-facing controls should exist for:
- permissions
- optional network/provider features
- diagnostic export/clear
- planned NEXUS memory/character/voice/floating features (future)

## 7. Data Deletion / Export

- Diagnostics: user can clear local session diagnostics and copy/export report manually.
- Planned NEXUS memory: must support user-visible controls for deletion/export (design requirement).
- App data follows Android app-storage/system uninstall behavior.

## 8. Vulnerability / Change Discipline

- Security-sensitive changes require review and minimal scope.
- Do not weaken sanitization for convenience.
- Do not log secrets.
- Preserve permission least-privilege.
