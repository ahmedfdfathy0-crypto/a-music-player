# Sentinel Final Test Evidence

## V4 Verification (GitHub Actions)

| Run ID | Commit | Branch | Analyzer | Guards | Flutter tests | Conclusion |
|---:|---|---|---|---|---:|---|
| 53015215909 | bbd8b6a31fbf2dec79093fa8ec2c8220bb30651a | v4-development | PASS | PASS | 114 passed, 0 failed, 0 skipped | success |
| 53020295565 | c543ed6afb2a0878cec9a9d134d294405e878783 | v4-development | FAIL (unused import) | N/A (analyze failed) | not run | failure |
| 53020876376 | d07026af8ce2d89d7a57f7fd325e2d5a3869331a | v4-development | PASS (ran in 12.2s) | PASS | 177 passed, 0 failed, 0 skipped | success |

| 53022808106 | 7d5a3bd2b746c467ce4faaf86b8d776ca57593b6 | v4-development | PASS (ran in 12.5s) | PASS | 177 passed, 0 failed, 0 skipped | success |

## Local execution

- Flutter/Dart: NOT AVAILABLE
- Android SDK/Gradle: NOT AVAILABLE
- Kotlin DSP tests: NOT EXECUTED
- ADB/device: NOT AVAILABLE

## Notes

- Test counts are actual counts from CI logs (`All tests passed!` line).
- 177 includes nexus welcome policy tests and FOOBAR app settings persistence test present in those commits.
- No tests were weakened/disabled/skipped.


## CI Evidence (post-diagnostics)

| Run ID | Commit | Branch | Analyzer | Guards | Tests | Conclusion |
|---:|---|---|---|---|---:|---|
| 53024692442 | 1ebd17fe09f0ba8513ed798bed2c02e2c364cc08 | v4-development | PASS (ran in 12.7s) | PASS | 181 passed, 0 failed, 0 skipped | success |
| 53025651653 | 5b91fd069f43ef4220935804da8fbaf9fc136a03 | v4-development | PASS (ran in 10.7s) | PASS | 183 passed, 0 failed, 0 skipped | success |
| 53026842236 | 0606817a3c564a0abf33c47706b3ece0af335399 | v4-development | PASS (ran in 8.6s) | PASS | 190 passed, 0 failed, 0 skipped | success |
| 53062992253 | 686ff28314a652785c64587f188d315588d4a314 | v4-development | PASS (ran in 11.2s) | PASS | 193 passed, 0 failed, 0 skipped | success |

- Source: GitHub Actions V4 Verification workflow logs (`gh run view --log`).
- Scope: Flutter analyze + playback/delete/release guards + flutter test. No device audio tests.
