# Structure

```
app/                  Flutter app (run all Flutter/Dart commands here)
  lib/
    main_{dev,staging,production}.dart   One entry point per environment
    app.dart
    bootstrap/        Start-up order, App Check, telemetry, consent storage
    core/             Shared, feature-independent code
      config/ env.dart remote_config/   Per-env settings, secrets, Remote Config
      data/           Models, converters, typed collection refs, repositories
      ai/ credits/ sessions/ services/ state/ capability/ models/
      design/ widgets/                  Tokens, themes, shared components
      i18n/ utils/ routing/ constants.dart
    features/         One folder per feature: account, auth, credits, home, models,
                      onboarding, session, settings, system, tutor, workspace
    generated/        Generated code (do not edit)
    i18n/             Slang source JSON
  test/               core/, features/, helpers/, static/ (mirrors lib/)
  tool/               check_translations.dart, ci_prepare.sh
  assets/ android/ ios/ macos/ web/ ...
firestore.rules, firestore.indexes.json, firebase.json   Firestore config (repo root)
tests/firestore-rules/   Rules tests (Vitest + emulator)
tests/query-plan/        Query plan tests
tools/operator/          Operator CLI: credit grants, limits, anomaly checks, Remote Config
shared/                  Cross-language test vectors and schemas
docs/                    Observability, release notes
branding/                Brand assets
.kiro/specs/dwino-ai-platform/   Requirements, design, tasks
.kiro/skills/            Firebase skills
```

## Architecture
`Screens (widgets) -> Controllers/providers (Riverpod) -> Core services -> Repository interfaces -> Firestore`

- Widgets only render state. Features depend on repository interfaces; only the Firestore implementations touch the database.
- Logic that can be tested without a device (credit math, config validation, route guard) is plain Dart.
- Platform differences go behind interfaces with a fallback.
- Put feature-specific code in `features/<name>/`, shared code in `core/`. Features do not import each other's internals.
- Sessions: one small document plus immutable events whose ids derive from sequence numbers (retries cannot duplicate). One device writes at a time (90 s lease). Sessions open offline from cache.
- Start-up: check env matches entry point, init Firebase, activate App Check before any other Firebase call, then analytics/crash consent, cache, cached Remote Config, first frame, then fetch Remote Config.
